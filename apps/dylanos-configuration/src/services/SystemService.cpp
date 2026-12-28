#include "SystemService.h"

#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusReply>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFileSystemWatcher>
#include <QProcess>
#include <QRegularExpression>
#include <QSet>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QSysInfo>
#include <QTimer>
#include <QUrl>

#include <sys/sysinfo.h>
#include <unistd.h>

#include <algorithm>
#include <cmath>

static QString expandPath(const QString &p)
{
    QString out = p;
    if (out.startsWith(QLatin1String("~/")))
        out = QDir::homePath() + out.mid(1);
    return out;
}

static QStringList schemeSearchPaths()
{
    return {QStringLiteral("/usr/share/color-schemes"),
            QDir::homePath() + QStringLiteral("/.local/share/color-schemes")};
}

SystemService::SystemService(QObject *parent)
    : QObject(parent)
{
    const QString configDir = QDir::homePath() + QStringLiteral("/.config");
    m_watcher.addPath(configDir);
    m_watcher.addPath(configDir + QStringLiteral("/kdeglobals"));
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, &SystemService::reloadTheme);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, &SystemService::reloadTheme);
    m_iconTheme = iconThemeName();

    // NO precargar audio/network/bluetooth/iconThemes/installedApps/sysInfo al inicio
    // Se cargan bajo demanda (lazy) cuando la UI los solicita vía *Cached() + refresh*()
}

bool SystemService::has(const QString &program) const
{
    return !QStandardPaths::findExecutable(program).isEmpty();
}

QString SystemService::exec(const QString &program, const QStringList &args, int timeoutMs) const
{
    m_lastError.clear();
    QProcess process;
    process.start(program, args);
    if (!process.waitForStarted(3000)) {
        m_lastError = QStringLiteral("No se pudo ejecutar %1").arg(program);
        return QString();
    }
    if (!process.waitForFinished(timeoutMs)) {
        m_lastError = QStringLiteral("%1 no respondió").arg(program);
        process.kill();
        return QString();
    }
    const QString out = QString::fromUtf8(process.readAllStandardOutput()).trimmed();
    const QString err = QString::fromUtf8(process.readAllStandardError()).trimmed();
    if (process.exitStatus() != QProcess::NormalExit || process.exitCode() != 0) {
        m_lastError = err.isEmpty() ? out : err;
        if (m_lastError.isEmpty())
            m_lastError = QStringLiteral("%1 terminó con error").arg(program);
        return out;
    }
    if (!err.isEmpty() && out.isEmpty())
        return err;
    return out;
}

void SystemService::launchDetached(const QString &program, const QStringList &args)
{
    if (!has(program)) {
        emit actionFailed(QStringLiteral("%1 no está instalado").arg(program));
        return;
    }
    QProcess::startDetached(program, args);
}

/* --------------------- Helpers asíncronos --------------------- */

void SystemService::runAsync(const QString &program, const QStringList &args, const QString &tag)
{
    if (!has(program)) {
        emit actionFailed(QStringLiteral("%1 no está instalado").arg(program));
        return;
    }
    QProcess *process = new QProcess(this);
    process->setProperty("dylanos-async-tag", tag);
    connect(process, &QProcess::finished, this, [this, process, tag](int code, QProcess::ExitStatus status) {
        onProcessFinished(tag, code, status);
        process->deleteLater();
    });
    process->start(program, args);
}

void SystemService::openKcm(const QVariantList &candidates)
{
    if (kcmShell().isEmpty()) {
        emit actionFailed(QStringLiteral("No hay kcmshell disponible en este sistema"));
        return;
    }
    m_kcmCandidates.clear();
    for (const QVariant &candidate : candidates)
        m_kcmCandidates.append(candidate.toString());
    m_kcmIndex = 0;
    ++m_kcmGeneration;
    probeNextKcm();
}

void SystemService::probeNextKcm()
{
    if (m_kcmIndex >= m_kcmCandidates.size()) {
        emit actionFailed(QStringLiteral("No se encontró el módulo de configuración solicitado"));
        return;
    }
    const QString shell = kcmShell();
    if (shell.isEmpty()) {
        emit actionFailed(QStringLiteral("No hay kcmshell disponible en este sistema"));
        return;
    }
    const QString candidate = m_kcmCandidates.at(m_kcmIndex++);
    const int generation = m_kcmGeneration;
    auto *probe = new QProcess(this);
    probe->setProperty("dylanos-kcm-candidate", candidate);

    // Un módulo válido abre su ventana y sigue vivo; uno inválido termina
    // enseguida. La comprobación es asíncrona: nunca se bloquea el hilo de UI
    // durante los 2 s de espera que antes congelaban la ventana.
    auto *timeout = new QTimer(probe);
    timeout->setSingleShot(true);
    connect(timeout, &QTimer::timeout, this, [this, probe, shell, generation]() {
        if (generation != m_kcmGeneration)
            return;
        probe->setProperty("dylanos-kcm-accepted", true);
        const QString accepted = probe->property("dylanos-kcm-candidate").toString();
        probe->kill();
        QProcess::startDetached(shell, {accepted});
        m_kcmCandidates.clear();
    });

    connect(probe, &QProcess::started, this, [timeout]() { timeout->start(2000); });
    connect(probe, &QProcess::errorOccurred, this, [this, probe, generation](QProcess::ProcessError error) {
        if (error != QProcess::FailedToStart || generation != m_kcmGeneration)
            return;
        probe->deleteLater();
        probeNextKcm();
    });
    connect(probe, &QProcess::finished, this, [this, probe, shell, generation](int code, QProcess::ExitStatus status) {
        if (generation != m_kcmGeneration || probe->property("dylanos-kcm-accepted").toBool()) {
            probe->deleteLater();
            return;
        }
        const QString candidate = probe->property("dylanos-kcm-candidate").toString();
        const bool moduleOk = status == QProcess::NormalExit && code == 0;
        probe->deleteLater();
        if (moduleOk) {
            QProcess::startDetached(shell, {candidate});
            m_kcmCandidates.clear();
        } else {
            probeNextKcm();
        }
    });
    probe->start(shell, {candidate});
}

QString SystemService::kcmShell() const
{
    if (has(QStringLiteral("kcmshell6"))) return QStringLiteral("kcmshell6");
    if (has(QStringLiteral("kcmshell5"))) return QStringLiteral("kcmshell5");
    return QString();
}


/* --------------------------- Sistema ------------------------------ */

// Versión del sistema: la declara scripts/stage.py en /usr/lib/os-release e
// /etc/dylanos-release (DYLANOS_VERSION). Solo se confía en os-release cuando
// describe DylanOS (en el host de desarrollo es la de Debian). Sin os-release
// de DylanOS se usa la constante de CMake (DYLANOS_RELEASE), única copia del
// literal de versión en este componente.
QString SystemService::version() const
{
    QFile release(QStringLiteral("/usr/lib/os-release"));
    bool isDylanOs = false;
    QString versionId;
    if (release.open(QIODevice::ReadOnly | QIODevice::Text)) {
        while (!release.atEnd()) {
            const QString line = QString::fromUtf8(release.readLine()).trimmed();
            if (line == QLatin1String("ID=dylanos"))
                isDylanOs = true;
            else if (line.startsWith(QLatin1String("VERSION_ID=")))
                versionId = line.mid(11).remove(QLatin1Char('"'));
        }
    }
    if (isDylanOs && !versionId.isEmpty())
        return versionId;
    QFile dylan(QStringLiteral("/etc/dylanos-release"));
    if (dylan.open(QIODevice::ReadOnly | QIODevice::Text)) {
        const QString first = QString::fromUtf8(dylan.readLine()).trimmed();
        if (first.startsWith(QLatin1String("DylanOS ")))
            return first.mid(8).trimmed();
    }
    return QStringLiteral(DYLANOS_VERSION);
}

// Canal de lanzamiento derivado del sufijo de la versión (pre-beta, beta…).
QString SystemService::releaseChannel() const
{
    const QString base = version().split(QLatin1Char('+')).value(0);
    if (base.contains(QLatin1String("pre-beta")))
        return QStringLiteral("Pre-beta");
    if (base.contains(QLatin1String("beta")))
        return QStringLiteral("Beta");
    if (base.contains(QLatin1String("rc")))
        return QStringLiteral("Candidata");
    return QStringLiteral("Estable");
}

