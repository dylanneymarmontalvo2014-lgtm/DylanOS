#pragma once
// Árbol de nodos que React construye por el reconciliador. Sin QObject ni
// WebEngine: los nodos son datos puros que `SceneWidget` maquetea y pinta.

#include <QColor>
#include <QEasingCurve>
#include <QElapsedTimer>
#include <QHash>
#include <QList>
#include <QPainterPath>
#include <QRectF>
#include <QSizeF>
#include <QString>
#include <QStringList>
#include <QTextLayout>
#include <QVariantMap>
#include <memory>

struct Tween {
    double from = 0;
    double to = 0;
    qint64 start = 0;
    int duration = 0;
    int delay = 0;
    bool loop = false;
    QEasingCurve curve{QEasingCurve::OutCubic};
};

struct ColorTween {
    QColor from;
    QColor to;
    qint64 start = 0;
    int duration = 0;
};

QColor parseColor(const QVariant &v, const QColor &fallback = Qt::transparent);

struct Node {
    int id = 0;
    QString type;
    QVariantMap props;
    QStringList handlers;
    Node *parent = nullptr;
    QList<Node *> kids;

    QRectF rect;          // caja de borde, relativa al padre
    double contentH = 0;  // alto del contenido (scroll)
    double scrollY = 0;

    bool hover = false;
    bool pressed = false;
    bool focused = false;
    bool focusVisible = false;

    // Entrada de texto
    int caret = 0;
    int selAnchor = -1;

    QHash<QString, Tween> tweens;
    QHash<QString, ColorTween> colorTweens;

    // Caché de composición de texto
    std::unique_ptr<QTextLayout> layout;
    double layoutWidth = -1;
    double layoutHeight = 0;
    double layoutNatural = 0;
    QString layoutKey;

    bool has(const char *key) const { return props.contains(QLatin1String(key)); }
    bool flag(const char *key, bool def = false) const;
    QString str(const char *key, const QString &def = {}) const;
    double target(const char *key, double def) const;
    double num(const char *key, double def, qint64 now) const;
    QColor color(const char *key, const QColor &def, qint64 now) const;
    bool handles(const QString &name) const { return handlers.contains(name); }
};

struct Insets {
    double t = 0, r = 0, b = 0, l = 0;
    double h() const { return l + r; }
    double v() const { return t + b; }
};

Insets insetsOf(const Node *n, const char *key);
QPainterPath parseSvgPath(const QString &d);
