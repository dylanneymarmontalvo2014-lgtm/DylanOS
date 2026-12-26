// DylanOS Welcome — contenedor nativo.
//
// Ejecuta el paquete React (react-reconciler propio) en el motor JavaScript de
// Qt (QJSEngine) y lo traduce a un árbol de nodos que SceneWidget pinta con
// QPainter. No hay navegador, WebEngine ni WebKit: React renderiza a
// widgets nativos igual que React Native. Los datos reales llegan del núcleo
// Rust por `dw_call`.

#include "coreapi.h"
#include "scenewidget.h"

#include <QApplication>
#include <QCommandLineParser>
#include <QDir>
#include <QFile>
#include <QIcon>
#include <QJSEngine>
#include <QLoggingCategory>
#include <QMouseEvent>
#include <QPointer>
#include <QScreen>
#include <QThreadPool>
#include <QTimer>
#include <QVBoxLayout>
#include <QWindow>
#include <cstdio>
#include <unistd.h>

namespace {
const char *kPolyfill = R"JS(
var globalThis = this;
globalThis.global = globalThis;
globalThis.setTimeout = function (f, ms) { return host.setTimeout(f, ms || 0, false); };
globalThis.setInterval = function (f, ms) { return host.setTimeout(f, ms || 0, true); };
globalThis.clearTimeout = globalThis.clearInterval = function (i) { host.clearTimeout(i); };
globalThis.queueMicrotask = function (f) { Promise.resolve().then(f); };
globalThis.performance = { now: function () { return host.now(); } };
globalThis.console = {
  log: function () { host.log([].slice.call(arguments).join(' ')); },
  info: function () { host.log([].slice.call(arguments).join(' ')); },
  warn: function () { host.log('W ' + [].slice.call(arguments).join(' ')); },
  error: function () { host.log('E ' + [].slice.call(arguments).join(' ')); }
};
)JS";

QString findBundle(const QString &arg)
{
    const QStringList candidates = {arg, qEnvironmentVariable("DYLANOS_WELCOME_BUNDLE"),
                                    QStringLiteral("/usr/share/dylanos/welcome/welcome.js"),
                                    QCoreApplication::applicationDirPath() + QStringLiteral("/../ui/dist/welcome.js")};
    for (const QString &c : candidates)
        if (!c.isEmpty() && QFile::exists(c))
            return c;
    return {};
}
} // namespace

class Host : public QObject
{
    Q_OBJECT
public:
    Host(QJSEngine *engine, SceneWidget *scene, QWidget *window) : engine_(engine), scene_(scene), window_(window) {}

    Q_INVOKABLE void create(int id, const QString &type, const QJSValue &props, const QJSValue &handlers)
    {
        scene_->create(id, type, props.toVariant().toMap(), handlers.toVariant().toStringList());
    }
    Q_INVOKABLE void setProps(int id, const QJSValue &props, const QJSValue &handlers)
    {
        scene_->setProps(id, props.toVariant().toMap(), handlers.toVariant().toStringList());
    }
    Q_INVOKABLE void append(int parent, int child) { scene_->append(parent, child); }
    Q_INVOKABLE void insertBefore(int parent, int child, int before) { scene_->insertBefore(parent, child, before); }
    Q_INVOKABLE void remove(int parent, int child) { scene_->remove(parent, child); }
    Q_INVOKABLE void dispose(int id) { scene_->destroyNode(id); }
    Q_INVOKABLE void setRoot(int id) { scene_->setRoot(id); }
    Q_INVOKABLE void commit() { scene_->commit(); }

    Q_INVOKABLE int setTimeout(const QJSValue &cb, int ms, bool repeat)
    {
        const int id = nextTimer_++;
        auto *t = new QTimer(this);
        t->setSingleShot(!repeat);
        timers_.insert(id, t);
        connect(t, &QTimer::timeout, this, [this, cb, id, repeat]() mutable {
            QJSValue fn = cb;
            if (!repeat) {
                if (auto *tm = timers_.take(id))
                    tm->deleteLater();
            }
            const QJSValue r = fn.call();
            if (r.isError())
                log(QStringLiteral("Error en temporizador: ") + r.toString());
        });
        t->start(std::max(0, ms));
        return id;
    }
    Q_INVOKABLE void clearTimeout(int id)
    {
        if (auto *t = timers_.take(id)) {
            t->stop();
            t->deleteLater();
        }
    }
    Q_INVOKABLE double now() const { return double(scene_->now()); }
    Q_INVOKABLE void log(const QString &s) { std::fprintf(stderr, "[welcome] %s\n", qPrintable(s)); }

