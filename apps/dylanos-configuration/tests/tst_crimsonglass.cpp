#include <QFile>
#include <QDir>
#include <QTemporaryDir>
#include <QtTest>

#include "CrimsonGlassService.h"

class CrimsonGlassServiceTest : public QObject
{
    Q_OBJECT

private slots:
    void init();
    void cleanup();
    void defaultsAreComplete();
    void invalidValuesAreRejected();
    void settingsPersist();
    void softwareRenderingDegradesSafely();
    void missingKWinDoesNotReportExternalEffects();
    void reducedMotionDisablesAnimations();
    void automaticDetectionRefreshesBeforeApply();
    void restoreRemovesOriginallyMissingKey();
    void applyWritesKWinAndToolkitMappings();
    void applyGeneratesUserSurfaceProfile();
    void applyCopiesPillPanelFromSystemStyle();
    void materialProfileIsExposedToQml();
    void dialogFrameKeepsAccentOnTheTopEdgeOnly();
    void lowPowerDisablesExpensiveEffects();
    void failedApplyRestoresEarlierTargets();
    void applyIsIdempotent();

private:
    std::unique_ptr<QTemporaryDir> m_root;
};

void CrimsonGlassServiceTest::init()
{
    m_root = std::make_unique<QTemporaryDir>();
    QVERIFY(m_root->isValid());
    qputenv("DYLANOS_CRIMSON_TEST_ROOT", m_root->path().toUtf8());
    qputenv("DYLANOS_CRIMSON_TEST_CAPABILITIES", "full");
    qunsetenv("DYLANOS_CRIMSON_RENDERER");
    qunsetenv("KDE_ANIMATION_DURATION_FACTOR");
    // Sin el estilo del sistema a la vista: cada prueba decide si lo instala.
    qputenv("XDG_DATA_HOME", (m_root->path() + QStringLiteral("/data")).toUtf8());
    qputenv("XDG_DATA_DIRS", (m_root->path() + QStringLiteral("/sistema")).toUtf8());
}

void CrimsonGlassServiceTest::cleanup()
{
    qunsetenv("XDG_DATA_HOME");
    qunsetenv("XDG_DATA_DIRS");
    qunsetenv("DYLANOS_CRIMSON_TEST_ROOT");
    qunsetenv("DYLANOS_CRIMSON_RENDERER");
    qunsetenv("DYLANOS_CRIMSON_TEST_CAPABILITIES");
    qunsetenv("KDE_ANIMATION_DURATION_FACTOR");
    m_root.reset();
}

void CrimsonGlassServiceTest::defaultsAreComplete()
{
    CrimsonGlassService service;
    const QVariantMap values = service.settings();

    QCOMPARE(values.value("enabled").toBool(), true);
    QCOMPARE(values.value("globalEffects").toBool(), true);
    QCOMPARE(values.value("glassIntensity").toInt(), 72);
    QCOMPARE(values.value("transparency").toInt(), 68);
    QCOMPARE(values.value("blur").toInt(), 40);
    QCOMPARE(values.value("reflections").toInt(), 40);
    QCOMPARE(values.value("shadows").toInt(), 66);
    QCOMPARE(values.value("cornerRadius").toInt(), 18);
    QCOMPARE(values.value("accent").toString(), QStringLiteral("#DC143C"));
    QCOMPARE(values.value("mode").toString(), QStringLiteral("automatic"));
    QCOMPARE(values.value("panelTransparency").toInt(), 90);
    QCOMPARE(values.value("dockTransparency").toInt(), 100);
    QCOMPARE(values.value("menuTransparency").toInt(), 70);
    QCOMPARE(values.value("windowEffects").toBool(), true);
    QCOMPARE(values.value("backgroundBlur").toBool(), true);
    QCOMPARE(values.value("animations").toBool(), false);
    QCOMPARE(values.value("animationDuration").toInt(), 180);
    QCOMPARE(values.value("additionalEffects").toBool(), false);
    QCOMPARE(values.value("lowPower").toBool(), false);
    QCOMPARE(values.value("autoDetect").toBool(), true);
}

void CrimsonGlassServiceTest::invalidValuesAreRejected()
{
    CrimsonGlassService service;

    QVERIFY(!service.setOption(QStringLiteral("blur"), 101));
    QVERIFY(!service.setOption(QStringLiteral("cornerRadius"), -1));
    QVERIFY(!service.setOption(QStringLiteral("animationDuration"), 40));
    QVERIFY(!service.setOption(QStringLiteral("accent"), QStringLiteral("crimson")));
    QVERIFY(!service.setOption(QStringLiteral("mode"), QStringLiteral("sepia")));
    QVERIFY(!service.setOption(QStringLiteral("unknown"), true));
    QCOMPARE(service.settings().value("blur").toInt(), 40);
}

