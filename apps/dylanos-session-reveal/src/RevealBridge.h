#pragma once

#include <QElapsedTimer>
#include <QObject>
#include <QString>

class QDBusServiceWatcher;

class RevealBridge : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool splashActive READ splashActive CONSTANT)

public:
    explicit RevealBridge(QObject *parent = nullptr);

    bool splashActive() const;

signals:
    void revealRequested(int delayMs);

private slots:
    void onRevealWidgetsSignal(int delayMs);
    void onSplashUnregistered(const QString &serviceName);
    void onScreenSaverActiveChanged(bool active);

private:
    void emitDebounced(int delayMs);

    bool m_splashActive = false;
    QElapsedTimer m_cooldown;
    bool m_hasEmitted = false;
    QDBusServiceWatcher *m_splashWatcher = nullptr;
};