QVariantMap SystemService::sysInfo() const
{
    QVariantMap info;
    QString pretty, version, base;
    QFile release(QStringLiteral("/usr/lib/os-release"));
    if (release.open(QIODevice::ReadOnly | QIODevice::Text)) {
        while (!release.atEnd()) {
            const QString line = QString::fromUtf8(release.readLine()).trimmed();
            if (line.startsWith(QLatin1String("PRETTY_NAME=")))
                pretty = line.mid(12).remove(QLatin1Char('"'));
            else if (line.startsWith(QLatin1String("VERSION=")))
                version = line.mid(8).remove(QLatin1Char('"'));
            else if (line.startsWith(QLatin1String("ID_LIKE=")))
                base = line.mid(8).remove(QLatin1Char('"'));
        }
    }
    if (QFile::exists(QStringLiteral("/etc/dylanos-release")))
        pretty = QStringLiteral("DylanOS");
    QFile cpufile(QStringLiteral("/proc/cpuinfo"));
    QString cpu;
    if (cpufile.open(QIODevice::ReadOnly | QIODevice::Text)) {
        while (!cpufile.atEnd()) {
            const QString line = QString::fromUtf8(cpufile.readLine());
            // "model name" (x86) y "Hardware" (ARM de 32 bits): el kernel omite
            // "model name" cuando la marca del CPUID está vacía (p. ej. QEMU
            // TCG con -cpu max) y la página quedaba en "—".
            if (line.startsWith(QLatin1String("model name"))
                || line.startsWith(QLatin1String("Hardware"))) {
                const QString model = line.section(QLatin1Char(':'), 1).trimmed();
                if (!model.isEmpty()) {
                    cpu = model;
                    break;
                }
            }
        }
    }
    if (cpu.isEmpty()) {
        const QString lscpu = exec(QStringLiteral("lscpu"), QStringList(), 5000);
        for (const QString &line : lscpu.split(QLatin1Char('\n'))) {
            if (line.startsWith(QLatin1String("Model name:"))) {
                const QString model = line.mid(line.indexOf(QLatin1Char(':')) + 1).trimmed();
                if (!model.isEmpty()) {
                    cpu = model;
                    break;
                }
            }
        }
    }
    if (cpu.isEmpty()) {
        const long cores = sysconf(_SC_NPROCESSORS_ONLN);
        if (cores == 1)
            cpu = QStringLiteral("Procesador de 1 núcleo");
        else if (cores > 1)
            cpu = QStringLiteral("Procesador de %1 núcleos").arg(cores);
    }
    QFile memfile(QStringLiteral("/proc/meminfo"));
    qint64 memKb = 0;
    if (memfile.open(QIODevice::ReadOnly | QIODevice::Text)) {
        const QString first = QString::fromUtf8(memfile.readLine());
        memKb = first.section(QLatin1Char(':'), 1).simplified().split(QLatin1Char(' ')).value(0).toLongLong();
    }
    QString product;
    QFile productFile(QStringLiteral("/sys/devices/virtual/dmi/id/product_name"));
    if (productFile.open(QIODevice::ReadOnly))
        product = QString::fromUtf8(productFile.readAll()).trimmed();

    struct sysinfo si;
    double uptimeHours = 0;
    if (sysinfo(&si) == 0)
        uptimeHours = si.uptime / 3600.0;

    info.insert(QStringLiteral("distro"), pretty.isEmpty() ? QStringLiteral("DylanOS") : pretty);
    info.insert(QStringLiteral("version"), version.isEmpty() ? QStringLiteral(DYLANOS_VERSION) : version);
    info.insert(QStringLiteral("base"), base.isEmpty() ? QStringLiteral("debian") : base);
    info.insert(QStringLiteral("kernel"), QSysInfo::kernelVersion());
    info.insert(QStringLiteral("arch"), QSysInfo::currentCpuArchitecture());
    info.insert(QStringLiteral("cpu"), cpu);
    // MemTotal recorta la memoria reservada por el firmware: 8 GB físicos se
    // leen como ~7,6 GiB. La RAM se vende en potencias de dos, así que se
    // redondea al entero más cercano y se ajusta a la potencia de dos más
    // próxima cuando queda a menos del 10 % (7,6→8, 15,4→16, 11,6→12).
    QString memoryGb;
    if (memKb > 0) {
        const double gib = memKb / (1024.0 * 1024.0);
        double shown = std::round(gib);
        for (double size = 2.0; size <= 128.0; size *= 2.0) {
            if (std::abs(gib - size) <= size * 0.10) {
                shown = size;
                break;
            }
        }
        memoryGb = shown < 1.0
                      ? QString::number(gib, 'f', 1) + QStringLiteral(" GB")
                      : QString::number(int(shown)) + QStringLiteral(" GB");
    }
    info.insert(QStringLiteral("memoryGb"), memoryGb);
    info.insert(QStringLiteral("device"), product);
    info.insert(QStringLiteral("hostname"), QSysInfo::machineHostName());
    info.insert(QStringLiteral("uptimeHours"), uptimeHours);
    return info;
}

/* ------------------------ Config y tema --------------------------- */

QString SystemService::configPath(const QString &file) const
{
    if (QDir::isAbsolutePath(file))
        return file;
    return QDir::homePath() + QStringLiteral("/.config/") + file;
}

QString SystemService::readKey(const QString &file, const QString &group, const QString &key) const
{
    QFile f(file);
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text))
        return QString();
    QString current;
    while (!f.atEnd()) {
        const QString line = QString::fromUtf8(f.readLine()).trimmed();
        if (line.startsWith(QLatin1Char('[')) && line.endsWith(QLatin1Char(']')))
            current = line.mid(1, line.length() - 2);
        else if (current == group && line.startsWith(key + QLatin1Char('=')))
            return line.mid(key.length() + 1).trimmed();
    }
    return QString();
}

bool SystemService::writeKey(const QString &file, const QString &group, const QString &key, const QString &value)
{
    const QString tool = has(QStringLiteral("kwriteconfig6")) ? QStringLiteral("kwriteconfig6")
                                                              : QStringLiteral("kwriteconfig5");
    if (!has(tool)) {
        m_lastError = QStringLiteral("kwriteconfig no está disponible");
        return false;
    }
    exec(tool, {QStringLiteral("--file"), file, QStringLiteral("--group"), group,
                QStringLiteral("--key"), key, value});
    return m_lastError.isEmpty();
}

bool SystemService::configBool(const QString &file, const QString &group, const QString &key) const
{
    const QString v = readKey(configPath(file), group, key).toLower();
    return v == QLatin1String("true") || v == QLatin1String("1") || v == QLatin1String("yes");
}

QString SystemService::configString(const QString &file, const QString &group, const QString &key) const
{
    return readKey(configPath(file), group, key);
}

bool SystemService::writeConfig(const QString &file, const QString &group, const QString &key, const QString &value)
{
    return writeKey(configPath(file), group, key, value);
}

bool SystemService::isDarkSchemeFile(const QString &path) const
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text))
        return true;
    bool inWindow = false;
    const QRegularExpression re(QStringLiteral("(\\d+)\\s*,\\s*(\\d+)\\s*,\\s*(\\d+)"));
    while (!f.atEnd()) {
        const QString line = QString::fromUtf8(f.readLine()).trimmed();
        if (line.startsWith(QLatin1Char('['))) {
            inWindow = (line == QLatin1String("[Colors:Window]"));
            continue;
        }
        if (inWindow && line.startsWith(QLatin1String("BackgroundNormal="))) {
            const auto match = re.match(line);
            if (match.hasMatch()) {
                const int r = match.captured(1).toInt();
                const int g = match.captured(2).toInt();
                const int b = match.captured(3).toInt();
                return (0.299 * r + 0.587 * g + 0.114 * b) < 128.0;
            }
        }
    }
    return true;
}

QString SystemService::currentSchemeFile() const
{
    QString name = readKey(configPath("kdeglobals"), QStringLiteral("General"), QStringLiteral("ColorScheme"));
    if (name.isEmpty())
        name = QStringLiteral("DylanOSDark");
    for (const QString &dir : schemeSearchPaths()) {
        const QString candidate = dir + QLatin1Char('/') + name + QStringLiteral(".colors");
        if (QFile::exists(candidate))
            return candidate;
    }
    for (const QString &dir : schemeSearchPaths()) {
        QDir d(dir);
        const QStringList files = d.entryList(QStringList() << QStringLiteral("*.colors"), QDir::Files);
        for (const QString &f : files) {
            QFile scheme(dir + QLatin1Char('/') + f);
            if (scheme.open(QIODevice::ReadOnly | QIODevice::Text)) {
                const QString content = QString::fromUtf8(scheme.readAll());
                if (content.contains(QStringLiteral("Name=") + name))
                    return dir + QLatin1Char('/') + f;
            }
        }
    }
    return QString();
}

bool SystemService::dark() const
{
    const QString file = currentSchemeFile();
    if (file.isEmpty())
        return true;
    return isDarkSchemeFile(file);
}

void SystemService::reloadTheme()
{
    // plasma-apply-colorscheme puede reemplazar kdeglobals de forma atómica:
    // si el watcher perdió la ruta al reescribirse el archivo, se repone.
    const QString configDir = QDir::homePath() + QStringLiteral("/.config");
    const QString path = configDir + QStringLiteral("/kdeglobals");
    if (!m_watcher.directories().contains(configDir))
        m_watcher.addPath(configDir);
    if (!m_watcher.files().contains(path))
        m_watcher.addPath(path);
    if (!QFileInfo::exists(path))
        QTimer::singleShot(50, this, &SystemService::reloadTheme);
    emit darkChanged();

    // La clave del tema de iconos vive en el mismo archivo: notificar si cambió.
    const QString icons = iconThemeName();
    if (icons != m_iconTheme) {
        m_iconTheme = icons;
        emit iconThemeChanged();
    }
}

