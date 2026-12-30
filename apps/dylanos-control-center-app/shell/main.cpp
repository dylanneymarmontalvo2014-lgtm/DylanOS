// Centro de Control de DylanOS — contenedor nativo.
//
// Ejecuta la interfaz React (reconciliador propio) en el motor JavaScript de
// Qt (QJSEngine) y la pinta con el SceneWidget de DylanOS Welcome (QPainter,
// sin navegador). Los datos y las acciones reales llegan del núcleo Rust por
// `cc_call`. La ventana es una emergente de instancia única: una segunda
// llamada la cierra (alternar), y se cierra sola al perder el foco o con Esc.

#include "coreapi.h"
#include "scenewidget.h"

#include <QApplication>
#include <QCommandLineParser>
#include <QCursor>
#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QIcon>
#include <QJSEngine>
#include <QKeyEvent>
#include <QLocalServer>
#include <QLocalSocket>
#include <QLoggingCategory>
#include <QMouseEvent>
#include <QPainter>
#include <QPainterPath>
#include <QPointer>
#include <QScreen>
#include <QThread>
#include <QThreadPool>
#include <QTimer>
#include <QVBoxLayout>
#include <QWindow>
#include <cmath>
#include <cstdio>
#include <unistd.h>

#ifdef DYLANOS_HAVE_LAYERSHELL
#include <LayerShellQt/Window>
#endif
#ifdef DYLANOS_HAVE_KWINDOWSYSTEM
#include <KWindowEffects>
#endif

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

// Debe coincidir con App.tsx (PANEL_W, MARGIN y el radio del panel).
constexpr int kPanelWidth = 440;
constexpr int kMargin = 18;
constexpr int kRadius = 26;
// Separación respecto a la barra superior y al borde derecho de la pantalla.
constexpr int kTopGap = 8;
constexpr int kRightGap = 6;

QString socketName()
{
    return QStringLiteral("dylanos-control-center-%1").arg(getuid());
}

