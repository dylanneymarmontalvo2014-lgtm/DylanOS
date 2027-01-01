#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonArray>
#include <QJsonObject>
#include <QUrl>
#include <QTemporaryDir>
#include <QtTest>

#include <pwd.h>
#include <unistd.h>

#include "LoginManagerService.h"

// Pantalla de acceso: cuenta, foto y acento, siempre sobre una raíz temporal
// (DYLANOS_LOGIN_ROOT). No se llama a AccountsService ni se toca /etc.
class LoginManagerServiceTest : public QObject
{
    Q_OBJECT

private slots:
    void init();
    void cleanup();
    void catalogIsReadFromTheWorkingRoot();
    void unknownDefaultUserIsRejected();
    void emptyDefaultUserMeansLastLogin();
    void realAccountCanBeTheDefault();
    void everySaveCarriesTheSystemAccent();
    void accentIsNotCopiedWhenTheToggleIsOff();
    void photoInAccountsServiceReachesTheLogin();
    void calendarIsCopiedWhereTheGreeterCanReadIt();
    void notACalendarIsRejected();
    void remindersAreCleanedAndCapped();
    void listsAndTextsSurviveAReload();

private:
    QJsonObject savedSettings() const;
    QString ownUser() const;

    std::unique_ptr<QTemporaryDir> m_root;
};

void LoginManagerServiceTest::init()
{
    m_root = std::make_unique<QTemporaryDir>();
    QVERIFY(m_root->isValid());
    qputenv("DYLANOS_LOGIN_ROOT", m_root->path().toUtf8());
    qputenv("DYLANOS_ACCENT", "#2f7be8");

    const QString catalogo = m_root->path() + QStringLiteral("/usr/share/dylanos/login-manager/catalog");
    QVERIFY(QDir().mkpath(catalogo));
    QVERIFY(QFile::copy(QStringLiteral(DYLANOS_REPO_DIR "/apps/dylanos-login-manager/catalog/catalogo.json"),
                        catalogo + QStringLiteral("/catalogo.json")));
    const QString etc = m_root->path() + QStringLiteral("/etc/dylanos");
    QVERIFY(QDir().mkpath(etc));
    QVERIFY(QFile::copy(QStringLiteral(DYLANOS_REPO_DIR "/themes/sddm/DylanOS-Crimson/web/config/variables.json"),
                        etc + QStringLiteral("/login-manager.json")));
    QFile::setPermissions(etc + QStringLiteral("/login-manager.json"),
                          QFile::ReadOwner | QFile::WriteOwner | QFile::ReadGroup | QFile::ReadOther);
}

void LoginManagerServiceTest::cleanup()
{
    qunsetenv("DYLANOS_LOGIN_ROOT");
    qunsetenv("DYLANOS_ACCENT");
    m_root.reset();
}

QJsonObject LoginManagerServiceTest::savedSettings() const
{
    QFile fichero(m_root->path() + QStringLiteral("/etc/dylanos/login-manager.json"));
    if (!fichero.open(QIODevice::ReadOnly))
        return {};
    return QJsonDocument::fromJson(fichero.readAll()).object();
}

QString LoginManagerServiceTest::ownUser() const
{
    const struct passwd *propia = getpwuid(getuid());
    return propia ? QString::fromLocal8Bit(propia->pw_name) : QString();
}

void LoginManagerServiceTest::catalogIsReadFromTheWorkingRoot()
{
    LoginManagerService servicio;
    QVERIFY(!servicio.widgets().isEmpty());
    QVERIFY(!servicio.shortcuts().isEmpty());
}

void LoginManagerServiceTest::unknownDefaultUserIsRejected()
{
    LoginManagerService servicio;
    QSignalSpy fallos(&servicio, &LoginManagerService::actionFailed);
    QVERIFY(!servicio.setDefaultUser(QStringLiteral("cuenta-que-no-existe-xyz")));
    QCOMPARE(fallos.count(), 1);
    QCOMPARE(savedSettings().value(QStringLiteral("usuario_predeterminado")).toString(), QString());
}