/* ------------------------ Tema de iconos ------------------------- */

QString SystemService::iconThemeName() const
{
    return readKey(configPath(QStringLiteral("kdeglobals")),
                   QStringLiteral("Icons"), QStringLiteral("Theme"));
}

QVariantList SystemService::iconThemes()
{
    QVariantList result;
    QSet<QString> seen;
    // Rutas de búsqueda estándar del XDG Icon Theme Specification.
    QStringList dirs{QDir::homePath() + QStringLiteral("/.icons")};
    dirs.append(QStandardPaths::locateAll(QStandardPaths::GenericDataLocation,
                                          QStringLiteral("icons"),
                                          QStandardPaths::LocateDirectory));
    const QStringList dataDirs = QString::fromLocal8Bit(qgetenv("XDG_DATA_DIRS"))
                                     .split(QLatin1Char(':'), Qt::SkipEmptyParts);
    for (const QString &dataDir : dataDirs)
        dirs.append(QDir(dataDir).filePath(QStringLiteral("icons")));
    dirs << QStringLiteral("/usr/local/share/icons") << QStringLiteral("/usr/share/icons");
    dirs.removeDuplicates();
    for (const QString &dirPath : dirs) {
        const QDir dir(dirPath);
        if (!dir.exists())
            continue;
        const QStringList entries = dir.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
        for (const QString &entry : entries) {
            if (seen.contains(entry))
                continue;
            const QString index = dirPath + QLatin1Char('/') + entry + QStringLiteral("/index.theme");
            const QString display = readKey(index, QStringLiteral("Icon Theme"), QStringLiteral("Name"));
            if (display.isEmpty())
                continue; // sin index.theme no es un tema de iconos
            if (readKey(index, QStringLiteral("Icon Theme"), QStringLiteral("Hidden")).toLower()
                    == QLatin1String("true"))
                continue;
            seen.insert(entry);
            QVariantMap item;
            item.insert(QStringLiteral("name"), entry);
            item.insert(QStringLiteral("display"), display);
            item.insert(QStringLiteral("comment"),
                        readKey(index, QStringLiteral("Icon Theme"), QStringLiteral("Comment")));
            // DylanIcons primero en la lista.
            item.insert(QStringLiteral("dylanos"), entry.startsWith(QLatin1String("DylanIcons")));
            result.append(item);
        }
    }
    std::stable_sort(result.begin(), result.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value("dylanos").toBool() && !b.toMap().value("dylanos").toBool();
    });
    return result;
}

bool SystemService::applyIconTheme(const QString &name)
{
    bool known = false;
    for (const QVariant &entry : iconThemes()) {
        if (entry.toMap().value(QStringLiteral("name")).toString() == name) {
            known = true;
            break;
        }
    }
    if (!known) {
        m_lastError = QStringLiteral("El tema de iconos no está instalado");
        emit actionFailed(m_lastError);
        return false;
    }
    if (name == m_iconTheme)
        return true;
    if (!writeKey(QStringLiteral("kdeglobals"), QStringLiteral("Icons"), QStringLiteral("Theme"), name)) {
        emit actionFailed(m_lastError);
        return false;
    }
    m_iconTheme = name;
    emit iconThemeChanged();
    return true;
}

/* -------------------------- Apariencia ---------------------------- */

QVariantList SystemService::colorSchemes()
{
    QVariantList result;
    for (const QString &dir : schemeSearchPaths()) {
        const QDir d(dir);
        const QStringList files = d.entryList(QStringList() << QStringLiteral("*.colors"), QDir::Files);
        for (const QString &f : files) {
            const QString path = dir + QLatin1Char('/') + f;
            QString name = readKey(path, QStringLiteral("KDE"), QStringLiteral("Name"));
            if (name.isEmpty())
                name = f.chopped(QStringLiteral(".colors").length());
            QVariantMap entry;
            entry.insert(QStringLiteral("name"), name);
            entry.insert(QStringLiteral("dark"), isDarkSchemeFile(path));
            entry.insert(QStringLiteral("file"), path);
            result.append(entry);
        }
    }
    return result;
}

bool SystemService::applyColorScheme(const QString &name)
{
    if (!has(QStringLiteral("plasma-apply-colorscheme"))) {
        m_lastError = QStringLiteral("plasma-apply-colorscheme no está disponible");
        emit actionFailed(m_lastError);
        return false;
    }
    exec(QStringLiteral("plasma-apply-colorscheme"), {name}, 20000);
    if (!m_lastError.isEmpty()) {
        emit actionFailed(m_lastError);
        return false;
    }
    if (has(QStringLiteral("dylanos-theme-wallpaper")))
        QProcess::startDetached(QStringLiteral("dylanos-theme-wallpaper"), QStringList());
    emit darkChanged();
    return true;
}

QString SystemService::resolveWallpaperImage(const QString &dir) const
{
    QDir base(dir);
    const QStringList patterns = {QStringLiteral("contents/images/*dark*"),
                                  QStringLiteral("contents/images/*Dark*"),
                                  QStringLiteral("contents/images/1280x720.png"),
                                  QStringLiteral("contents/images/1920x1080.png"),
                                  QStringLiteral("contents/images/*")};
    for (const QString &pattern : patterns) {
        const QStringList matches = base.entryList(QStringList() << pattern.split(QLatin1Char('/')).value(1),
                                                   QDir::Files, QDir::Name);
        const QString sub = pattern.section(QLatin1Char('/'), 0, 1);
        for (const QString &m : matches) {
            const QString candidate = base.filePath(sub + QLatin1Char('/') + m);
            if (QFileInfo(candidate).suffix().toLower() == QStringLiteral("png")
                || QFileInfo(candidate).suffix().toLower() == QStringLiteral("jpg"))
                return candidate;
        }
    }
    return QString();
}

QVariantList SystemService::wallpapers()
{
    QVariantList result;
    QStringList dirs{QStringLiteral("/usr/share/wallpapers"),
                     QDir::homePath() + QStringLiteral("/.local/share/wallpapers")};
    for (const QString &dir : dirs) {
        const QDir d(dir);
        if (!d.exists())
            continue;
        for (const QString &entry : d.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name)) {
            const QString path = resolveWallpaperImage(dir + QLatin1Char('/') + entry);
            if (path.isEmpty())
                continue;
            QVariantMap wp;
            wp.insert(QStringLiteral("name"), entry);
            wp.insert(QStringLiteral("path"), path);
            // Los fondos de DylanOS aparecen primero en la galería.
            wp.insert(QStringLiteral("dylanos"), entry.startsWith(QLatin1String("DylanOS")));
            result.append(wp);
        }
    }
    std::stable_sort(result.begin(), result.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value("dylanos").toBool() && !b.toMap().value("dylanos").toBool();
    });
    return result;
}

bool SystemService::applyWallpaper(const QString &path)
{
    if (!has(QStringLiteral("plasma-apply-wallpaperimage"))) {
        m_lastError = QStringLiteral("plasma-apply-wallpaperimage no está disponible");
        emit actionFailed(m_lastError);
        return false;
    }
    exec(QStringLiteral("plasma-apply-wallpaperimage"), {path}, 30000);
    if (!m_lastError.isEmpty()) {
        emit actionFailed(m_lastError);
        return false;
    }
    return true;
}

void SystemService::applyCursor(const QString &theme)
{
    if (has(QStringLiteral("plasma-apply-cursortheme")))
        exec(QStringLiteral("plasma-apply-cursortheme"), {theme}, 20000);
}

bool SystemService::glassEnabled()
{
    return configString(QStringLiteral("kwinrc"), QStringLiteral("org.kde.kdecoration2"),
                        QStringLiteral("theme")).endsWith(QStringLiteral("-Glass"));
}