    // Llamada al núcleo Rust en un hilo; el resultado vuelve por __nativeResult.
    Q_INVOKABLE void rust(const QString &name, const QString &arg, int cbId)
    {
        QPointer<Host> self(this);
        QThreadPool::globalInstance()->start([self, name, arg, cbId] {
            char *out = dw_call(name.toUtf8().constData(), arg.toUtf8().constData());
            const QString json = QString::fromUtf8(out ? out : "null");
            dw_free(out);
            if (!self)
                return;
            QMetaObject::invokeMethod(self, [self, cbId, json] {
                if (!self)
                    return;
                const QJSValue fn = self->engine_->globalObject().property("__nativeResult");
                if (fn.isCallable()) {
                    const QJSValue r = fn.call({cbId, json});
                    if (r.isError())
                        self->log(QStringLiteral("Error en __nativeResult: ") + r.toString());
                }
            }, Qt::QueuedConnection);
        });
    }

    Q_INVOKABLE void window(const QString &cmd)
    {
        if (cmd == QLatin1String("close"))
            QTimer::singleShot(0, qApp, &QCoreApplication::quit);
        else if (cmd == QLatin1String("minimize"))
            window_->showMinimized();
        else if (cmd == QLatin1String("maximize"))
            window_->isMaximized() ? window_->showNormal() : window_->showMaximized();
        else if (cmd == QLatin1String("move") && window_->windowHandle())
            window_->windowHandle()->startSystemMove();
    }
    Q_INVOKABLE QString assets() const { return assets_; }
    Q_INVOKABLE QString env(const QString &name) const { return qEnvironmentVariable(qPrintable(name)); }
    void setAssets(const QString &a) { assets_ = a; }

private:
    QJSEngine *engine_;
    SceneWidget *scene_;
    QWidget *window_;
    QHash<int, QTimer *> timers_;
    int nextTimer_ = 1;
    QString assets_;
};