void CrimsonGlassServiceTest::settingsPersist()
{
    {
        CrimsonGlassService service;
        QVERIFY(service.setOption(QStringLiteral("blur"), 44));
        QVERIFY(service.setOption(QStringLiteral("enabled"), false));
    }

    CrimsonGlassService restored;
    QCOMPARE(restored.settings().value("blur").toInt(), 44);
    QCOMPARE(restored.settings().value("enabled").toBool(), false);
}

void CrimsonGlassServiceTest::softwareRenderingDegradesSafely()
{
    qputenv("DYLANOS_CRIMSON_RENDERER", "llvmpipe");
    CrimsonGlassService service;
    QVERIFY(service.setOption(QStringLiteral("animations"), true));
    QVERIFY(service.setOption(QStringLiteral("additionalEffects"), true));
    service.detectCapabilities();

    QCOMPARE(service.capabilities().value("softwareRendering").toBool(), true);
    QCOMPARE(service.effectiveEffects().value("blur").toBool(), false);
    QCOMPARE(service.effectiveEffects().value("contrast").toBool(), false);
    QCOMPARE(service.effectiveEffects().value("animations").toBool(), false);
    QVERIFY(service.effectiveEffects().value("surfaceOpacity").toInt() >= 88);
}

void CrimsonGlassServiceTest::missingKWinDoesNotReportExternalEffects()
{
    qputenv("DYLANOS_CRIMSON_TEST_CAPABILITIES", "none");
    CrimsonGlassService service;
    service.detectCapabilities();

    QCOMPARE(service.capabilities().value("kwinAvailable").toBool(), false);
    QCOMPARE(service.effectiveEffects().value("blur").toBool(), false);
    QCOMPARE(service.effectiveEffects().value("contrast").toBool(), false);
    QCOMPARE(service.effectiveEffects().value("animations").toBool(), false);
    QCOMPARE(service.effectiveEffects().value("windowEffects").toBool(), false);
}

void CrimsonGlassServiceTest::reducedMotionDisablesAnimations()
{
    qputenv("KDE_ANIMATION_DURATION_FACTOR", "0");
    CrimsonGlassService service;
    QVERIFY(service.setOption(QStringLiteral("animations"), true));
    service.detectCapabilities();

    QCOMPARE(service.capabilities().value("reducedMotion").toBool(), true);
    QCOMPARE(service.effectiveEffects().value("animations").toBool(), false);
}

void CrimsonGlassServiceTest::automaticDetectionRefreshesBeforeApply()
{
    qputenv("DYLANOS_CRIMSON_RENDERER", "OpenGL 3.1");
    CrimsonGlassService service;
    QCOMPARE(service.capabilities().value("softwareRendering").toBool(), false);

    qputenv("DYLANOS_CRIMSON_RENDERER", "llvmpipe");
    QVERIFY(service.apply());
    QCOMPARE(service.capabilities().value("softwareRendering").toBool(), true);

    QVERIFY(service.setOption(QStringLiteral("autoDetect"), false));
    qputenv("DYLANOS_CRIMSON_RENDERER", "OpenGL 3.1");
    QVERIFY(service.apply());
    QCOMPARE(service.capabilities().value("softwareRendering").toBool(), true);
}

void CrimsonGlassServiceTest::restoreRemovesOriginallyMissingKey()
{
    const QString configDir = m_root->path() + QStringLiteral("/.config");
    QVERIFY(QDir().mkpath(configDir));
    QFile kwinrc(configDir + QStringLiteral("/kwinrc"));
    QVERIFY(kwinrc.open(QIODevice::WriteOnly | QIODevice::Text));
    kwinrc.write("[Unrelated]\nKeep=true\n");
    kwinrc.close();

    CrimsonGlassService service;
    QVERIFY(service.apply());
    QVERIFY(service.restorePrevious());

    QVERIFY(kwinrc.open(QIODevice::ReadOnly | QIODevice::Text));
    const QString restored = QString::fromUtf8(kwinrc.readAll());
    QVERIFY(restored.contains(QStringLiteral("[Unrelated]")));
    QVERIFY(restored.contains(QStringLiteral("Keep=true")));
    QVERIFY(!restored.contains(QStringLiteral("blurEnabled")));
}