// Crimson-glass: el marco translúcido es lo que da a KWin una región donde
// desenfocar, así que apagar el acabado es volver al marco opaco y dejar la
// translucencia en su sitio. Los grupos Effect-blur y Effect-translucency son
// los nombres con los que blur.kcfg y ScriptedEffect leen kwinrc.
bool SystemService::setGlassEnabled(bool enabled)
{
    // Al apagar recuperamos el Crimson opaco que corresponda con el esquema de
    // color activo; al encender usamos el glass correspondiente (oscuro o claro).
    const QString scheme = configString(QStringLiteral("kdeglobals"), QStringLiteral("General"),
                                      QStringLiteral("ColorScheme"));
    const QString glassTheme = (scheme == QStringLiteral("DylanOSLight"))
        ? QStringLiteral("__aurorae__svg__DylanOS-Crimson-Glass-Light")
        : QStringLiteral("__aurorae__svg__DylanOS-Crimson-Glass");
    const QString opaque = (scheme == QStringLiteral("DylanOSLight"))
        ? QStringLiteral("__aurorae__svg__DylanOS-Crimson-Light")
        : QStringLiteral("__aurorae__svg__DylanOS-Crimson");
    struct GlassSetting { const char *group; const char *key; const char *glass; const char *plain; };
    static const GlassSetting settings[] = {
        {"org.kde.kdecoration2", "theme", "__aurorae__svg__DylanOS-Crimson-Glass", nullptr},
        {"Plugins", "translucencyEnabled", "true", "false"},
        {"Effect-blur", "BlurStrength", "15", "15"},
        {"Effect-blur", "NoiseStrength", "4", "5"},
        {"Effect-translucency", "Inactive", "80", "100"},
        {"Effect-translucency", "Dialogs", "85", "100"},
        {"Effect-translucency", "Menus", "80", "100"},
        {"Effect-translucency", "ComboboxPopups", "85", "100"},
        {"Effect-translucency", "IndividualMenuConfig", "true", "false"},
        {"Effect-translucency", "DropdownMenus", "80", "100"},
        {"Effect-translucency", "PopupMenus", "80", "100"},
        {"Effect-translucency", "TornOffMenus", "80", "100"},
        {"Effect-translucency", "MoveResize", "70", "80"},
    };
    const QString file = QStringLiteral("kwinrc");
    for (const GlassSetting &setting : settings) {
        QString value;
        if (enabled) {
            value = (QString(setting.group) == QStringLiteral("org.kde.kdecoration2")
                     && QString(setting.key) == QStringLiteral("theme"))
                ? glassTheme
                : QLatin1String(setting.glass);
        } else {
            value = setting.plain ? QLatin1String(setting.plain) : opaque;
        }
        writeConfig(file, QLatin1String(setting.group), QLatin1String(setting.key), value);
    }
    if (enabled)
        writeConfig(file, QStringLiteral("Plugins"), QStringLiteral("blurEnabled"), QStringLiteral("true"));
    if (!m_lastError.isEmpty()) {
        emit actionFailed(m_lastError);
        return false;
    }
    // Al reconfigurar KWin solo carga efectos, nunca descarga los que quedaron
    // desactivados en [Plugins]: hay que descargar la translucencia a mano.
    if (!enabled) {
        QDBusInterface effects(QStringLiteral("org.kde.kwin"), QStringLiteral("/Effects"),
                               QStringLiteral("org.kde.kwin.Effects"), QDBusConnection::sessionBus());
        if (effects.isValid())
            effects.call(QStringLiteral("unloadEffect"), QStringLiteral("translucency"));
    }
    QDBusInterface kwin(QStringLiteral("org.kde.KWin"), QStringLiteral("/KWin"),
                        QStringLiteral("org.kde.KWin"), QDBusConnection::sessionBus());
    if (!kwin.isValid()) {
        emit actionFailed(QStringLiteral("KWin no está disponible: el acabado se aplicará al reiniciar la sesión"));
        return false;
    }
    kwin.call(QStringLiteral("reconfigure"));
    return true;
}

QString SystemService::accent() const
{
    return readKey(configPath(QStringLiteral("kdeglobals")), QStringLiteral("General"), QStringLiteral("AccentColor"));
}

void SystemService::setAccent(const QString &hex)
{
    if (!writeKey(QStringLiteral("kdeglobals"), QStringLiteral("General"), QStringLiteral("AccentColor"), hex)) {
        emit actionFailed(m_lastError);
        return;
    }
    emit accentChanged();
}

/* ------------------------- Brillo --------------------------------- */

static QString backlightDevice()
{
    QDir dir(QStringLiteral("/sys/class/backlight"));
    const QStringList devices = dir.entryList(QDir::Dirs | QDir::NoDotAndDotDot);
    return devices.isEmpty() ? QString() : dir.filePath(devices.first());
}

bool SystemService::brightnessAvailable() const
{
    return !backlightDevice().isEmpty();
}

int SystemService::maxBrightness() const
{
    const QString dev = backlightDevice();
    if (dev.isEmpty())
        return 0;
    QFile f(dev + QStringLiteral("/max_brightness"));
    if (!f.open(QIODevice::ReadOnly))
        return 0;
    return QString::fromUtf8(f.readAll()).trimmed().toInt();
}

int SystemService::brightness() const
{
    const QString dev = backlightDevice();
    if (dev.isEmpty())
        return 0;
    QFile f(dev + QStringLiteral("/actual_brightness"));
    if (!f.open(QIODevice::ReadOnly))
        return 0;
    return QString::fromUtf8(f.readAll()).trimmed().toInt();
}

void SystemService::setBrightness(int value)
{
    // Vía nativa: powerdevil (el mismo agente que usa el applet de energía).
    QDBusInterface powerdevil(QStringLiteral("org.kde.Solid.PowerManagement"),
                              QStringLiteral("/org/kde/Solid/PowerManagement"),
                              QStringLiteral("org.kde.Solid.PowerManagement.Actions.BrightnessControl"),
                              QDBusConnection::sessionBus());
    if (powerdevil.isValid()) {
        QDBusReply<void> reply = powerdevil.call(QStringLiteral("setBrightness"), value);
        if (reply.isValid()) {
            emit brightnessChanged();
            return;
        }
    }
    emit actionFailed(QStringLiteral("No se pudo ajustar el brillo en este sistema"));
}

/* -------------------------- Sonido -------------------------------- */

static int parseVolumePercent(const QString &pactlOutput)
{
    const QRegularExpression re(QStringLiteral("(\\d+)%"));
    const auto match = re.match(pactlOutput);
    return match.hasMatch() ? match.captured(1).toInt() : 0;
}

static QVariantList pactlDevices(const QString &kind)
{
    QVariantList result;
    QProcess process;
    process.start(QStringLiteral("pactl"), {QStringLiteral("list"), kind});
    if (!process.waitForFinished(4000) || process.exitStatus() != QProcess::NormalExit || process.exitCode() != 0)
        return result;

    // `pactl list short` ends each row with its state (RUNNING/SUSPENDED),
    // not a human-readable description. Read the detailed records instead.
    QVariantMap current;
    const QString output = QString::fromUtf8(process.readAllStandardOutput());
    for (const QString &line : output.split(QLatin1Char('\n'))) {
        if (line.startsWith(kind == QLatin1String("sinks") ? QLatin1String("Sink #")
                                                            : QLatin1String("Source #"))) {
            if (!current.isEmpty()) {
                if (!current.contains(QStringLiteral("description")))
                    current.insert(QStringLiteral("description"), current.value(QStringLiteral("name")));
                result.append(current);
            }
            current = {};
            continue;
        }
        static const QRegularExpression namePattern(QStringLiteral("^\\s*Name: (.+)$"));
        static const QRegularExpression descriptionPattern(QStringLiteral("^\\s*Description: (.+)$"));
        const auto nameMatch = namePattern.match(line);
        const auto descriptionMatch = descriptionPattern.match(line);
        if (nameMatch.hasMatch())
            current.insert(QStringLiteral("name"), nameMatch.captured(1).trimmed());
        else if (descriptionMatch.hasMatch())
            current.insert(QStringLiteral("description"), descriptionMatch.captured(1).trimmed());
    }
    if (!current.isEmpty()) {
        if (!current.contains(QStringLiteral("description")))
            current.insert(QStringLiteral("description"), current.value(QStringLiteral("name")));
        result.append(current);
    }
    return result;
}

// Los getters síncronos devuelven el valor cacheado; la recarga es asíncrona vía refreshAudio().
QVariantMap SystemService::audio() const
{
    QVariantMap result = m_audioCache;
    if (result.isEmpty()) {
        result.insert(QStringLiteral("available"), false);
    }
    return result;
}

void SystemService::refreshAudio()
{
    if (!has(QStringLiteral("pactl"))) {
        m_audioCache.clear();
        m_audioCache.insert(QStringLiteral("available"), false);
        emit audioChanged();
        return;
    }
    m_audioCache.insert(QStringLiteral("available"), true);

    runAsync(QStringLiteral("pactl"), {QStringLiteral("list"), QStringLiteral("sinks")}, QStringLiteral("audio:pactl:sinks"));
    runAsync(QStringLiteral("pactl"), {QStringLiteral("list"), QStringLiteral("sources")}, QStringLiteral("audio:pactl:sources"));
    runAsync(QStringLiteral("pactl"), {QStringLiteral("get-default-sink")}, QStringLiteral("audio:pactl:defaultSink"));
    runAsync(QStringLiteral("pactl"), {QStringLiteral("get-default-source")}, QStringLiteral("audio:pactl:defaultSource"));
    runAsync(QStringLiteral("pactl"), {QStringLiteral("get-sink-volume"), QStringLiteral("@DEFAULT_SINK@")}, QStringLiteral("audio:pactl:volume"));
    runAsync(QStringLiteral("pactl"), {QStringLiteral("get-source-volume"), QStringLiteral("@DEFAULT_SOURCE@")}, QStringLiteral("audio:pactl:micVolume"));
    runAsync(QStringLiteral("pactl"), {QStringLiteral("get-sink-mute"), QStringLiteral("@DEFAULT_SINK@")}, QStringLiteral("audio:pactl:muted"));
    runAsync(QStringLiteral("pactl"), {QStringLiteral("get-source-mute"), QStringLiteral("@DEFAULT_SOURCE@")}, QStringLiteral("audio:pactl:micMuted"));
}