int main(int argc, char *argv[])
{
    QLoggingCategory::setFilterRules(QStringLiteral("qt.qml.usedbeforedeclared=false"));
    QApplication app(argc, argv);
    QApplication::setApplicationName(QStringLiteral("dylanos-welcome"));
    QApplication::setApplicationDisplayName(QStringLiteral("DylanOS Welcome"));
    QGuiApplication::setDesktopFileName(QStringLiteral("org.dylanos.welcome"));
    QApplication::setWindowIcon(QIcon::fromTheme(QStringLiteral("org.dylanos.welcome")));

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("Bienvenida de DylanOS"));
    parser.addHelpOption();
    QCommandLineOption firstRun(QStringLiteral("first-run"), QStringLiteral("Abrir solo si corresponde al inicio de sesión."));
    QCommandLineOption bundleOpt(QStringLiteral("bundle"), QStringLiteral("Paquete JavaScript de la interfaz (QA)."), QStringLiteral("ruta"));
    QCommandLineOption shotOpt(QStringLiteral("screenshot"), QStringLiteral("Guardar una captura y salir (QA)."), QStringLiteral("archivo"));
    QCommandLineOption sizeOpt(QStringLiteral("size"), QStringLiteral("Tamaño de la ventana (WxH)."), QStringLiteral("WxH"));
    QCommandLineOption evalOpt(QStringLiteral("eval"), QStringLiteral("JavaScript a ejecutar tras cargar (QA)."), QStringLiteral("js"));
    QCommandLineOption delayOpt(QStringLiteral("delay"), QStringLiteral("Milisegundos antes de capturar."), QStringLiteral("ms"), QStringLiteral("1500"));
    QCommandLineOption clickOpt(QStringLiteral("click"), QStringLiteral("Pulsación sintética x,y (QA, repetible)."), QStringLiteral("x,y"));
    parser.addOptions({firstRun, bundleOpt, shotOpt, sizeOpt, evalOpt, delayOpt, clickOpt});
    parser.process(app);

    if (parser.isSet(firstRun)) {
        char *r = dw_call("should_run", "");
        const bool run = r && QByteArray(r) == "true";
        dw_free(r);
        if (!run)
            return 0;
    }

    const QString bundlePath = findBundle(parser.value(bundleOpt));
    if (bundlePath.isEmpty()) {
        std::fprintf(stderr, "DylanOS Welcome: no se encontró welcome.js\n");
        return 1;
    }
    QFile bundle(bundlePath);
    if (!bundle.open(QIODevice::ReadOnly))
        return 1;

    QWidget window;
    window.setWindowFlags(Qt::Window | Qt::FramelessWindowHint);
    window.setAttribute(Qt::WA_TranslucentBackground);
    window.setWindowTitle(QStringLiteral("DylanOS Welcome"));
    auto *scene = new SceneWidget(&window);
    auto *layout = new QVBoxLayout(&window);
    layout->setContentsMargins(0, 0, 0, 0);
    layout->addWidget(scene);

    QSize size(1180, 780);
    if (parser.isSet(sizeOpt)) {
        const QStringList wh = parser.value(sizeOpt).split('x');
        if (wh.size() == 2)
            size = QSize(wh[0].toInt(), wh[1].toInt());
    } else if (QScreen *s = QGuiApplication::primaryScreen()) {
        size = size.boundedTo(s->availableGeometry().size() - QSize(48, 48));
    }
    window.setMinimumSize(560, 520);
    window.resize(size);

    QJSEngine engine;
    Host host(&engine, scene, &window);
    QString assets = qEnvironmentVariable("DYLANOS_WELCOME_ASSETS");
    if (assets.isEmpty()) {
        const QString dev = QDir::cleanPath(QCoreApplication::applicationDirPath() + QStringLiteral("/../assets"));
        assets = QDir(dev).exists() ? dev : QStringLiteral("/usr/share/dylanos/welcome/assets");
    }
    host.setAssets(assets);
    QJSEngine::setObjectOwnership(&host, QJSEngine::CppOwnership);
    engine.globalObject().setProperty(QStringLiteral("host"), engine.newQObject(&host));
    QObject::connect(scene, &SceneWidget::windowMoveRequested, &window, [&window] {
        if (window.windowHandle())
            window.windowHandle()->startSystemMove();
    });
    scene->setDispatch([&engine](int id, const QString &name, const QVariantMap &ev) {
        const QJSValue fn = engine.globalObject().property(QStringLiteral("__dispatch"));
        if (!fn.isCallable())
            return false;
        const QJSValue r = fn.call({id, name, engine.toScriptValue(ev)});
        if (r.isError()) {
            std::fprintf(stderr, "[welcome] Error en %s: %s\n", qPrintable(name), qPrintable(r.toString()));
            return false;
        }
        return r.toBool();
    });

    QJSValue r = engine.evaluate(QString::fromLatin1(kPolyfill), QStringLiteral("polyfill.js"));
    if (!r.isError())
        r = engine.evaluate(QString::fromUtf8(bundle.readAll()), QStringLiteral("welcome.js"));
    if (r.isError()) {
        std::fprintf(stderr, "DylanOS Welcome: %s (línea %d)\n", qPrintable(r.toString()), r.property(QStringLiteral("lineNumber")).toInt());
        return 1;
    }

    window.show();
    scene->setFocus();

    if (parser.isSet(evalOpt)) {
        QTimer::singleShot(300, [&engine, js = parser.value(evalOpt)] {
            const QJSValue e = engine.evaluate(js);
            if (e.isError())
                std::fprintf(stderr, "[welcome] eval: %s\n", qPrintable(e.toString()));
        });
    }
    {
        int i = 0;
        for (const QString &c : parser.values(clickOpt)) {
            const QStringList xy = c.split(',');
            if (xy.size() != 2)
                continue;
            QTimer::singleShot(800 + 600 * i++, scene, [scene, p = QPointF(xy[0].toDouble(), xy[1].toDouble())] {
                for (auto type : {QEvent::MouseButtonPress, QEvent::MouseButtonRelease}) {
                    QMouseEvent ev(type, p, scene->mapToGlobal(p), Qt::LeftButton,
                                   type == QEvent::MouseButtonPress ? Qt::LeftButton : Qt::NoButton, Qt::NoModifier);
                    QApplication::sendEvent(scene, &ev);
                }
            });
        }
    }
    if (parser.isSet(shotOpt)) {
        QTimer::singleShot(parser.value(delayOpt).toInt(), [&window, &app, path = parser.value(shotOpt)] {
            const bool ok = window.grab().save(path);
            std::fprintf(stderr, "[welcome] captura %s: %s\n", qPrintable(path), ok ? "ok" : "falló");
            app.exit(ok ? 0 : 1);
        });
    }

    const int rc = app.exec();
    window.hide();
    std::fflush(nullptr);
    _exit(rc); // un hilo de APT en curso no debe retrasar el cierre
}

#include "main.moc"