void CrimsonGlassServiceTest::applyWritesKWinAndToolkitMappings()
{
    qputenv("DYLANOS_CRIMSON_RENDERER", "OpenGL 3.1");
    CrimsonGlassService service;
    QVERIFY(service.setOption(QStringLiteral("blur"), 100));
    QVERIFY(service.setOption(QStringLiteral("animations"), true));
    QVERIFY(service.setOption(QStringLiteral("additionalEffects"), true));
    QVERIFY(service.setOption(QStringLiteral("animationDuration"), 240));
    QVERIFY(service.setOption(QStringLiteral("mode"), QStringLiteral("dark")));
    QVERIFY(service.setOption(QStringLiteral("accent"), QStringLiteral("#E81740")));
    QVERIFY(service.apply());

    QFile kwinrc(m_root->path() + QStringLiteral("/.config/kwinrc"));
    QVERIFY(kwinrc.open(QIODevice::ReadOnly | QIODevice::Text));
    const QString kwin = QString::fromUtf8(kwinrc.readAll());
    QVERIFY(kwin.contains(QStringLiteral("BlurStrength=15")));
    QVERIFY(kwin.contains(QStringLiteral("Duration=240")));
    QVERIFY(kwin.contains(QStringLiteral("SlideInTime=240")));
    QVERIFY(kwin.contains(QStringLiteral("glideEnabled=true")));
    QVERIFY(kwin.contains(QStringLiteral("translucencyEnabled=true")));
    QVERIFY(kwin.contains(QStringLiteral("theme=__aurorae__svg__DylanOS-Crimson-Glass")));

    QFile plasma(m_root->path() + QStringLiteral("/.config/plasmarc"));
    QVERIFY(plasma.open(QIODevice::ReadOnly | QIODevice::Text));
    QVERIFY(QString::fromUtf8(plasma.readAll()).contains(QStringLiteral("name=DylanOS-Crimson-Glass")));

    QFile globals(m_root->path() + QStringLiteral("/.config/kdeglobals"));
    QVERIFY(globals.open(QIODevice::ReadOnly | QIODevice::Text));
    const QString kde = QString::fromUtf8(globals.readAll());
    QVERIFY(kde.contains(QStringLiteral("AccentColor=#E81740")));
    QVERIFY(kde.contains(QStringLiteral("ColorScheme=DylanOSDark")));

    for (const QString &version : {QStringLiteral("gtk-3.0"), QStringLiteral("gtk-4.0")}) {
        QFile gtk(m_root->path() + QStringLiteral("/.config/") + version + QStringLiteral("/settings.ini"));
        QVERIFY(gtk.open(QIODevice::ReadOnly | QIODevice::Text));
        const QString settings = QString::fromUtf8(gtk.readAll());
        QVERIFY(settings.contains(QStringLiteral("gtk-theme-name=DylanOS-Crimson")));
        QVERIFY(settings.contains(QStringLiteral("gtk-application-prefer-dark-theme=1")));
    }
}

void CrimsonGlassServiceTest::lowPowerDisablesExpensiveEffects()
{
    qputenv("DYLANOS_CRIMSON_RENDERER", "OpenGL 3.1");
    CrimsonGlassService service;
    QVERIFY(service.setOption(QStringLiteral("animations"), true));
    QVERIFY(service.setOption(QStringLiteral("additionalEffects"), true));
    QVERIFY(service.setOption(QStringLiteral("lowPower"), true));
    QVERIFY(service.apply());

    QFile kwinrc(m_root->path() + QStringLiteral("/.config/kwinrc"));
    QVERIFY(kwinrc.open(QIODevice::ReadOnly | QIODevice::Text));
    const QString kwin = QString::fromUtf8(kwinrc.readAll());
    QVERIFY(kwin.contains(QStringLiteral("blurEnabled=false")));
    QVERIFY(kwin.contains(QStringLiteral("contrastEnabled=false")));
    QVERIFY(kwin.contains(QStringLiteral("glideEnabled=false")));
    QVERIFY(kwin.contains(QStringLiteral("slidingpopupsEnabled=false")));
    QCOMPARE(service.effectiveEffects().value("animations").toBool(), false);
}

