#pragma once

// Color de énfasis del sistema para las apps nativas de DylanOS.
//
// Lee `kdeglobals [General] AccentColor`, la clave que escribe DylanOS
// Configuration en Personalización → Color de énfasis (como `#RRGGBB`; KDE
// también la guarda como `r,g,b`). Si no existe o no es válida se usa el
// crimson de fábrica (#DC143C). Vigila el archivo y su carpeta, porque
// kwriteconfig6 lo reemplaza de forma atómica y el vigilante del archivo se
// pierde tras el primer cambio. `DYLANOS_ACCENT=#RRGGBB` fuerza un color
// para QA de capturas.
//
// Se publica en QML como la propiedad de contexto `dylanosAccent`, que lee el
// singleton ThemeTokens para derivar todos los tonos. Copia canónica:
// scripts/theme-tokens/dylanosaccent.h (test_accent.py exige que las copias
// de las apps no diverjan).

#include <QColor>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFileSystemWatcher>
#include <QObject>
#include <QQmlContext>
#include <QQmlEngine>
#include <QStandardPaths>
#include <QStringList>
#include <QTimer>

class DylanosAccent : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QColor color READ color NOTIFY colorChanged)

public:
    explicit DylanosAccent(QObject *parent = nullptr)
        : QObject(parent)
    {
        m_debounce.setSingleShot(true);
        m_debounce.setInterval(120);
        connect(&m_debounce, &QTimer::timeout, this, &DylanosAccent::reload);
        connect(&m_watcher, &QFileSystemWatcher::fileChanged, &m_debounce, qOverload<>(&QTimer::start));
        connect(&m_watcher, &QFileSystemWatcher::directoryChanged, &m_debounce, qOverload<>(&QTimer::start));
        m_color = current();
        if (qEnvironmentVariableIsEmpty("DYLANOS_ACCENT")) {
            const QString dir = QFileInfo(configFile()).absolutePath();
            if (QDir(dir).exists())
                m_watcher.addPath(dir);
            rewatchFile();
        }
    }

    QColor color() const { return m_color; }

    static QColor fallback() { return QColor(0xDC, 0x14, 0x3C); }

    static QString configFile()
    {
        return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation)
            + QStringLiteral("/kdeglobals");
    }

    // Acepta `#RRGGBB` (DylanOS Configuration) y `r,g,b` (formato de KConfig).
    static QColor parse(const QString &raw)
    {
        const QString value = raw.trimmed();
        if (value.startsWith(QLatin1Char('#'))) {
            if (value.size() != 7)
                return {};
            bool ok = false;
            const uint rgb = value.mid(1).toUInt(&ok, 16);
            return ok ? QColor::fromRgb(QRgb(0xFF000000u | rgb)) : QColor();
        }
        const QStringList parts = value.split(QLatin1Char(','));
        if (parts.size() != 3)
            return {};
        int channels[3];
        for (int i = 0; i < 3; ++i) {
            bool ok = false;
            channels[i] = parts.at(i).trimmed().toInt(&ok);
            if (!ok || channels[i] < 0 || channels[i] > 255)
                return {};
        }
        return QColor(channels[0], channels[1], channels[2]);
    }

    static QColor readFile(const QString &path)
    {
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
            return {};
        QString group;
        while (!file.atEnd()) {
            const QString line = QString::fromUtf8(file.readLine()).trimmed();
            if (line.startsWith(QLatin1Char('[')) && line.endsWith(QLatin1Char(']'))) {
                group = line.mid(1, line.size() - 2);
            } else if (group == QLatin1String("General")) {
                const int eq = line.indexOf(QLatin1Char('='));
                if (eq > 0 && line.left(eq).trimmed() == QLatin1String("AccentColor"))
                    return parse(line.mid(eq + 1));
            }
        }
        return {};
    }

    static QColor current()
    {
        const QColor forced = parse(qEnvironmentVariable("DYLANOS_ACCENT"));
        if (forced.isValid())
            return forced;
        const QColor stored = readFile(configFile());
        return stored.isValid() ? stored : fallback();
    }

    // Publica el acento antes de cargar QML; el objeto vive con el motor.
    static DylanosAccent *install(QQmlEngine *engine)
    {
        auto *accent = new DylanosAccent(engine);
        engine->rootContext()->setContextProperty(QStringLiteral("dylanosAccent"), accent);
        return accent;
    }

Q_SIGNALS:
    void colorChanged();

private:
    void rewatchFile()
    {
        const QString file = configFile();
        if (QFile::exists(file) && !m_watcher.files().contains(file))
            m_watcher.addPath(file);
    }

    void reload()
    {
        rewatchFile();
        const QColor next = current();
        if (next == m_color)
            return;
        m_color = next;
        Q_EMIT colorChanged();
    }

    QColor m_color;
    QFileSystemWatcher m_watcher;
    QTimer m_debounce;
};