QString findBundle(const QString &arg)
{
    const QStringList candidates = {arg, qEnvironmentVariable("DYLANOS_CONTROL_CENTER_BUNDLE"),
                                    QStringLiteral("/usr/share/dylanos/control-center/control-center.js"),
                                    QCoreApplication::applicationDirPath() + QStringLiteral("/../ui/dist/control-center.js")};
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
    Host(QJSEngine *engine, SceneWidget *scene) : engine_(engine), scene_(scene) {}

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
    Q_INVOKABLE void log(const QString &s) { std::fprintf(stderr, "[control-center] %s\n", qPrintable(s)); }

    // Llamada al núcleo Rust en un hilo; el resultado vuelve por __nativeResult.
    Q_INVOKABLE void rust(const QString &name, const QString &arg, int cbId)
    {
        QPointer<Host> self(this);
        QThreadPool::globalInstance()->start([self, name, arg, cbId] {
            char *out = cc_call(name.toUtf8().constData(), arg.toUtf8().constData());
            const QString json = QString::fromUtf8(out ? out : "null");
            cc_free(out);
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
    }
    Q_INVOKABLE QString assets() const { return QString(); }

private:
    QJSEngine *engine_;
    SceneWidget *scene_;
    QHash<int, QTimer *> timers_;
    int nextTimer_ = 1;
};

// Escape (cierra la hoja o la ventana) y pérdida de foco (cierra la ventana).
class Closer : public QObject
{
public:
    Closer(QJSEngine *engine, bool closeOnBlur) : engine_(engine), closeOnBlur_(closeOnBlur) {}

protected:
    bool eventFilter(QObject *obj, QEvent *ev) override
    {
        if (ev->type() == QEvent::KeyPress && static_cast<QKeyEvent *>(ev)->key() == Qt::Key_Escape) {
            const QJSValue fn = engine_->globalObject().property(QStringLiteral("__escape"));
            if (!(fn.isCallable() && fn.call().toBool()))
                QTimer::singleShot(0, qApp, &QCoreApplication::quit);
            return true;
        }
        if (closeOnBlur_ && ev->type() == QEvent::WindowDeactivate && obj->isWidgetType()
            && static_cast<QWidget *>(obj)->isWindow()) {
            // Se oculta y sigue escuchando un instante: si la pérdida de foco la
            // causó el propio icono de la barra, su "alternar" llega a esta
            // instancia y no se reabre otra ventana.
            static_cast<QWidget *>(obj)->hide();
            QTimer::singleShot(450, qApp, &QCoreApplication::quit);
        }
        return QObject::eventFilter(obj, ev);
    }

private:
    QJSEngine *engine_;
    bool closeOnBlur_;
};

static QElapsedTimer g_clock;
static void mark(const char *what)
{
    if (qEnvironmentVariableIsSet("DYLANOS_CONTROL_CENTER_TIMING"))
        std::fprintf(stderr, "[control-center] %6lld ms  %s\n", g_clock.elapsed(), what);
}

int main(int argc, char *argv[])
{
    g_clock.start();
    QLoggingCategory::setFilterRules(QStringLiteral("qt.qml.usedbeforedeclared=false"));
#ifdef DYLANOS_HAVE_LAYERSHELL
    // En Wayland, la emergente se ancla arriba a la derecha como capa (igual que los paneles de Plasma).
    const bool useLayerShell = qEnvironmentVariable("XDG_SESSION_TYPE") == QLatin1String("wayland")
        && !qEnvironmentVariableIsSet("DYLANOS_CONTROL_CENTER_NO_LAYERSHELL")
        && qEnvironmentVariable("QT_QPA_PLATFORM") != QLatin1String("offscreen");
#endif
    QApplication app(argc, argv);
    mark("QApplication");
    QApplication::setApplicationName(QStringLiteral("dylanos-control-center"));
    QApplication::setApplicationDisplayName(QStringLiteral("Centro de control"));
    QGuiApplication::setDesktopFileName(QStringLiteral("org.dylanos.controlcenter"));
    QApplication::setWindowIcon(QIcon::fromTheme(QStringLiteral("org.dylanos.controlcenter")));

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("Centro de control de DylanOS"));
    parser.addHelpOption();
    QCommandLineOption bundleOpt(QStringLiteral("bundle"), QStringLiteral("Paquete JavaScript de la interfaz (QA)."), QStringLiteral("ruta"));
    QCommandLineOption shotOpt(QStringLiteral("screenshot"), QStringLiteral("Guardar una captura y salir (QA)."), QStringLiteral("archivo"));
    QCommandLineOption backdropOpt(QStringLiteral("backdrop"), QStringLiteral("Imagen de fondo para la captura (QA)."), QStringLiteral("imagen"));
    QCommandLineOption evalOpt(QStringLiteral("eval"), QStringLiteral("JavaScript a ejecutar tras cargar (QA)."), QStringLiteral("js"));
    QCommandLineOption delayOpt(QStringLiteral("delay"), QStringLiteral("Milisegundos antes de capturar."), QStringLiteral("ms"), QStringLiteral("1500"));
    QCommandLineOption clickOpt(QStringLiteral("click"), QStringLiteral("Pulsación sintética x,y (QA, repetible)."), QStringLiteral("x,y"));
    QCommandLineOption keepOpt(QStringLiteral("keep-open"), QStringLiteral("No cerrar al perder el foco."));
    parser.addOptions({bundleOpt, shotOpt, backdropOpt, evalOpt, delayOpt, clickOpt, keepOpt});
    parser.process(app);
    const bool qa = parser.isSet(shotOpt);

    // Instancia única: si ya está abierto, esta llamada lo cierra (alternar).
    QLocalServer server;
    if (!qa) {
        QLocalSocket probe;
        probe.connectToServer(socketName());
        if (probe.waitForConnected(300)) {
            probe.write("toggle\n");
            probe.waitForBytesWritten(300);
            return 0;
        }
        QLocalServer::removeServer(socketName());
        server.setSocketOptions(QLocalServer::UserAccessOption);
        server.listen(socketName());
        QObject::connect(&server, &QLocalServer::newConnection, &app, [&server] {
            while (QLocalSocket *s = server.nextPendingConnection()) {
                s->deleteLater();
                QTimer::singleShot(0, qApp, &QCoreApplication::quit);
            }
        });
    }

    const QString bundlePath = findBundle(parser.value(bundleOpt));
    if (bundlePath.isEmpty()) {
        std::fprintf(stderr, "Centro de control: no se encontró control-center.js\n");
        return 1;
    }
    QFile bundle(bundlePath);
    if (!bundle.open(QIODevice::ReadOnly))
        return 1;

    QWidget window;
    window.setWindowFlags(Qt::Tool | Qt::FramelessWindowHint | Qt::WindowStaysOnTopHint);
    window.setAttribute(Qt::WA_TranslucentBackground);
    window.setWindowTitle(QStringLiteral("Centro de control"));
    auto *scene = new SceneWidget(&window);
    auto *layout = new QVBoxLayout(&window);
    layout->setContentsMargins(0, 0, 0, 0);
    layout->addWidget(scene);

    // Cada módulo (Wi-Fi, Bluetooth, audio…) se consulta en su propio hilo.
    QThreadPool::globalInstance()->setMaxThreadCount(std::max(10, QThread::idealThreadCount()));
    QJSEngine engine;
    Host host(&engine, scene);
    QJSEngine::setObjectOwnership(&host, QJSEngine::CppOwnership);
    engine.globalObject().setProperty(QStringLiteral("host"), engine.newQObject(&host));
    scene->setDispatch([&engine](int id, const QString &name, const QVariantMap &ev) {
        const QJSValue fn = engine.globalObject().property(QStringLiteral("__dispatch"));
        if (!fn.isCallable())
            return false;
        const QJSValue r = fn.call({id, name, engine.toScriptValue(ev)});
        if (r.isError()) {
            std::fprintf(stderr, "[control-center] Error en %s: %s\n", qPrintable(name), qPrintable(r.toString()));
            return false;
        }
        return r.toBool();
    });

    mark("ventana y motor JS creados");
    QJSValue r = engine.evaluate(QString::fromLatin1(kPolyfill), QStringLiteral("polyfill.js"));
    if (!r.isError())
        r = engine.evaluate(QString::fromUtf8(bundle.readAll()), QStringLiteral("control-center.js"));
    if (r.isError()) {
        std::fprintf(stderr, "Centro de control: %s (línea %d)\n", qPrintable(r.toString()), r.property(QStringLiteral("lineNumber")).toInt());
        return 1;
    }

    mark("paquete JS evaluado");
    // React monta el árbol de forma asíncrona y lo confirma entero en un solo
    // commit: la primera medida no vacía ya es la definitiva.
    const int width = kPanelWidth + 2 * kMargin;
    double measured = 0;
    {
        QElapsedTimer waited;
        waited.start();
        while (waited.elapsed() < 2000) {
            QCoreApplication::processEvents(QEventLoop::AllEvents, 5);
            measured = scene->preferredSize(width).height();
            if (measured > 100)
                break;
            QThread::msleep(2);
        }
    }
    const int height = std::max(200, int(std::ceil(measured)));
    window.setFixedSize(width, height);
    mark("primer render medido");

    QScreen *screen = QGuiApplication::screenAt(QCursor::pos());
    if (!screen)
        screen = QGuiApplication::primaryScreen();
#ifdef DYLANOS_HAVE_LAYERSHELL
    if (useLayerShell) {
        window.winId();
        if (auto *lw = LayerShellQt::Window::get(window.windowHandle())) {
            lw->setLayer(LayerShellQt::Window::LayerTop);
            lw->setAnchors(LayerShellQt::Window::Anchors(LayerShellQt::Window::AnchorTop | LayerShellQt::Window::AnchorRight));
            lw->setExclusiveZone(-1);
            lw->setMargins(QMargins(0, kTopGap, kRightGap, 0));
            lw->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityOnDemand);
            lw->setScope(QStringLiteral("dylanos-control-center"));
        }
    }
#endif
    if (screen) {
        // X11 (o Wayland sin layer-shell, donde KWin decide): bajo la barra superior, a la derecha.
        const QRect avail = screen->availableGeometry();
        window.move(avail.right() - width - kRightGap + 1, avail.top() + kTopGap);
        if (window.windowHandle())
            window.windowHandle()->setScreen(screen);
    }

    Closer closer(&engine, !parser.isSet(keepOpt) && !qa);
    window.installEventFilter(&closer);
    scene->installEventFilter(&closer);

    window.show();
    mark("ventana mostrada");
    if (!qa)
        window.activateWindow();
    scene->setFocus();
#ifdef DYLANOS_HAVE_KWINDOWSYSTEM
    // Blur del compositor solo dentro del panel redondeado (Crimson Glass).
    {
        QPainterPath path;
        path.addRoundedRect(QRectF(kMargin, kMargin, kPanelWidth, height - 2 * kMargin), kRadius, kRadius);
        KWindowEffects::enableBlurBehind(window.windowHandle(), true, QRegion(path.toFillPolygon().toPolygon()));
    }
#endif

    if (parser.isSet(evalOpt)) {
        QTimer::singleShot(300, [&engine, js = parser.value(evalOpt)] {
            const QJSValue e = engine.evaluate(js);
            if (e.isError())
                std::fprintf(stderr, "[control-center] eval: %s\n", qPrintable(e.toString()));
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
    if (qa) {
        QTimer::singleShot(parser.value(delayOpt).toInt(), [&window, &app, path = parser.value(shotOpt), backdrop = parser.value(backdropOpt)] {
            QPixmap shot = window.grab();
            if (!backdrop.isEmpty()) {
                // Composición sobre el fondo de escritorio (esquina superior derecha), como se verá en Plasma.
                QImage bg(backdrop);
                if (!bg.isNull()) {
                    bg = bg.scaledToWidth(1920, Qt::SmoothTransformation);
                    QPixmap out(shot.size());
                    QPainter p(&out);
                    p.drawImage(QPoint(0, 0), bg, QRect(bg.width() - shot.width(), 34, shot.width(), shot.height()));
                    p.drawPixmap(0, 0, shot);
                    p.end();
                    shot = out;
                }
            }
            const bool ok = shot.save(path);
            std::fprintf(stderr, "[control-center] captura %s: %s\n", qPrintable(path), ok ? "ok" : "falló");
            app.exit(ok ? 0 : 1);
        });
    }

    const int rc = app.exec();
    window.hide();
    server.close();
    std::fflush(nullptr);
    _exit(rc); // una llamada al sistema en curso (nmcli, bluetoothctl) no debe retrasar el cierre
}

#include "main.moc"