void CrimsonGlassServiceTest::failedApplyRestoresEarlierTargets()
{
    const QString configDir = m_root->path() + QStringLiteral("/.config");
    QVERIFY(QDir().mkpath(configDir));
    QFile kwinrc(configDir + QStringLiteral("/kwinrc"));
    QVERIFY(kwinrc.open(QIODevice::WriteOnly | QIODevice::Text));
    kwinrc.write("[Unrelated]\nKeep=true\n");
    kwinrc.close();
    QVERIFY(QDir().mkpath(configDir + QStringLiteral("/kdeglobals")));

    CrimsonGlassService service;
    QVERIFY(!service.apply());

    QVERIFY(kwinrc.open(QIODevice::ReadOnly | QIODevice::Text));
    const QString restored = QString::fromUtf8(kwinrc.readAll());
    QVERIFY(restored.contains(QStringLiteral("Keep=true")));
    QVERIFY(!restored.contains(QStringLiteral("blurEnabled")));
    QVERIFY(service.lastMessage().contains(QStringLiteral("recuperación")));
}

void CrimsonGlassServiceTest::applyGeneratesUserSurfaceProfile()
{
    CrimsonGlassService service;
    QVERIFY(service.setOption(QStringLiteral("glassIntensity"), 100));
    QVERIFY(service.setOption(QStringLiteral("panelTransparency"), 80));
    QVERIFY(service.setOption(QStringLiteral("menuTransparency"), 60));
    QVERIFY(service.setOption(QStringLiteral("reflections"), 50));
    QVERIFY(service.setOption(QStringLiteral("shadows"), 40));
    QVERIFY(service.setOption(QStringLiteral("cornerRadius"), 24));
    QVERIFY(service.setOption(QStringLiteral("accent"), QStringLiteral("#E81740")));
    QVERIFY(service.apply());

    const QString theme = m_root->path()
        + QStringLiteral("/.local/share/plasma/desktoptheme/DylanOS-Crimson-Glass");
    QFile panel(theme + QStringLiteral("/translucent/widgets/panel-background.svg"));
    QVERIFY(panel.open(QIODevice::ReadOnly | QIODevice::Text));
    const QString panelSvg = QString::fromUtf8(panel.readAll());
    QVERIFY(panelSvg.contains(QStringLiteral("Q0,0 24,0")));
    QVERIFY(panelSvg.contains(QStringLiteral("fill-opacity=\"0.64\"")));
    QVERIFY(panelSvg.contains(QStringLiteral("fill=\"#E81740\"")));
    QVERIFY(panelSvg.contains(QStringLiteral("fill-opacity=\"0.24\"")));
    QVERIFY(panelSvg.contains(QStringLiteral("fill-opacity=\"0.33\"")));

    QFile dialogs(theme + QStringLiteral("/translucent/dialogs/background.svg"));
    QVERIFY(dialogs.open(QIODevice::ReadOnly | QIODevice::Text));
    QVERIFY(QString::fromUtf8(dialogs.readAll()).contains(QStringLiteral("fill-opacity=\"0.73\"")));
}

void CrimsonGlassServiceTest::applyCopiesPillPanelFromSystemStyle()
{
    const QString style = m_root->path()
        + QStringLiteral("/sistema/plasma/desktoptheme/DylanOS-Crimson/translucent/widgets");
    QVERIFY(QDir().mkpath(style));
    QFile pill(style + QStringLiteral("/panel-background.svg"));
    QVERIFY(pill.open(QIODevice::WriteOnly | QIODevice::Text));
    pill.write("<svg><g id=\"center\"><rect fill-opacity=\"0.82\" data-dylanos=\"relleno\"/>"
               "<rect fill-opacity=\"0.1\"/></g>"
               "<rect id=\"north-center\" fill-opacity=\"0.72\" data-dylanos=\"relleno-superior\"/>"
               "<rect id=\"hint-top-margin\"/></svg>");
    pill.close();

    CrimsonGlassService service;
    QVERIFY(service.setOption(QStringLiteral("glassIntensity"), 100));
    QVERIFY(service.setOption(QStringLiteral("panelTransparency"), 80));
    QVERIFY(service.setOption(QStringLiteral("dockTransparency"), 60));
    QVERIFY(service.apply());

    const QString theme = m_root->path()
        + QStringLiteral("/.local/share/plasma/desktoptheme/DylanOS-Crimson-Glass");
    QFile panel(theme + QStringLiteral("/translucent/widgets/panel-background.svg"));
    QVERIFY(panel.open(QIODevice::ReadOnly | QIODevice::Text));
    const QString panelSvg = QString::fromUtf8(panel.readAll());
    // Solo cambia la opacidad del relleno; el borde y las pistas se quedan.
    QVERIFY(panelSvg.contains(QStringLiteral("fill-opacity=\"0.36\" data-dylanos=\"relleno\"")));
    QVERIFY(panelSvg.contains(QStringLiteral("fill-opacity=\"0.32\" data-dylanos=\"relleno-superior\"")));
    QVERIFY(panelSvg.contains(QStringLiteral("<rect fill-opacity=\"0.1\"/>")));
    QVERIFY(panelSvg.contains(QStringLiteral("hint-top-margin")));

    QFile solid(theme + QStringLiteral("/widgets/panel-background.svg"));
    QVERIFY(solid.open(QIODevice::ReadOnly | QIODevice::Text));
    const QString solidSvg = QString::fromUtf8(solid.readAll());
    QVERIFY(solidSvg.contains(QStringLiteral("fill-opacity=\"0.36\" data-dylanos=\"relleno\"")));
    QVERIFY(solidSvg.contains(QStringLiteral("fill-opacity=\"0.32\" data-dylanos=\"relleno-superior\"")));

    solid.close();
    QVERIFY(service.setOption(QStringLiteral("panelTransparency"), 20));
    QVERIFY(service.apply());
    QVERIFY(solid.open(QIODevice::ReadOnly | QIODevice::Text));
    const QString opaqueSvg = QString::fromUtf8(solid.readAll());
    QVERIFY(opaqueSvg.contains(QStringLiteral("fill-opacity=\"0.96\" data-dylanos=\"relleno-superior\"")));
    QVERIFY(opaqueSvg.contains(QStringLiteral("fill-opacity=\"0.36\" data-dylanos=\"relleno\"")));
}