void LoginManagerServiceTest::emptyDefaultUserMeansLastLogin()
{
    LoginManagerService servicio;
    QVERIFY(servicio.setDefaultUser(QString()));
    QCOMPARE(servicio.defaultUser(), QString());
    QVERIFY(savedSettings().contains(QStringLiteral("usuario_predeterminado")));
}

void LoginManagerServiceTest::realAccountCanBeTheDefault()
{
    LoginManagerService servicio;
    if (servicio.accounts().isEmpty())
        QSKIP("Este equipo no tiene cuentas de usuario (UID_MIN..UID_MAX)");
    const QString usuario = servicio.accounts().first().toMap().value(QStringLiteral("usuario")).toString();
    QVERIFY(servicio.setDefaultUser(usuario));
    QCOMPARE(servicio.defaultUser(), usuario);
    QCOMPARE(savedSettings().value(QStringLiteral("usuario_predeterminado")).toString(), usuario);
}

void LoginManagerServiceTest::everySaveCarriesTheSystemAccent()
{
    // De fábrica «Usar el acento de DylanOS» está encendido: cualquier cambio
    // guardado lleva el acento actual, que el greeter no puede leer solo.
    LoginManagerService servicio;
    QVERIFY(servicio.setValue(QStringLiteral("composicion.tamano_reloj"), 1.2));
    const QJsonObject apariencia = savedSettings().value(QStringLiteral("apariencia")).toObject();
    QCOMPARE(apariencia.value(QStringLiteral("color_acento_sistema")).toString(), QStringLiteral("#2f7be8"));
    // El color propio del login no se toca.
    QCOMPARE(apariencia.value(QStringLiteral("color_primario")).toString(), QStringLiteral("#DC143C"));
}

void LoginManagerServiceTest::accentIsNotCopiedWhenTheToggleIsOff()
{
    LoginManagerService servicio;
    QVERIFY(servicio.setValue(QStringLiteral("apariencia.usar_acento_del_sistema"), false));
    qputenv("DYLANOS_ACCENT", "#22c55e");
    QVERIFY(servicio.setValue(QStringLiteral("composicion.tamano_reloj"), 1.1));
    const QJsonObject apariencia = savedSettings().value(QStringLiteral("apariencia")).toObject();
    QVERIFY(apariencia.value(QStringLiteral("color_acento_sistema")).toString() != QStringLiteral("#22c55e"));
}

void LoginManagerServiceTest::photoInAccountsServiceReachesTheLogin()
{
    const QString propia = ownUser();
    {
        LoginManagerService servicio;
        bool encontrada = false;
        for (const QVariant &cuenta : servicio.accounts()) {
            const QVariantMap datos = cuenta.toMap();
            if (datos.value(QStringLiteral("usuario")).toString() != propia)
                continue;
            encontrada = true;
            QVERIFY(!datos.value(QStringLiteral("fotoEnLogin")).toBool());
        }
        if (!encontrada)
            QSKIP("La cuenta que ejecuta la prueba no es una cuenta de usuario");
    }

    const QString iconos = m_root->path() + QStringLiteral("/var/lib/AccountsService/icons");
    QVERIFY(QDir().mkpath(iconos));
    QImage imagen(8, 8, QImage::Format_RGB32);
    imagen.fill(Qt::red);
    QVERIFY(imagen.save(iconos + QLatin1Char('/') + propia, "PNG"));

    LoginManagerService servicio;
    for (const QVariant &cuenta : servicio.accounts()) {
        const QVariantMap datos = cuenta.toMap();
        if (datos.value(QStringLiteral("usuario")).toString() != propia)
            continue;
        QVERIFY(datos.value(QStringLiteral("fotoEnLogin")).toBool());
        QVERIFY(!datos.value(QStringLiteral("foto")).toString().isEmpty());
    }
}