bool SystemService::setSinkVolume(int percent)
{
    exec(QStringLiteral("pactl"), {QStringLiteral("set-sink-volume"), QStringLiteral("@DEFAULT_SINK@"),
                                   QStringLiteral("%1%").arg(percent)});
    return m_lastError.isEmpty();
}

bool SystemService::setMicVolume(int percent)
{
    exec(QStringLiteral("pactl"), {QStringLiteral("set-source-volume"), QStringLiteral("@DEFAULT_SOURCE@"),
                                   QStringLiteral("%1%").arg(percent)});
    return m_lastError.isEmpty();
}

bool SystemService::setSinkMute(bool mute)
{
    exec(QStringLiteral("pactl"), {QStringLiteral("set-sink-mute"), QStringLiteral("@DEFAULT_SINK@"),
                                   mute ? QStringLiteral("1") : QStringLiteral("0")});
    return m_lastError.isEmpty();
}

bool SystemService::setMicMute(bool mute)
{
    exec(QStringLiteral("pactl"), {QStringLiteral("set-source-mute"), QStringLiteral("@DEFAULT_SOURCE@"),
                                   mute ? QStringLiteral("1") : QStringLiteral("0")});
    return m_lastError.isEmpty();
}

bool SystemService::setDefaultSink(const QString &name)
{
    exec(QStringLiteral("pactl"), {QStringLiteral("set-default-sink"), name});
    return m_lastError.isEmpty();
}

bool SystemService::setDefaultSource(const QString &name)
{
    exec(QStringLiteral("pactl"), {QStringLiteral("set-default-source"), name});
    return m_lastError.isEmpty();
}

/* --------------------------- Red ---------------------------------- */

// Los getters síncronos devuelven el valor cacheado; la recarga es asíncrona vía refreshNetwork().
QVariantMap SystemService::network() const
{
    QVariantMap result = m_networkCache;
    if (result.isEmpty()) {
        result.insert(QStringLiteral("available"), false);
        result.insert(QStringLiteral("wifiEnabled"), false);
        result.insert(QStringLiteral("networks"), QVariantList());
    }
    return result;
}

void SystemService::refreshNetwork()
{
    if (!has(QStringLiteral("nmcli"))) {
        m_networkCache.clear();
        m_networkCache.insert(QStringLiteral("available"), false);
        m_networkCache.insert(QStringLiteral("wifiEnabled"), false);
        m_networkCache.insert(QStringLiteral("networks"), QVariantList());
        emit networkChanged();
        return;
    }
    m_networkCache.insert(QStringLiteral("available"), true);

    runAsync(QStringLiteral("nmcli"), {QStringLiteral("radio"), QStringLiteral("wifi")}, QStringLiteral("network:nmcli:wifi"));
    runAsync(QStringLiteral("nmcli"), {QStringLiteral("-g"), QStringLiteral("IN-USE,SSID,SIGNAL,SECURITY"), QStringLiteral("device"), QStringLiteral("wifi"), QStringLiteral("list")}, QStringLiteral("network:nmcli:list"));
    runAsync(QStringLiteral("nmcli"), {QStringLiteral("-g"), QStringLiteral("TYPE,STATE"), QStringLiteral("device"), QStringLiteral("status")}, QStringLiteral("network:nmcli:devices"));
}

bool SystemService::setWifi(bool enabled)
{
    exec(QStringLiteral("nmcli"), {QStringLiteral("radio"), QStringLiteral("wifi"),
                                   enabled ? QStringLiteral("on") : QStringLiteral("off")});
    if (!m_lastError.isEmpty()) {
        emit actionFailed(m_lastError);
        return false;
    }
    return true;
}

void SystemService::connectWifi(const QString &ssid, const QString &password)
{
    QStringList args{QStringLiteral("device"), QStringLiteral("wifi"), QStringLiteral("connect"), ssid};
    if (!password.isEmpty())
        args << QStringLiteral("password") << password;
    QProcess *process = new QProcess(this);
    process->start(QStringLiteral("nmcli"), args);
    connect(process, &QProcess::finished, this, [this, process, ssid](int code, QProcess::ExitStatus) {
        const QString out = QString::fromUtf8(process->readAllStandardOutput());
        const QString err = QString::fromUtf8(process->readAllStandardError());
        process->deleteLater();
        emit taskDone(QStringLiteral("wifi:%1").arg(ssid), code == 0,
                      code == 0 ? out : (err.isEmpty() ? out : err));
    });
}

QString SystemService::activeConnectionInfo()
{
    const QString show = exec(QStringLiteral("nmcli"),
                              {QStringLiteral("-g"), QStringLiteral("IP4.GATEWAY,IP4.ADDRESS"),
                               QStringLiteral("device"), QStringLiteral("show")});
    return show.trimmed();
}

/* ------------------------- Bluetooth ------------------------------ */

// Los getters síncronos devuelven el valor cacheado; la recarga es asíncrona vía refreshBluetooth().
QVariantMap SystemService::bluetooth() const
{
    QVariantMap result = m_bluetoothCache;
    if (result.isEmpty()) {
        result.insert(QStringLiteral("available"), false);
        result.insert(QStringLiteral("powered"), false);
        result.insert(QStringLiteral("devices"), QVariantList());
    }
    return result;
}

void SystemService::refreshBluetooth()
{
    if (!has(QStringLiteral("bluetoothctl"))) {
        m_bluetoothCache.clear();
        m_bluetoothCache.insert(QStringLiteral("available"), false);
        m_bluetoothCache.insert(QStringLiteral("powered"), false);
        m_bluetoothCache.insert(QStringLiteral("devices"), QVariantList());
        emit bluetoothChanged();
        return;
    }
    m_bluetoothCache.insert(QStringLiteral("available"), true);

    runAsync(QStringLiteral("bluetoothctl"), {QStringLiteral("show")}, QStringLiteral("bluetooth:show"));
    runAsync(QStringLiteral("bluetoothctl"), {QStringLiteral("devices"), QStringLiteral("Paired")}, QStringLiteral("bluetooth:devices"));
}

bool SystemService::setBluetooth(bool enabled)
{
    exec(QStringLiteral("bluetoothctl"), {QStringLiteral("power"),
                                          enabled ? QStringLiteral("on") : QStringLiteral("off")});
    if (!m_lastError.isEmpty()) {
        emit actionFailed(m_lastError);
        return false;
    }
    return true;
}

void SystemService::btConnect(const QString &mac)
{
    runAsync(QStringLiteral("bluetoothctl"), {QStringLiteral("connect"), mac}, QStringLiteral("bt:connect:%1").arg(mac));
}

void SystemService::btDisconnect(const QString &mac)
{
    runAsync(QStringLiteral("bluetoothctl"), {QStringLiteral("disconnect"), mac}, QStringLiteral("bt:disconnect:%1").arg(mac));
}

bool SystemService::btRemove(const QString &mac)
{
    exec(QStringLiteral("bluetoothctl"), {QStringLiteral("remove"), mac});
    return m_lastError.isEmpty();
}

/* -------------------------- Energía ------------------------------- */

QVariantMap SystemService::power()
{
    QVariantMap power;
    if (has(QStringLiteral("powerprofilesctl"))) {
        const QString profile = exec(QStringLiteral("powerprofilesctl"), {QStringLiteral("get")});
        power.insert(QStringLiteral("available"), true);
        power.insert(QStringLiteral("profile"), profile.trimmed());
    } else {
        power.insert(QStringLiteral("available"), false);
    }
    QDir batteryDir(QStringLiteral("/sys/class/power_supply"));
    QVariantMap battery;
    battery.insert(QStringLiteral("present"), false);
    for (const QString &entry : batteryDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        if (!entry.startsWith(QLatin1String("BAT")))
            continue;
        QFile capacity(batteryDir.filePath(entry + QStringLiteral("/capacity")));
        QFile status(batteryDir.filePath(entry + QStringLiteral("/status")));
        if (!capacity.open(QIODevice::ReadOnly))
            continue;
        battery.insert(QStringLiteral("present"), true);
        battery.insert(QStringLiteral("percent"), QString::fromUtf8(capacity.readAll()).trimmed().toInt());
        battery.insert(QStringLiteral("charging"),
                       status.open(QIODevice::ReadOnly)
                           && QString::fromUtf8(status.readAll()).trimmed() == QLatin1String("Charging"));
        break;
    }
    power.insert(QStringLiteral("battery"), battery);
    return power;
}

bool SystemService::setPowerProfile(const QString &profile)
{
    if (!has(QStringLiteral("powerprofilesctl"))) {
        emit actionFailed(QStringLiteral("power-profiles-daemon no está disponible"));
        return false;
    }
    exec(QStringLiteral("powerprofilesctl"), {QStringLiteral("set"), profile});
    if (!m_lastError.isEmpty()) {
        emit actionFailed(m_lastError);
        return false;
    }
    return true;
}