void CrimsonGlassServiceTest::materialProfileIsExposedToQml()
{
    CrimsonGlassService service;
    QVariantMap effects = service.effectiveEffects();
    QCOMPARE(effects.value("panelOpacity").toInt(), 29);
    QCOMPARE(effects.value("dockOpacity").toInt(), 34);
    QCOMPARE(effects.value("menuOpacity").toInt(), 77);
    QCOMPARE(effects.value("reflectionOpacity").toInt(), 19);
    QCOMPARE(effects.value("shadowOpacity").toInt(), 54);

    QVERIFY(service.setOption(QStringLiteral("panelTransparency"), 20));
    QVERIFY(service.setOption(QStringLiteral("lowPower"), true));
    effects = service.effectiveEffects();
    QCOMPARE(effects.value("panelOpacity").toInt(), 96);
    QVERIFY(effects.value("menuOpacity").toInt() >= 88);
}

void CrimsonGlassServiceTest::dialogFrameKeepsAccentOnTheTopEdgeOnly()
{
    CrimsonGlassService service;
    QVERIFY(service.setOption(QStringLiteral("reflections"), 50));
    QVERIFY(service.setOption(QStringLiteral("accent"), QStringLiteral("#E81740")));
    QVERIFY(service.apply());

    QFile dialogs(m_root->path()
        + QStringLiteral("/.local/share/plasma/desktoptheme/DylanOS-Crimson-Glass/translucent/dialogs/background.svg"));
    QVERIFY(dialogs.open(QIODevice::ReadOnly | QIODevice::Text));
    const QString svg = QString::fromUtf8(dialogs.readAll());
    QCOMPARE(svg.count(QStringLiteral("fill=\"#E81740\"")), 1);
    QVERIFY(svg.contains(QStringLiteral("fill=\"#E81740\" fill-opacity=\"0.12\"")));
    QVERIFY(svg.contains(QStringLiteral("fill=\"#ffffff\" fill-opacity=\"0.08\"")));
}

void CrimsonGlassServiceTest::applyIsIdempotent()
{
    CrimsonGlassService service;
    QVERIFY(service.apply());

    QFile firstFile(m_root->path() + QStringLiteral("/.config/kwinrc"));
    QVERIFY(firstFile.open(QIODevice::ReadOnly | QIODevice::Text));
    const QByteArray first = firstFile.readAll();
    firstFile.close();

    const QString defaultKwin = QString::fromUtf8(first);
    QVERIFY(defaultKwin.contains(QStringLiteral("BlurStrength=7")));
    QVERIFY(defaultKwin.contains(QStringLiteral("NoiseStrength=4")));
    QVERIFY(defaultKwin.contains(QStringLiteral("contrastEnabled=false")));
    QVERIFY(defaultKwin.contains(QStringLiteral("glideEnabled=false")));
    QVERIFY(defaultKwin.contains(QStringLiteral("slidingpopupsEnabled=false")));

    QVERIFY(service.apply());
    QVERIFY(firstFile.open(QIODevice::ReadOnly | QIODevice::Text));
    QCOMPARE(firstFile.readAll(), first);
}

QTEST_MAIN(CrimsonGlassServiceTest)
#include "tst_crimsonglass.moc"
