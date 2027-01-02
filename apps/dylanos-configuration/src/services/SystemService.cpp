#include "SystemService.h"

#include <QDateTime>
#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusReply>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFileSystemWatcher>
#include <QImageReader>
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

bool SystemService::fileExists(const QString &path) const
{
    return QFileInfo::exists(expandPath(path));
}

double SystemService::fileModified(const QString &path) const
{
    const QFileInfo info(expandPath(path));
    return info.exists() ? static_cast<double>(info.lastModified().toMSecsSinceEpoch()) : 0.0;
}

QString SystemService::homePath() const
{
    return QDir::homePath();
}

QString SystemService::env(const QString &name) const
{
    return qEnvironmentVariable(name.toUtf8().constData());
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
        onProcessFinished(process, tag, code, status);
        process->deleteLater();
    });
    connect(process, &QProcess::errorOccurred, this, [this, process, tag](QProcess::ProcessError error) {
        if (error != QProcess::FailedToStart)
            return;
        emit taskDone(tag, false, QStringLiteral("No se pudo ejecutar el proceso"));
        process->deleteLater();
    });
    process->start(program, args);
}

void SystemService::execAsync(const QString &tag, const QString &program, const QStringList &args)
{
    if (!has(program)) {
        emit taskDone(tag, false, QStringLiteral("%1 no está instalado").arg(program));
        return;
    }
    runAsync(program, args, tag);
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

bool SystemService::writeKey(const QString &file, const QString &group, const QString &key, const QString &value,
                             bool remove)
{
    const QString tool = has(QStringLiteral("kwriteconfig6")) ? QStringLiteral("kwriteconfig6")
                                                              : QStringLiteral("kwriteconfig5");
    if (!has(tool)) {
        m_lastError = QStringLiteral("kwriteconfig no está disponible");
        return false;
    }
    // Grupos anidados ("AC][Display") van como --group repetido; --notify avisa
    // por DBus a los KConfigWatcher (plasmashell, KWin, powerdevil) para que
    // apliquen el cambio al momento, sin reiniciar la sesión.
    QStringList args{QStringLiteral("--file"), file};
    for (const QString &part : group.split(QStringLiteral("][")))
        args << QStringLiteral("--group") << part;
    args << QStringLiteral("--key") << key << QStringLiteral("--notify");
    if (remove)
        args << QStringLiteral("--delete");
    else
        args << value;
    exec(tool, args);
    return m_lastError.isEmpty();
}

bool SystemService::deleteConfig(const QString &file, const QString &group, const QString &key)
{
    return writeKey(configPath(file), group, key, QString(), true);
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

// Imagen representativa de un paquete de fondos de KDE (contents/images/):
// la de 1920x1080 si existe; si no, la más grande.
QString SystemService::resolveWallpaperImage(const QString &dir) const
{
    const QDir images(dir + QStringLiteral("/contents/images"));
    const QStringList files = images.entryList({QStringLiteral("*.png"), QStringLiteral("*.jpg"),
                                                QStringLiteral("*.jpeg"), QStringLiteral("*.webp")},
                                               QDir::Files, QDir::Name);
    QString best;
    qint64 bestArea = -1;
    for (const QString &f : files) {
        const QString path = images.filePath(f);
        if (QFileInfo(f).completeBaseName() == QStringLiteral("1920x1080"))
            return path;
        const QSize size = QImageReader(path).size();
        const qint64 area = qint64(size.width()) * size.height();
        if (area > bestArea) {
            bestArea = area;
            best = path;
        }
    }
    return best;
}

// Los fondos pueden venir como paquete de KDE (carpeta con contents/images)
// o como imágenes sueltas dentro de una carpeta (así instala DylanOS los
// suyos en /usr/share/wallpapers/DylanOS). Se descartan las imágenes pequeñas:
// son fondos de la pantalla de bloqueo o de acceso, no de escritorio.
static bool isWallpaperImage(const QFileInfo &info)
{
    static const QStringList exts{QStringLiteral("png"), QStringLiteral("jpg"), QStringLiteral("jpeg"),
                                  QStringLiteral("webp")};
    if (!info.isFile() || !exts.contains(info.suffix().toLower()))
        return false;
    const QSize size = QImageReader(info.filePath()).size();
    return size.isValid() && size.width() >= 1024 && size.height() >= 576;
}

static QString wallpaperDisplayName(QString name)
{
    name.replace(QLatin1Char('-'), QLatin1Char(' '));
    name.replace(QLatin1Char('_'), QLatin1Char(' '));
    return name;
}

QString SystemService::currentWallpaper() const
{
    QFile file(configPath(QStringLiteral("plasma-org.kde.plasma.desktop-appletsrc")));
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
        return QString();
    bool inWallpaper = false;
    while (!file.atEnd()) {
        const QString line = QString::fromUtf8(file.readLine()).trimmed();
        if (line.startsWith(QLatin1Char('['))) {
            inWallpaper = line.contains(QStringLiteral("[Wallpaper][org.kde.image][General]"));
            continue;
        }
        if (!inWallpaper || !line.startsWith(QStringLiteral("Image=")))
            continue;
        QString value = line.mid(6).trimmed();
        if (value.startsWith(QStringLiteral("file://")))
            value = QUrl(value).toLocalFile();
        if (QFileInfo(value).isDir())
            value = resolveWallpaperImage(value);
        if (!value.isEmpty())
            return value;
    }
    return QString();
}

QVariantList SystemService::wallpapers()
{
    QVariantList result;
    const QString current = currentWallpaper();
    QSet<QString> seen;
    // path = imagen de la vista previa; target = lo que recibe Plasma (la
    // carpeta en los paquetes, para que elija resolución y variante oscura).
    auto add = [&](const QString &name, const QString &path, const QString &target) {
        const QString canonical = QFileInfo(path).canonicalFilePath();
        if (canonical.isEmpty() || seen.contains(canonical))
            return;
        seen.insert(canonical);
        QVariantMap wp;
        wp.insert(QStringLiteral("name"), wallpaperDisplayName(name));
        wp.insert(QStringLiteral("path"), target);
        // Las vistas previas necesitan una URL file://: una ruta sin esquema
        // se resolvería contra qrc:/ (donde vive la interfaz) y no cargaría.
        wp.insert(QStringLiteral("url"), QUrl::fromLocalFile(path).toString());
        wp.insert(QStringLiteral("current"),
                  !current.isEmpty() && QFileInfo(current).canonicalFilePath() == canonical);
        // Los fondos de DylanOS aparecen primero en la galería.
        wp.insert(QStringLiteral("dylanos"), path.contains(QStringLiteral("/DylanOS")));
        result.append(wp);
    };

    const QStringList dirs{QStringLiteral("/usr/share/wallpapers"),
                           QDir::homePath() + QStringLiteral("/.local/share/wallpapers")};
    for (const QString &dir : dirs) {
        const QDir d(dir);
        if (!d.exists())
            continue;
        for (const QFileInfo &entry : d.entryInfoList(QDir::Dirs | QDir::Files | QDir::NoDotAndDotDot, QDir::Name)) {
            if (entry.isFile()) {
                if (isWallpaperImage(entry))
                    add(entry.completeBaseName(), entry.filePath(), entry.filePath());
                continue;
            }
            if (QFileInfo::exists(entry.filePath() + QStringLiteral("/contents/images"))) {
                const QString path = resolveWallpaperImage(entry.filePath());
                if (!path.isEmpty())
                    add(entry.fileName(), path, entry.filePath());
                continue;
            }
            const QDir folder(entry.filePath());
            for (const QFileInfo &image : folder.entryInfoList(QDir::Files, QDir::Name)) {
                if (isWallpaperImage(image))
                    add(image.completeBaseName(), image.filePath(), image.filePath());
            }
        }
    }
    // Un fondo propio elegido desde el selector también se muestra.
    if (!current.isEmpty() && QFileInfo(current).isFile())
        add(QFileInfo(current).completeBaseName(), current, current);

    std::stable_sort(result.begin(), result.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value("dylanos").toBool() && !b.toMap().value("dylanos").toBool();
    });
    return result;
}

bool SystemService::applyWallpaper(const QString &pathOrUrl)
{
    const QString path = pathOrUrl.startsWith(QStringLiteral("file:")) ? QUrl(pathOrUrl).toLocalFile() : pathOrUrl;
    const QFileInfo info(path);
    if (path.isEmpty() || !info.exists() || !info.isReadable()) {
        m_lastError = QStringLiteral("No se puede leer la imagen %1").arg(path);
        emit actionFailed(m_lastError);
        return false;
    }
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

void SystemService::playTestSound()
{
    const QStringList candidates{
        QStringLiteral("/usr/share/sounds/freedesktop/stereo/audio-test-signal.oga"),
        QStringLiteral("/usr/share/sounds/freedesktop/stereo/bell.oga"),
        QStringLiteral("/usr/share/sounds/ocean/stereo/desktop-login.oga")};
    QString file;
    for (const QString &c : candidates) {
        if (QFile::exists(c)) {
            file = c;
            break;
        }
    }
    if (file.isEmpty()) {
        emit actionFailed(QStringLiteral("No hay sonidos de prueba instalados"));
        return;
    }
    const QString player = has(QStringLiteral("pw-play")) ? QStringLiteral("pw-play") : QStringLiteral("paplay");
    runAsync(player, {file}, QStringLiteral("audio-test"));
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
    runAsync(QStringLiteral("nmcli"), {QStringLiteral("-g"), QStringLiteral("DEVICE,TYPE,STATE,CONNECTION"), QStringLiteral("device"), QStringLiteral("status")}, QStringLiteral("network:nmcli:devices"));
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

void SystemService::wifiRescan()
{
    runAsync(QStringLiteral("nmcli"), {QStringLiteral("device"), QStringLiteral("wifi"), QStringLiteral("rescan")},
             QStringLiteral("net:rescan"));
}

void SystemService::forgetWifi(const QString &ssid)
{
    // Solo se borra el perfil guardado de esa red (nombre exacto, sin shell).
    runAsync(QStringLiteral("nmcli"), {QStringLiteral("connection"), QStringLiteral("delete"),
                                       QStringLiteral("id"), ssid},
             QStringLiteral("net:forget:%1").arg(ssid));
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

void SystemService::btScan()
{
    runAsync(QStringLiteral("bluetoothctl"), {QStringLiteral("--timeout"), QStringLiteral("8"),
                                              QStringLiteral("scan"), QStringLiteral("on")},
             QStringLiteral("bt:scan"));
}

void SystemService::btPair(const QString &mac)
{
    static const QRegularExpression macPattern(QStringLiteral("^[0-9A-Fa-f]{2}(:[0-9A-Fa-f]{2}){5}$"));
    if (!macPattern.match(mac).hasMatch()) {
        emit taskDone(QStringLiteral("bt:pair:%1").arg(mac), false, QStringLiteral("Dirección no válida"));
        return;
    }
    // Emparejar, confiar y conectar en una sola tarea; el agente de Plasma
    // (bluedevil) atiende los PIN si el dispositivo los pide.
    const QString script = QStringLiteral("bluetoothctl --timeout 20 pair %1 && bluetoothctl trust %1 "
                                          "&& bluetoothctl --timeout 10 connect %1").arg(mac);
    runAsync(QStringLiteral("sh"), {QStringLiteral("-c"), script}, QStringLiteral("bt:pair:%1").arg(mac));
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
        const QString statusText = status.open(QIODevice::ReadOnly) ? QString::fromUtf8(status.readAll()).trimmed()
                                                                     : QString();
        battery.insert(QStringLiteral("charging"), statusText == QLatin1String("Charging"));
        battery.insert(QStringLiteral("full"), statusText == QLatin1String("Full"));
        battery.insert(QStringLiteral("status"), statusText);
        // Salud: capacidad actual frente a la de diseño (energy_* o charge_*).
        const auto readNumber = [&](const QString &name) -> double {
            QFile f(batteryDir.filePath(entry + QLatin1Char('/') + name));
            return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()).trimmed().toDouble() : 0.0;
        };
        double full = readNumber(QStringLiteral("energy_full"));
        double design = readNumber(QStringLiteral("energy_full_design"));
        if (full <= 0 || design <= 0) {
            full = readNumber(QStringLiteral("charge_full"));
            design = readNumber(QStringLiteral("charge_full_design"));
        }
        if (full > 0 && design > 0)
            battery.insert(QStringLiteral("health"), std::min(100, static_cast<int>(std::round(full / design * 100.0))));
        const int cycles = static_cast<int>(readNumber(QStringLiteral("cycle_count")));
        if (cycles > 0)
            battery.insert(QStringLiteral("cycles"), cycles);
        break;
    }
    power.insert(QStringLiteral("battery"), battery);
    // Tapa: solo los portátiles exponen el botón ACPI de la tapa.
    power.insert(QStringLiteral("lid"), !QDir(QStringLiteral("/proc/acpi/button/lid")).entryList(QDir::Dirs | QDir::NoDotAndDotDot).isEmpty()
                                        || QFile::exists(QStringLiteral("/sys/class/input/lid")));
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

void SystemService::reloadPowerManagement()
{
    QDBusInterface powerdevil(QStringLiteral("org.kde.Solid.PowerManagement"),
                              QStringLiteral("/org/kde/Solid/PowerManagement"),
                              QStringLiteral("org.kde.Solid.PowerManagement"),
                              QDBusConnection::sessionBus());
    if (powerdevil.isValid())
        powerdevil.asyncCall(QStringLiteral("refreshStatus"));
}

/* ----------------------------- KWin ------------------------------- */

void SystemService::reconfigureKWin()
{
    QDBusInterface kwin(QStringLiteral("org.kde.KWin"), QStringLiteral("/KWin"),
                        QStringLiteral("org.kde.KWin"), QDBusConnection::sessionBus());
    if (kwin.isValid())
        kwin.asyncCall(QStringLiteral("reconfigure"));
}

bool SystemService::setKWinEffect(const QString &effect, bool enabled)
{
    if (!writeKey(QStringLiteral("kwinrc"), QStringLiteral("Plugins"), effect + QStringLiteral("Enabled"),
                  enabled ? QStringLiteral("true") : QStringLiteral("false"))) {
        emit actionFailed(m_lastError);
        return false;
    }
    // reconfigure solo carga efectos: para apagar hay que descargarlo explícitamente.
    QDBusInterface effects(QStringLiteral("org.kde.KWin"), QStringLiteral("/Effects"),
                           QStringLiteral("org.kde.kwin.Effects"), QDBusConnection::sessionBus());
    if (effects.isValid())
        effects.asyncCall(enabled ? QStringLiteral("loadEffect") : QStringLiteral("unloadEffect"), effect);
    reconfigureKWin();
    return true;
}

void SystemService::reloadAccessibility()
{
    // kaccess es de instancia única: relanzarlo hace que la instancia viva
    // relea kaccessrc (es lo mismo que hace el módulo de accesibilidad de KDE).
    for (const QString &path : {QStringLiteral("/usr/bin/kaccess"), QStringLiteral("/usr/libexec/kaccess"),
                                QStringLiteral("/usr/lib/x86_64-linux-gnu/libexec/kaccess")}) {
        if (QFile::exists(path)) {
            QProcess::startDetached(path, {});
            return;
        }
    }
}

/* ----------------------- Almacenamiento --------------------------- */

QVariantMap SystemService::storage() const
{
    QStorageInfo root(QStringLiteral("/"));
    QVariantMap storage;
    storage.insert(QStringLiteral("totalGb"), static_cast<int>(root.bytesTotal() / (1024 * 1024 * 1024)));
    // bytesAvailable: lo que el usuario puede usar de verdad (sin el 5 % que
    // ext4 reserva a root); es el mismo dato que muestra la lista de discos.
    storage.insert(QStringLiteral("freeGb"), static_cast<int>(root.bytesAvailable() / (1024 * 1024 * 1024)));
    storage.insert(QStringLiteral("usedGb"), static_cast<int>((root.bytesTotal() - root.bytesAvailable()) / (1024 * 1024 * 1024)));
    storage.insert(QStringLiteral("device"), root.device());
    storage.insert(QStringLiteral("filesystem"), root.fileSystemType());
    return storage;
}

QVariantList SystemService::volumes() const
{
    static const QSet<QString> virtualFs{
        QStringLiteral("tmpfs"), QStringLiteral("devtmpfs"), QStringLiteral("squashfs"),
        QStringLiteral("overlay"), QStringLiteral("efivarfs"), QStringLiteral("ramfs"),
        QStringLiteral("fuse.portal"), QStringLiteral("fuse.gvfsd-fuse")};
    QVariantList result;
    QSet<QString> devices;
    const auto mounted = QStorageInfo::mountedVolumes();
    for (const QStorageInfo &v : mounted) {
        const QString fs = QString::fromUtf8(v.fileSystemType());
        const QString device = QString::fromUtf8(v.device());
        if (!v.isValid() || !v.isReady() || virtualFs.contains(fs) || v.bytesTotal() < 512LL * 1024 * 1024)
            continue;
        // Un mismo dispositivo montado varias veces (subvolúmenes, bind) se cuenta una vez.
        if (devices.contains(device))
            continue;
        devices.insert(device);
        const double gib = 1024.0 * 1024.0 * 1024.0;
        result.append(QVariantMap{
            {QStringLiteral("name"), v.isRoot() ? QStringLiteral("Disco del sistema")
                                                : (v.displayName().isEmpty() ? v.rootPath() : v.displayName())},
            {QStringLiteral("path"), v.rootPath()},
            {QStringLiteral("device"), device},
            {QStringLiteral("filesystem"), fs},
            {QStringLiteral("totalGb"), std::round(v.bytesTotal() / gib * 10.0) / 10.0},
            {QStringLiteral("freeGb"), std::round(v.bytesAvailable() / gib * 10.0) / 10.0},
            {QStringLiteral("readOnly"), v.isReadOnly()},
            {QStringLiteral("root"), v.isRoot()}});
    }
    return result;
}

QVariantMap SystemService::cameraInfo() const
{
    QStringList devices;
    QDir dev(QStringLiteral("/dev"));
    for (const QString &entry : dev.entryList({QStringLiteral("video*")}, QDir::System | QDir::Files))
        devices << dev.filePath(entry);

    // Procesos del usuario con un /dev/video* abierto (solo se leen los
    // descriptores propios: no hace falta ningún privilegio).
    QStringList users;
    if (!devices.isEmpty()) {
        QDir proc(QStringLiteral("/proc"));
        for (const QString &pid : proc.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
            bool numeric = false;
            pid.toInt(&numeric);
            if (!numeric)
                continue;
            QDir fds(QStringLiteral("/proc/%1/fd").arg(pid));
            const QStringList entries = fds.entryList(QDir::System | QDir::Files | QDir::NoDotAndDotDot);
            for (const QString &fd : entries) {
                if (!QFileInfo(fds.filePath(fd)).symLinkTarget().startsWith(QLatin1String("/dev/video")))
                    continue;
                QFile comm(QStringLiteral("/proc/%1/comm").arg(pid));
                if (comm.open(QIODevice::ReadOnly)) {
                    const QString name = QString::fromUtf8(comm.readAll()).trimmed();
                    if (!users.contains(name))
                        users << name;
                }
                break;
            }
        }
    }
    return {{QStringLiteral("devices"), devices}, {QStringLiteral("users"), users}};
}

bool SystemService::clearRecentHistory()
{
    // Documentos recientes de KDE, de GTK y estadísticas de uso de kactivitymanagerd.
    QDir recent(QDir::homePath() + QStringLiteral("/.local/share/RecentDocuments"));
    for (const QString &f : recent.entryList(QDir::Files | QDir::Hidden))
        recent.remove(f);
    QFile::remove(QDir::homePath() + QStringLiteral("/.local/share/recently-used.xbel"));
    QDBusInterface scoring(QStringLiteral("org.kde.ActivityManager"),
                           QStringLiteral("/ActivityManager/Resources/Scoring"),
                           QStringLiteral("org.kde.ActivityManager.ResourcesScoring"),
                           QDBusConnection::sessionBus());
    if (scoring.isValid())
        scoring.asyncCall(QStringLiteral("DeleteRecentStats"), QString(), 0, QStringLiteral("everything"));
    return true;
}

void SystemService::reloadScreenLocker()
{
    QDBusInterface locker(QStringLiteral("org.freedesktop.ScreenSaver"), QStringLiteral("/ScreenSaver"),
                          QStringLiteral("org.kde.screensaver"), QDBusConnection::sessionBus());
    if (locker.isValid())
        locker.asyncCall(QStringLiteral("configure"));
}

void SystemService::lockScreen()
{
    QDBusInterface locker(QStringLiteral("org.freedesktop.ScreenSaver"), QStringLiteral("/ScreenSaver"),
                          QStringLiteral("org.freedesktop.ScreenSaver"), QDBusConnection::sessionBus());
    if (locker.isValid()) {
        locker.asyncCall(QStringLiteral("Lock"));
        return;
    }
    if (has(QStringLiteral("loginctl"))) {
        QProcess::startDetached(QStringLiteral("loginctl"), {QStringLiteral("lock-session")});
        return;
    }
    emit actionFailed(QStringLiteral("No hay un servicio de bloqueo de pantalla activo"));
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

// timedatectl habla con systemd-timedated, que pide autorización a polkit
// por sí mismo: sin pkexec y sin bloquear la ventana mientras se autoriza.
void SystemService::setNtp(bool enabled)
{
    runAsync(QStringLiteral("timedatectl"), {QStringLiteral("set-ntp"),
                                             enabled ? QStringLiteral("true") : QStringLiteral("false")},
             QStringLiteral("datetime:ntp"));
}

void SystemService::setTimezone(const QString &tz)
{
    if (!m_timezones.isEmpty() && !m_timezones.contains(tz)) {
        emit taskDone(QStringLiteral("datetime:tz"), false, QStringLiteral("Zona horaria desconocida"));
        return;
    }
    runAsync(QStringLiteral("timedatectl"), {QStringLiteral("set-timezone"), tz}, QStringLiteral("datetime:tz"));
}

QStringList SystemService::timezones()
{
    if (m_timezones.isEmpty() && has(QStringLiteral("timedatectl")))
        m_timezones = exec(QStringLiteral("timedatectl"), {QStringLiteral("list-timezones")})
                          .split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    return m_timezones;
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

    // Foto real: ~/.face(.icon) o la de AccountsService (la que usa el login).
    const QStringList faces{QDir::homePath() + QStringLiteral("/.face.icon"),
                            QDir::homePath() + QStringLiteral("/.face"),
                            QStringLiteral("/var/lib/AccountsService/icons/") + name};
    for (const QString &face : faces) {
        if (QFileInfo(face).isReadable() && QFileInfo(face).size() > 0) {
            user.insert(QStringLiteral("avatar"), QStringLiteral("image://avatar/")
                                                  + QString::fromUtf8(QUrl::toPercentEncoding(face)));
            break;
        }
    }

    // Administrador = miembro de sudo/wheel (los grupos que autoriza polkit).
    bool admin = false;
    QFile groups(QStringLiteral("/etc/group"));
    if (groups.open(QIODevice::ReadOnly | QIODevice::Text)) {
        while (!groups.atEnd()) {
            const QStringList f = QString::fromUtf8(groups.readLine()).trimmed().split(QLatin1Char(':'));
            if ((f.value(0) == QLatin1String("sudo") || f.value(0) == QLatin1String("wheel"))
                && f.value(3).split(QLatin1Char(',')).contains(name)) {
                admin = true;
                break;
            }
        }
    }
    user.insert(QStringLiteral("admin"), admin);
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
    // Asíncrono: el diálogo de polkit no congela la ventana; el resultado
    // llega por taskDone("updates:auto", …).
    runAsync(QStringLiteral("pkexec"), {QStringLiteral("/bin/sh"), QStringLiteral("-c"), script},
             QStringLiteral("updates:auto"));
    return true;
}







void SystemService::onProcessFinished(QProcess *process, const QString &tag, int code, QProcess::ExitStatus status)
{
    const QString out = QString::fromUtf8(process->readAllStandardOutput()).trimmed();
    const QString err = QString::fromUtf8(process->readAllStandardError()).trimmed();
    const bool ok = status == QProcess::NormalExit && code == 0;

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
        QSet<QString> seen;
        for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            const QStringList f = splitNmcliFields(line);
            if (f.size() < 4) continue;
            const bool active = f.value(0).trimmed() == QLatin1String("*");
            const QString ssid = f.value(1);
            // nmcli lista una fila por punto de acceso: se muestra una por red.
            if (!ssid.isEmpty() && seen.contains(ssid) && !active) continue;
            seen.insert(ssid);
            QVariantMap ap;
            ap.insert("active", active);
            ap.insert("ssid", ssid);
            ap.insert("signal", f.value(2).toInt());
            ap.insert("secure", !f.value(3).isEmpty() && f.value(3) != QLatin1String("--"));
            wifiList.append(ap);
            if (active) connectedSsid = ssid;
        }
        m_networkCache.insert("networks", wifiList);
        m_networkCache.insert("connectedSsid", connectedSsid);
    } else if (tag == "network:nmcli:devices") {
        bool ethernetUp = false;
        QString activeDevice;
        QString activeType;
        QString activeConnection;
        for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            const QStringList f = splitNmcliFields(line);
            const QString type = f.value(1);
            const bool connected = f.value(2) == QLatin1String("connected");
            if (type == QLatin1String("ethernet") && connected)
                ethernetUp = true;
            // Prioridad: cable sobre Wi-Fi, que es la ruta que usa NetworkManager.
            if (connected && (type == QLatin1String("ethernet") || type == QLatin1String("wifi"))
                && (activeDevice.isEmpty() || type == QLatin1String("ethernet"))) {
                activeDevice = f.value(0);
                activeType = type;
                activeConnection = f.value(3);
            }
        }
        m_networkCache.insert("ethernet", ethernetUp);
        // La lista de redes (escaneo) tarda más: mientras, el nombre de la
        // conexión Wi-Fi activa basta para mostrar a qué red se está conectado.
        if (activeType == QLatin1String("wifi") && m_networkCache.value("connectedSsid").toString().isEmpty())
            m_networkCache.insert("connectedSsid", activeConnection);
        if (activeDevice.isEmpty()) {
            m_networkCache.remove("details");
        } else {
            m_networkCache.insert("details", QVariantMap{{"device", activeDevice},
                                                         {"type", activeType},
                                                         {"connection", activeConnection}});
            runAsync(QStringLiteral("nmcli"),
                     {QStringLiteral("-t"), QStringLiteral("-f"),
                      QStringLiteral("GENERAL.HWADDR,IP4.ADDRESS,IP4.GATEWAY,IP4.DNS,IP6.ADDRESS"),
                      QStringLiteral("device"), QStringLiteral("show"), activeDevice},
                     QStringLiteral("network:nmcli:details"));
        }
    } else if (tag == "network:nmcli:details") {
        QVariantMap details = m_networkCache.value("details").toMap();
        QStringList dns;
        for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            const QString key = line.section(QLatin1Char(':'), 0, 0);
            const QString value = line.section(QLatin1Char(':'), 1).replace(QStringLiteral("\\:"), QStringLiteral(":"));
            if (key == QLatin1String("GENERAL.HWADDR"))
                details.insert("mac", value);
            else if (key.startsWith(QLatin1String("IP4.ADDRESS")) && !details.contains("ip"))
                details.insert("ip", value);
            else if (key == QLatin1String("IP4.GATEWAY"))
                details.insert("gateway", value);
            else if (key.startsWith(QLatin1String("IP4.DNS")))
                dns << value;
            else if (key.startsWith(QLatin1String("IP6.ADDRESS")) && !details.contains("ip6"))
                details.insert("ip6", value);
        }
        details.insert("dns", dns.join(QStringLiteral(", ")));
        if (!details.value("device").toString().isEmpty())
            m_networkCache.insert("details", details);
    } else if (tag == "bluetooth:show") {
        m_bluetoothCache.insert("powered", out.contains(QLatin1String("Powered: yes")));
        static const QRegularExpression aliasPattern(QLatin1String("^\\s*Alias: (.+)$"),
                                                     QRegularExpression::MultilineOption);
        const auto alias = aliasPattern.match(out);
        m_bluetoothCache.insert("name", alias.hasMatch() ? alias.captured(1).trimmed()
                                                         : QSysInfo::machineHostName());
        m_bluetoothCache.insert("adapter", ok && !out.isEmpty());
    } else if (tag == "bluetooth:devices" || tag == "bluetooth:all") {
        const bool pairedList = tag == "bluetooth:devices";
        QVariantList devices;
        QSet<QString> paired;
        for (const QVariant &d : m_bluetoothCache.value("devices").toList())
            paired.insert(d.toMap().value("mac").toString());
        for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            if (!line.startsWith(QLatin1String("Device "))) continue;
            const QString mac = line.section(QLatin1Char(' '), 1, 1);
            const QString name = line.section(QLatin1Char(' '), 2);
            if (mac.isEmpty()) continue;
            if (!pairedList && paired.contains(mac)) continue;
            // Los dispositivos sin nombre anuncian su MAC con guiones: no aportan.
            if (!pairedList && QString(name).replace(QLatin1Char('-'), QLatin1Char(':')) == mac) continue;
            QVariantMap dev{{"mac", mac}, {"name", name}, {"connected", false}};
            if (pairedList) {
                for (const QVariant &old : m_bluetoothCache.value("devices").toList()) {
                    if (old.toMap().value("mac") == mac)
                        dev.insert("connected", old.toMap().value("connected"));
                }
            }
            devices.append(dev);
        }
        if (pairedList) {
            m_bluetoothCache.insert("devices", devices);
            QSet<QString> nowPaired;
            for (const QVariant &d : devices)
                nowPaired.insert(d.toMap().value("mac").toString());
            QVariantList stillNew;
            for (const QVariant &d : m_bluetoothCache.value("discovered").toList())
                if (!nowPaired.contains(d.toMap().value("mac").toString()))
                    stillNew.append(d);
            m_bluetoothCache.insert("discovered", stillNew);
            for (const QVariant &devVar : devices) {
                const QString mac = devVar.toMap().value("mac").toString();
                runAsync(QStringLiteral("bluetoothctl"), {QStringLiteral("info"), mac},
                         QStringLiteral("bluetooth:info:%1").arg(mac));
            }
        } else {
            m_bluetoothCache.insert("discovered", devices);
        }
    } else if (tag.startsWith("bluetooth:info:")) {
        const QString mac = tag.mid(QStringLiteral("bluetooth:info:").size());
        const bool connected = out.contains(QLatin1String("Connected: yes"));
        static const QRegularExpression iconPattern(QLatin1String("^\\s*Icon: (.+)$"),
                                                    QRegularExpression::MultilineOption);
        static const QRegularExpression batteryPattern(QLatin1String("Battery Percentage: 0x[0-9a-fA-F]+ \\((\\d+)\\)"));
        const auto icon = iconPattern.match(out);
        const auto battery = batteryPattern.match(out);
        QVariantList devices = m_bluetoothCache.value("devices").toList();
        for (int i = 0; i < devices.size(); ++i) {
            QVariantMap dev = devices[i].toMap();
            if (dev.value("mac").toString() == mac) {
                dev.insert("connected", connected);
                if (icon.hasMatch())
                    dev.insert("kind", icon.captured(1).trimmed());
                if (battery.hasMatch())
                    dev.insert("battery", battery.captured(1).toInt());
                devices[i] = dev;
                break;
            }
        }
        m_bluetoothCache.insert("devices", devices);
    } else if (tag == "bt:scan") {
        // Tras el escaneo, bluetoothctl conoce los dispositivos visibles cercanos.
        runAsync(QStringLiteral("bluetoothctl"), {QStringLiteral("devices")}, QStringLiteral("bluetooth:all"));
    }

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

    // Cada operación asíncrona informa de su resultado: las páginas muestran
    // el error real (stderr) o confirman el cambio y recargan su estado.
    emit taskDone(tag, ok, ok ? out : (err.isEmpty() ? out : err));
}

// nmcli -t/-g separa con ':' y escapa ':' y '\' dentro de los valores (SSID, MAC).
QStringList SystemService::splitNmcliFields(const QString &line)
{
    QStringList fields;
    QString current;
    for (int i = 0; i < line.size(); ++i) {
        const QChar c = line.at(i);
        if (c == QLatin1Char('\\') && i + 1 < line.size()) {
            current.append(line.at(++i));
        } else if (c == QLatin1Char(':')) {
            fields.append(current);
            current.clear();
        } else {
            current.append(c);
        }
    }
    fields.append(current);
    return fields;
}