/* ----------------------- Almacenamiento --------------------------- */

QVariantMap SystemService::storage() const
{
    QStorageInfo root(QStringLiteral("/"));
    QVariantMap storage;
    storage.insert(QStringLiteral("totalGb"), static_cast<int>(root.bytesTotal() / (1024 * 1024 * 1024)));
    storage.insert(QStringLiteral("freeGb"), static_cast<int>(root.bytesFree() / (1024 * 1024 * 1024)));
    storage.insert(QStringLiteral("usedGb"), static_cast<int>((root.bytesTotal() - root.bytesFree()) / (1024 * 1024 * 1024)));
    storage.insert(QStringLiteral("device"), root.device());
    storage.insert(QStringLiteral("filesystem"), root.fileSystemType());
    return storage;
}

bool SystemService::emptyTrash()
{
    if (has(QStringLiteral("gio"))) {
        exec(QStringLiteral("gio"), {QStringLiteral("trash"), QStringLiteral("--empty")});
        return m_lastError.isEmpty();
    }
    m_lastError = QStringLiteral("No hay una herramienta para vaciar la papelera");
    return false;
}

/* --------------------- Aplicaciones ------------------------------- */

static QVariantMap parseDesktopFile(const QString &path)
{
    QVariantMap app;
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text))
        return app;
    QString name, comment, categories, icon, execLine;
    bool noDisplay = false, hidden = false, isApplication = false;
    while (!f.atEnd()) {
        const QString line = QString::fromUtf8(f.readLine()).trimmed();
        if (line.startsWith(QLatin1Char('[')) && line != QLatin1String("[Desktop Entry]"))
            break;
        if (line.startsWith(QLatin1String("Name=")))
            name = line.mid(5);
        else if (line.startsWith(QLatin1String("Comment=")))
            comment = line.mid(8);
        else if (line.startsWith(QLatin1String("Categories=")))
            categories = line.mid(11);
        else if (line.startsWith(QLatin1String("Icon=")))
            icon = line.mid(5);
        else if (line.startsWith(QLatin1String("Exec=")))
            execLine = line.mid(5);
        else if (line == QLatin1String("NoDisplay=true"))
            noDisplay = true;
        else if (line == QLatin1String("Hidden=true"))
            hidden = true;
        else if (line == QLatin1String("Type=Application"))
            isApplication = true;
    }
    if (!isApplication || noDisplay || hidden || execLine.isEmpty())
        return QVariantMap();
    app.insert(QStringLiteral("name"), name.isEmpty() ? QFileInfo(path).completeBaseName() : name);
    app.insert(QStringLiteral("desc"), comment);
    app.insert(QStringLiteral("categories"), categories);
    app.insert(QStringLiteral("icon"), icon);
    app.insert(QStringLiteral("desktop"), QFileInfo(path).fileName());
    return app;
}

QVariantList SystemService::installedApps() const
{
    QVariantList apps;
    QDir dir(QStringLiteral("/usr/share/applications"));
    for (const QString &f : dir.entryList(QStringList() << QStringLiteral("*.desktop"), QDir::Files, QDir::Name)) {
        QVariantMap app = parseDesktopFile(dir.filePath(f));
        if (!app.isEmpty())
            apps.append(app);
    }
    return apps;
}

static QString kindToMime(const QString &kind)
{
    if (kind == QLatin1String("browser")) return QStringLiteral("x-scheme-handler/http");
    if (kind == QLatin1String("fileManager")) return QStringLiteral("inode/directory");
    if (kind == QLatin1String("mail")) return QStringLiteral("x-scheme-handler/mailto");
    if (kind == QLatin1String("media")) return QStringLiteral("video/mp4");
    return QString();
}

static QStringList kindToCategories(const QString &kind)
{
    if (kind == QLatin1String("browser")) return {QStringLiteral("WebBrowser")};
    if (kind == QLatin1String("fileManager")) return {QStringLiteral("FileManager")};
    if (kind == QLatin1String("mail")) return {QStringLiteral("Email")};
    if (kind == QLatin1String("media")) return {QStringLiteral("Player"), QStringLiteral("AudioVideo")};
    return {};
}

QString SystemService::defaultApp(const QString &kind) const
{
    if (kind == QLatin1String("browser") && has(QStringLiteral("xdg-settings")))
        return exec(QStringLiteral("xdg-settings"), {QStringLiteral("get"), QStringLiteral("default-web-browser")});
    const QString mime = kindToMime(kind);
    if (mime.isEmpty() || !has(QStringLiteral("xdg-mime")))
        return QString();
    return exec(QStringLiteral("xdg-mime"), {QStringLiteral("query"), QStringLiteral("default"), mime});
}

QVariantList SystemService::defaultAppCandidates(const QString &kind) const
{
    QVariantList result;
    const QStringList wanted = kindToCategories(kind);
    QDir dir(QStringLiteral("/usr/share/applications"));
    for (const QString &f : dir.entryList(QStringList() << QStringLiteral("*.desktop"), QDir::Files, QDir::Name)) {
        const QVariantMap app = parseDesktopFile(dir.filePath(f));
        if (app.isEmpty())
            continue;
        const QStringList cats = app.value("categories").toString().split(QLatin1Char(';'));
        for (const QString &wantedCat : wanted) {
            if (cats.contains(wantedCat)) {
                QVariantMap entry;
                entry.insert(QStringLiteral("name"), app.value("name"));
                entry.insert(QStringLiteral("desktop"), app.value("desktop"));
                result.append(entry);
                break;
            }
        }
    }
    return result;
}

bool SystemService::setDefaultApp(const QString &kind, const QString &desktopFile)
{
    if (kind == QLatin1String("browser") && has(QStringLiteral("xdg-settings"))) {
        exec(QStringLiteral("xdg-settings"), {QStringLiteral("set"), QStringLiteral("default-web-browser"), desktopFile});
        return m_lastError.isEmpty();
    }
    const QString mime = kindToMime(kind);
    if (mime.isEmpty() || !has(QStringLiteral("xdg-mime"))) {
        m_lastError = QStringLiteral("xdg-mime no está disponible");
        return false;
    }
    exec(QStringLiteral("xdg-mime"), {QStringLiteral("default"), desktopFile, mime});
    return m_lastError.isEmpty();
}

/* ------------------------ Fecha y hora ---------------------------- */

QVariantMap SystemService::dateTime()
{
    QVariantMap dt;
    if (has(QStringLiteral("timedatectl"))) {
        const QString show = exec(QStringLiteral("timedatectl"), {QStringLiteral("show"),
                                                                  QStringLiteral("-p"), QStringLiteral("Timezone"),
                                                                  QStringLiteral("-p"), QStringLiteral("NTP")});
        for (const QString &line : show.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            if (line.startsWith(QLatin1String("Timezone=")))
                dt.insert(QStringLiteral("timezone"), line.mid(9));
            else if (line.startsWith(QLatin1String("NTP=")))
                dt.insert(QStringLiteral("ntp"), line.mid(4) == QLatin1String("yes"));
        }
        dt.insert(QStringLiteral("available"), true);
    } else {
        dt.insert(QStringLiteral("available"), false);
    }
    return dt;
}

bool SystemService::setNtp(bool enabled)
{
    exec(QStringLiteral("pkexec"), {QStringLiteral("timedatectl"), QStringLiteral("set-ntp"),
                                    enabled ? QStringLiteral("true") : QStringLiteral("false")}, 60000);
    if (!m_lastError.isEmpty()) {
        emit actionFailed(QStringLiteral("No se pudo cambiar la hora automática: ") + m_lastError);
        return false;
    }
    return true;
}

bool SystemService::setTimezone(const QString &tz)
{
    exec(QStringLiteral("pkexec"), {QStringLiteral("timedatectl"), QStringLiteral("set-timezone"), tz}, 60000);
    if (!m_lastError.isEmpty()) {
        emit actionFailed(QStringLiteral("No se pudo cambiar la zona horaria: ") + m_lastError);
        return false;
    }
    return true;
}

/* -------------------------- Usuario ------------------------------- */

QVariantMap SystemService::userInfo() const
{
    QVariantMap user;
    const QString name = qEnvironmentVariable("USER").isEmpty()
                             ? QString::fromLocal8Bit(getlogin())
                             : qEnvironmentVariable("USER");
    user.insert(QStringLiteral("name"), name);
    QString fullName;
    QFile passwd(QStringLiteral("/etc/passwd"));
    if (passwd.open(QIODevice::ReadOnly | QIODevice::Text)) {
        while (!passwd.atEnd()) {
            const QString line = QString::fromUtf8(passwd.readLine()).trimmed();
            const QStringList f = line.split(QLatin1Char(':'));
            if (f.value(0) == name) {
                fullName = f.value(4).section(QLatin1Char(','), 0, 0);
                break;
            }
        }
    }
    user.insert(QStringLiteral("fullName"), fullName.isEmpty() ? name : fullName);
    user.insert(QStringLiteral("home"), QDir::homePath());
    return user;
}