void LoginManagerServiceTest::calendarIsCopiedWhereTheGreeterCanReadIt()
{
    // El .ics del usuario vive en su carpeta (0700): se copia a /var/lib.
    QTemporaryDir casa;
    const QString ics = casa.path() + QStringLiteral("/agenda.ics");
    QFile fichero(ics);
    QVERIFY(fichero.open(QIODevice::WriteOnly));
    fichero.write("BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nSUMMARY:Prueba\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n");
    fichero.close();

    LoginManagerService servicio;
    QVERIFY(servicio.setCalendar(QUrl::fromLocalFile(ics).toString()));
    const QString copia = m_root->path() + QStringLiteral("/var/lib/dylanos/login-manager/agenda.ics");
    QVERIFY(QFileInfo::exists(copia));
    QVERIFY(QFileInfo(copia).permissions() & QFile::ReadOther);
    QCOMPARE(savedSettings().value(QStringLiteral("agenda")).toObject()
                 .value(QStringLiteral("ics")).toString(), copia);

    QVERIFY(servicio.setCalendar(QString()));
    QCOMPARE(savedSettings().value(QStringLiteral("agenda")).toObject()
                 .value(QStringLiteral("ics")).toString(), QString());
}

void LoginManagerServiceTest::notACalendarIsRejected()
{
    QTemporaryDir casa;
    const QString falso = casa.path() + QStringLiteral("/foto.ics");
    QFile fichero(falso);
    QVERIFY(fichero.open(QIODevice::WriteOnly));
    fichero.write("no soy un calendario");
    fichero.close();
    LoginManagerService servicio;
    QSignalSpy fallos(&servicio, &LoginManagerService::actionFailed);
    QVERIFY(!servicio.setCalendar(falso));
    QCOMPARE(fallos.count(), 1);
}

void LoginManagerServiceTest::remindersAreCleanedAndCapped()
{
    LoginManagerService servicio;
    auto recordatorio = [](const QString &texto, bool hecho) {
        return QVariant(QVariantMap{{QStringLiteral("texto"), texto}, {QStringLiteral("hecho"), hecho}});
    };
    QVERIFY(servicio.setReminders({recordatorio(QStringLiteral("  Estudiar  "), false),
                                   recordatorio(QString(), true),
                                   recordatorio(QStringLiteral("Entrenar"), true)}));
    const QJsonArray guardados = savedSettings().value(QStringLiteral("recordatorios")).toArray();
    QCOMPARE(guardados.size(), 2);
    QCOMPARE(guardados.at(0).toObject().value(QStringLiteral("texto")).toString(), QStringLiteral("Estudiar"));
    QVERIFY(guardados.at(1).toObject().value(QStringLiteral("hecho")).toBool());

    QVariantList cinco;
    for (int i = 0; i < 5; ++i)
        cinco << recordatorio(QStringLiteral("R%1").arg(i), false);
    QVERIFY(!servicio.setReminders(cinco));
    QCOMPARE(savedSettings().value(QStringLiteral("recordatorios")).toArray().size(), 2);
}

void LoginManagerServiceTest::listsAndTextsSurviveAReload()
{
    const QVariant recordatorio(QVariantMap{{QStringLiteral("texto"), QStringLiteral("Entrenar")},
                                            {QStringLiteral("hecho"), true}});
    {
        LoginManagerService servicio;
        QVERIFY(servicio.setReminders({recordatorio}));
        QVERIFY(servicio.setDefaultUser(QString()));
    }
    // Otra instancia relee el archivo y vuelve a guardar: nada se pierde.
    LoginManagerService releido;
    QCOMPARE(releido.reminders().size(), 1);
    QCOMPARE(releido.reminders().first().toMap().value(QStringLiteral("texto")).toString(),
             QStringLiteral("Entrenar"));
    QVERIFY(releido.setValue(QStringLiteral("composicion.tamano_reloj"), 1.1));
    const QJsonObject guardado = savedSettings();
    QVERIFY(guardado.value(QStringLiteral("recordatorios")).isArray());
    QCOMPARE(guardado.value(QStringLiteral("recordatorios")).toArray().size(), 1);
    QVERIFY(guardado.value(QStringLiteral("usuario_predeterminado")).isString());
}

QTEST_GUILESS_MAIN(LoginManagerServiceTest)
#include "tst_loginmanager.moc"