/* --------------------- Escritorio (kdeglobals) -------------------- */

bool SystemService::setSingleClick(bool single)
{
    return writeKey(QStringLiteral("kdeglobals"), QStringLiteral("KDE"), QStringLiteral("SingleClick"),
                    single ? QStringLiteral("false") : QStringLiteral("true"));
}

bool SystemService::singleClick() const
{
    // KDE: SingleClick=true significa "un clic abre". En el prototipo el
    // interruptor es "Doble clic para abrir", así que invertimos el valor.
    return readKey(configPath(QStringLiteral("kdeglobals")), QStringLiteral("KDE"),
                   QStringLiteral("SingleClick")) != QLatin1String("true");
}

bool SystemService::setRestoreSession(bool enabled)
{
    return writeKey(QStringLiteral("ksmserverrc"), QStringLiteral("General"),
                    QStringLiteral("loginMode"),
                    enabled ? QStringLiteral("restorePreviousLogout") : QStringLiteral("default"));
}

bool SystemService::restoreSession() const
{
    return readKey(configPath(QStringLiteral("ksmserverrc")), QStringLiteral("General"),
                   QStringLiteral("loginMode")) == QLatin1String("restorePreviousLogout");
}

/* ------------- Actualizaciones automáticas (unattended-upgrades) --- */

QVariantMap SystemService::autoUpdates() const
{
    QVariantMap info;
    info.insert(QStringLiteral("available"), has(QStringLiteral("unattended-upgrade")));
    // 20auto-upgrades usa líneas planas 'APT::Periodic::Clave "valor";'
    // (no grupos INI), así que se lee directamente.
    bool enabled = false;
    QFile conf(QStringLiteral("/etc/apt/apt.conf.d/20auto-upgrades"));
    if (conf.open(QIODevice::ReadOnly | QIODevice::Text)) {
        while (!conf.atEnd()) {
            const QString line = QString::fromUtf8(conf.readLine()).trimmed();
            if (line.startsWith(QStringLiteral("APT::Periodic::Unattended-Upgrade"))) {
                enabled = line.contains(QLatin1String("\"1\""));
                break;
            }
        }
    }
    info.insert(QStringLiteral("enabled"), enabled);
    return info;
}

bool SystemService::setAutoUpdates(bool enabled)
{
    if (!has(QStringLiteral("unattended-upgrade"))) {
        m_lastError = QStringLiteral("unattended-upgrades no está instalado en el sistema");
        emit actionFailed(m_lastError);
        return false;
    }
    // Escritura con mínimo privilegio vía polkit: el contenido es constante
    // (no interpola entrada del usuario), por lo que no hay inyección.
    const QString script = QStringLiteral(
        "printf 'APT::Periodic::Update-Package-Lists \"1\";\\n"
        "APT::Periodic::Unattended-Upgrade \"%1\";\\n' > /etc/apt/apt.conf.d/20auto-upgrades")
        .arg(enabled ? QLatin1String("1") : QLatin1String("0"));
    exec(QStringLiteral("pkexec"), {QStringLiteral("/bin/sh"), QStringLiteral("-c"), script}, 120000);
    if (!m_lastError.isEmpty()) {
        emit actionFailed(m_lastError);
        return false;
    }
    return true;
}







void SystemService::onProcessFinished(const QString &tag, int code, QProcess::ExitStatus status)
{
    Q_UNUSED(status);
    QProcess *process = qobject_cast<QProcess *>(sender());
    if (!process) return;

    const QString out = QString::fromUtf8(process->readAllStandardOutput()).trimmed();
    const QString err = QString::fromUtf8(process->readAllStandardError()).trimmed();
    const bool ok = (code == 0);

    // Actualizar cache según el tag - AUDIO
    if (tag == "audio:pactl:sinks") {
        QVariantList sinks;
        QVariantMap current;
        for (const QString &line : out.split(QLatin1Char('\n'))) {
            if (line.startsWith(QLatin1String("Sink #"))) {
                if (!current.isEmpty()) {
                    if (!current.contains("description"))
                        current.insert("description", current.value("name"));
                    sinks.append(current);
                }
                current = {};
                continue;
            }
            static const QRegularExpression namePattern(QLatin1String("^\\s*Name: (.+)$"));
            static const QRegularExpression descriptionPattern(QLatin1String("^\\s*Description: (.+)$"));
            const auto nameMatch = namePattern.match(line);
            const auto descriptionMatch = descriptionPattern.match(line);
            if (nameMatch.hasMatch())
                current.insert("name", nameMatch.captured(1).trimmed());
            else if (descriptionMatch.hasMatch())
                current.insert("description", descriptionMatch.captured(1).trimmed());
        }
        if (!current.isEmpty()) {
            if (!current.contains("description"))
                current.insert("description", current.value("name"));
            sinks.append(current);
        }
        m_audioCache.insert("sinks", sinks);
    } else if (tag == "audio:pactl:sources") {
        QVariantList sources;
        QVariantMap current;
        for (const QString &line : out.split(QLatin1Char('\n'))) {
            if (line.startsWith(QLatin1String("Source #"))) {
                if (!current.isEmpty()) {
                    if (!current.contains("description"))
                        current.insert("description", current.value("name"));
                    sources.append(current);
                }
                current = {};
                continue;
            }
            static const QRegularExpression namePattern(QLatin1String("^\\s*Name: (.+)$"));
            static const QRegularExpression descriptionPattern(QLatin1String("^\\s*Description: (.+)$"));
            const auto nameMatch = namePattern.match(line);
            const auto descriptionMatch = descriptionPattern.match(line);
            if (nameMatch.hasMatch())
                current.insert("name", nameMatch.captured(1).trimmed());
            else if (descriptionMatch.hasMatch())
                current.insert("description", descriptionMatch.captured(1).trimmed());
        }
        if (!current.isEmpty()) {
            if (!current.contains("description"))
                current.insert("description", current.value("name"));
            sources.append(current);
        }
        m_audioCache.insert("sources", sources);
    } else if (tag == "audio:pactl:defaultSink") {
        m_audioCache.insert("defaultSink", out);
    } else if (tag == "audio:pactl:defaultSource") {
        m_audioCache.insert("defaultSource", out);
    } else if (tag == "audio:pactl:volume") {
        const QRegularExpression re(QLatin1String("(\\d+)%"));
        const auto match = re.match(out);
        m_audioCache.insert("volume", match.hasMatch() ? match.captured(1).toInt() : 0);
    } else if (tag == "audio:pactl:micVolume") {
        const QRegularExpression re(QLatin1String("(\\d+)%"));
        const auto match = re.match(out);
        m_audioCache.insert("micVolume", match.hasMatch() ? match.captured(1).toInt() : 0);
    } else if (tag == "audio:pactl:muted") {
        m_audioCache.insert("muted", out.contains(QLatin1String("yes"), Qt::CaseInsensitive));
    } else if (tag == "audio:pactl:micMuted") {
        m_audioCache.insert("micMuted", out.contains(QLatin1String("yes"), Qt::CaseInsensitive));
    } else if (tag == "network:nmcli:wifi") {
        m_networkCache.insert("wifiEnabled", out.contains(QLatin1String("enabled")));
    } else if (tag == "network:nmcli:list") {
        QVariantList wifiList;
        QString connectedSsid;
        for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            const QStringList f = line.split(QLatin1Char(':'));
            if (f.size() < 4) continue;
            QVariantMap ap;
            ap.insert("active", !f.value(0).isEmpty());
            ap.insert("ssid", f.value(1));
            ap.insert("signal", f.value(2).toInt());
            ap.insert("secure", !f.value(3).isEmpty());
            wifiList.append(ap);
            if (!f.value(0).isEmpty()) connectedSsid = f.value(1);
        }
        m_networkCache.insert("networks", wifiList);
        m_networkCache.insert("connectedSsid", connectedSsid);
    } else if (tag == "network:nmcli:devices") {
        bool ethernetUp = false;
        for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            const QStringList f = line.split(QLatin1Char(':'));
            if (f.value(0) == QLatin1String("ethernet") && f.value(1) == QLatin1String("connected"))
                ethernetUp = true;
        }
        m_networkCache.insert("ethernet", ethernetUp);
    } else if (tag == "bluetooth:show") {
        m_bluetoothCache.insert("powered", out.contains(QLatin1String("Powered: yes")));
        m_bluetoothCache.insert("name", QSysInfo::machineHostName());
    } else if (tag == "bluetooth:devices") {
        QVariantList devices;
        for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            if (!line.startsWith(QLatin1String("Device "))) continue;
            const QStringList f = line.split(QLatin1Char(' '));
            if (f.size() < 3) continue;
            const QString mac = f.value(1);
            const QString name = line.section(QLatin1Char(' '), 2);
            devices.append(QVariantMap{{"mac", mac}, {"name", name}, {"connected", false}});
        }
        m_bluetoothCache.insert("devices", devices);
        for (const QVariant &devVar : devices) {
            const QString mac = devVar.toMap().value("mac").toString();
            runAsync(QStringLiteral("bluetoothctl"), {QStringLiteral("info"), mac}, QStringLiteral("bluetooth:info:%1").arg(mac));
        }
    } else if (tag.startsWith("bluetooth:info:")) {
        const QString mac = tag.mid(13);
        bool connected = out.contains(QLatin1String("Connected: yes"));
        QVariantList devices = m_bluetoothCache.value("devices").toList();
        for (int i = 0; i < devices.size(); ++i) {
            QVariantMap dev = devices[i].toMap();
            if (dev.value("mac").toString() == mac) {
                dev.insert("connected", connected);
                devices[i] = dev;
                break;
            }
        }
        m_bluetoothCache.insert("devices", devices);
    }

    // Emitir señal de cambio correspondiente
    if (tag.startsWith("audio:")) {
        m_audioCache.insert("available", true);
        emit audioChanged();
    } else if (tag.startsWith("network:")) {
        m_networkCache.insert("available", true);
        emit networkChanged();
    } else if (tag.startsWith("bluetooth:")) {
        m_bluetoothCache.insert("available", true);
        emit bluetoothChanged();
    }

    // --- Lazy-loaded handlers ---
    else if (tag == "iconThemes:load") {
        QVariantList list;
        for (const QString &line : out.split(QLatin1Char('\n'))) {
            if (line.isEmpty()) continue;
            const QStringList parts = line.split(QLatin1Char('|'));
            if (parts.size() == 2) {
                QVariantMap m;
                m["display"] = parts[0];
                m["name"] = parts[1];
                m["dylanos"] = parts[1].startsWith(QLatin1String("DylanIcons"));
                list.append(m);
            }
        }
        std::stable_sort(list.begin(), list.end(), [](const QVariant &a, const QVariant &b) {
            return a.toMap().value("dylanos").toBool() && !b.toMap().value("dylanos").toBool();
        });
        m_iconThemesCache = list;
        m_iconThemesLoaded = true;
        emit iconThemesChanged();
    } else if (tag == "installedApps:load") {
        QVariantList list;
        for (const QString &line : out.split(QLatin1Char('\n'))) {
            if (line.isEmpty()) continue;
            const QStringList parts = line.split(QLatin1Char('|'));
            if (parts.size() >= 3) {
                QVariantMap m;
                m["name"] = parts[0];
                m["desktop"] = parts[1];
                m["exec"] = parts[2];
                list.append(m);
            }
        }
        m_installedAppsCache = list;
        m_installedAppsLoaded = true;
        emit installedAppsChanged();
    } else if (tag == "sysInfo:load") {
        QVariantMap info;
        const QStringList parts = out.split(QLatin1Char('|'));
        for (int i = 0; i < parts.size(); i += 2) {
            if (i + 1 < parts.size())
                info[parts[i]] = parts[i + 1];
        }
        m_sysInfoCache = info;
        m_sysInfoLoaded = true;
        emit sysInfoChanged();
    }
}

/* ------------------------ Lazy-loaded: Icon Themes ------------------- */

QVariantList SystemService::iconThemesCached() const
{
    return m_iconThemesCache;
}

void SystemService::refreshIconThemes()
{
    if (m_iconThemesLoaded && !m_iconThemesCache.isEmpty()) {
        emit iconThemesChanged();
        return;
    }
    const QString script = QStringLiteral(
        "bash -c '"
        "dirs=\"$HOME/.icons /usr/share/icons /usr/local/share/icons\"; "
        "for d in $(echo $XDG_DATA_DIRS | tr ':' ' '); do dirs=\"$dirs $d/icons\"; done; "
        "for dir in $dirs; do "
        "  [ -d \"$dir\" ] || continue; "
        "  for entry in \"$dir\"/*/; do "
        "    [ -e \"$entry/index.theme\" ] || continue; "
        "    name=$(grep -m1 '^Name=' \"$entry/index.theme\" | cut -d= -f2); "
        "    hidden=$(grep -m1 '^Hidden=' \"$entry/index.theme\" | cut -d= -f2); "
        "    [ \"$hidden\" = \"true\" ] && continue; "
        "    [ -n \"$name\" ] && echo \"$name|$(basename \"$entry\")\"; "
        "  done; "
        "done | sort -u'"
    );
    runAsync(QStringLiteral("bash"), {QStringLiteral("-c"), script}, QStringLiteral("iconThemes:load"));
}

void SystemService::onIconThemesLoaded(const QString &tag, const QVariantList &data)
{
    Q_UNUSED(tag);
    m_iconThemesCache = data;
    m_iconThemesLoaded = true;
    emit iconThemesChanged();
}

/* ------------------------ Lazy-loaded: Installed Apps ---------------- */

QVariantList SystemService::installedAppsCached() const
{
    return m_installedAppsCache;
}

void SystemService::refreshInstalledApps()
{
    if (m_installedAppsLoaded && !m_installedAppsCache.isEmpty()) {
        emit installedAppsChanged();
        return;
    }
    const QString script = QStringLiteral(
        "bash -c '"
        "dirs=\"$HOME/.local/share/applications /usr/share/applications\"; "
        "for d in $(echo $XDG_DATA_DIRS | tr ':' ' '); do dirs=\"$dirs $d/applications\"; done; "
        "for dir in $dirs; do "
        "  [ -d \"$dir\" ] || continue; "
        "  for f in \"$dir\"/*.desktop; do "
        "    [ -f \"$f\" ] || continue; "
        "    name=$(grep -m1 '^Name=' \"$f\" | cut -d= -f2); "
        "    exec=$(grep -m1 '^Exec=' \"$f\" | cut -d= -f2); "
        "    noDisplay=$(grep -m1 '^NoDisplay=' \"$f\" | cut -d= -f2); "
        "    terminal=$(grep -m1 '^Terminal=' \"$f\" | cut -d= -f2); "
        "    [ \"$noDisplay\" = \"true\" ] && continue; "
        "    [ \"$terminal\" = \"true\" ] && continue; "
        "    [ -n \"$name\" ] && echo \"$name|$(basename \"$f\" .desktop)|$exec\"; "
        "  done; "
        "done | sort -u'"
    );
    runAsync(QStringLiteral("bash"), {QStringLiteral("-c"), script}, QStringLiteral("installedApps:load"));
}

void SystemService::onInstalledAppsLoaded(const QString &tag, const QVariantList &data)
{
    Q_UNUSED(tag);
    m_installedAppsCache = data;
    m_installedAppsLoaded = true;
    emit installedAppsChanged();
}

/* ------------------------ Lazy-loaded: SysInfo ----------------------- */

QVariantMap SystemService::sysInfoCached() const
{
    return m_sysInfoCache;
}

void SystemService::refreshSysInfo()
{
    if (m_sysInfoLoaded && !m_sysInfoCache.isEmpty()) {
        emit sysInfoChanged();
        return;
    }
    const QString script = QStringLiteral(
        "bash -c '"
        "cpu=$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2- | xargs); "
        "[ -z \"$cpu\" ] && cpu=$(lscpu | grep 'Model name:' | cut -d: -f2- | xargs); "
        "[ -z \"$cpu\" ] && cpu=\"Procesador de $(nproc) núcleos\"; "
        "mem_kb=$(awk '/MemTotal/ {print $2}' /proc/meminfo); "
        "gib=$(echo \"scale=2; $mem_kb/1024/1024\" | bc); "
        "shown=$(printf '%.0f' \"$gib\"); "
        "for size in 2 4 8 16 32 64 128; do "
        "  diff=$(echo \"$gib - $size\" | bc | sed 's/-//'); "
        "  threshold=$(echo \"scale=2; $size * 0.1\" | bc); "
        "  [ $(echo \"$diff <= $threshold\" | bc) -eq 1 ] && shown=$size && break; "
        "done; "
        "product=$(cat /sys/devices/virtual/dmi/id/product_name 2>/dev/null || echo ''); "
        "uptime_h=$(awk '{print $1/3600}' /proc/uptime); "
        "distro=$(grep PRETTY_NAME /usr/lib/os-release | cut -d= -f2 | tr -d '\"'); "
        "version=$(grep VERSION= /usr/lib/os-release | cut -d= -f2 | tr -d '\"'); "
        "base=$(grep ID_LIKE /usr/lib/os-release | cut -d= -f2 | tr -d '\"'); "
        "kernel=$(uname -r); arch=$(uname -m); "
        "echo \"cpu|$cpu|memoryGb|${shown} GB|device|$product|uptimeHours|$uptime_h|distro|$distro|version|$version|base|$base|kernel|$kernel|arch|$arch|hostname|$(hostname)\""
    );
    runAsync(QStringLiteral("bash"), {QStringLiteral("-c"), script}, QStringLiteral("sysInfo:load"));
}

void SystemService::onSysInfoLoaded(const QString &tag, const QVariantMap &data)
{
    Q_UNUSED(tag);
    m_sysInfoCache = data;
    m_sysInfoLoaded = true;
    emit sysInfoChanged();
}
