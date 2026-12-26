#include "node.h"

#include <QRegularExpression>
#include <cmath>

QColor parseColor(const QVariant &v, const QColor &fallback)
{
    const QString s = v.toString().trimmed();
    if (s.isEmpty() || s == QLatin1String("transparent"))
        return v.isValid() && !s.isEmpty() ? QColor(Qt::transparent) : fallback;
    if (s.startsWith(QLatin1String("rgba("))) {
        const QStringList p = s.mid(5, s.size() - 6).split(',');
        if (p.size() == 4)
            return QColor(p[0].trimmed().toInt(), p[1].trimmed().toInt(), p[2].trimmed().toInt(),
                          int(std::round(p[3].trimmed().toDouble() * 255)));
    }
    if (s.startsWith('#')) {
        // Orden CSS #RRGGBBAA (Qt usaría #AARRGGBB).
        const QString h = s.mid(1);
        bool ok = false;
        if (h.size() == 6 || h.size() == 8) {
            const uint rgb = h.left(6).toUInt(&ok, 16);
            if (ok) {
                const int a = h.size() == 8 ? h.mid(6, 2).toInt(nullptr, 16) : 255;
                return QColor((rgb >> 16) & 0xff, (rgb >> 8) & 0xff, rgb & 0xff, a);
            }
        }
        if (h.size() == 3) {
            const uint rgb = h.toUInt(&ok, 16);
            if (ok)
                return QColor(((rgb >> 8) & 0xf) * 17, ((rgb >> 4) & 0xf) * 17, (rgb & 0xf) * 17);
        }
    }
    return QColor(s).isValid() ? QColor(s) : fallback;
}

bool Node::flag(const char *key, bool def) const
{
    const auto it = props.constFind(QLatin1String(key));
    return it == props.constEnd() ? def : it->toBool();
}

QString Node::str(const char *key, const QString &def) const
{
    const auto it = props.constFind(QLatin1String(key));
    return it == props.constEnd() ? def : it->toString();
}

double Node::target(const char *key, double def) const
{
    const auto it = props.constFind(QLatin1String(key));
    if (it == props.constEnd() || !it->isValid() || it->isNull())
        return def;
    bool ok = false;
    const double d = it->toDouble(&ok);
    return ok ? d : def;
}

double Node::num(const char *key, double def, qint64 now) const
{
    const auto t = tweens.constFind(QLatin1String(key));
    if (t != tweens.constEnd()) {
        const Tween &tw = *t;
        qint64 e = now - tw.start - tw.delay;
        if (e <= 0)
            return tw.from;
        double p;
        if (tw.loop) {
            const double cycle = double(e % (2 * qint64(tw.duration))) / tw.duration;
            p = cycle <= 1 ? cycle : 2 - cycle;
        } else {
            if (e >= tw.duration)
                return tw.to;
            p = double(e) / tw.duration;
        }
        return tw.from + (tw.to - tw.from) * tw.curve.valueForProgress(p);
    }
    return target(key, def);
}

QColor Node::color(const char *key, const QColor &def, qint64 now) const
{
    const auto t = colorTweens.constFind(QLatin1String(key));
    if (t != colorTweens.constEnd()) {
        const ColorTween &c = *t;
        const qint64 e = now - c.start;
        if (e >= c.duration)
            return c.to;
        const double p = QEasingCurve(QEasingCurve::OutCubic).valueForProgress(double(std::max<qint64>(0, e)) / c.duration);
        return QColor::fromRgbF(c.from.redF() + (c.to.redF() - c.from.redF()) * p,
                                c.from.greenF() + (c.to.greenF() - c.from.greenF()) * p,
                                c.from.blueF() + (c.to.blueF() - c.from.blueF()) * p,
                                c.from.alphaF() + (c.to.alphaF() - c.from.alphaF()) * p);
    }
    const auto it = props.constFind(QLatin1String(key));
    return it == props.constEnd() ? def : parseColor(*it, def);
}

Insets insetsOf(const Node *n, const char *key)
{
    Insets i;
    const auto it = n->props.constFind(QLatin1String(key));
    if (it == n->props.constEnd())
        return i;
    const QVariantList l = it->toList();
    if (l.isEmpty()) {
        i.t = i.r = i.b = i.l = it->toDouble();
    } else if (l.size() == 2) {
        i.t = i.b = l[0].toDouble();
        i.l = i.r = l[1].toDouble();
    } else if (l.size() == 4) {
        i.t = l[0].toDouble();
        i.r = l[1].toDouble();
        i.b = l[2].toDouble();
        i.l = l[3].toDouble();
    }
    return i;
}

// ── Datos de trazado SVG (M L H V C S Q T A Z) → QPainterPath ─────────────

namespace {
struct Cursor {
    const QString &s;
    int i = 0;
    explicit Cursor(const QString &str) : s(str) {}
    void skip()
    {
        while (i < s.size() && (s[i].isSpace() || s[i] == ','))
            ++i;
    }
    bool more()
    {
        skip();
        return i < s.size();
    }
    bool isCmd()
    {
        skip();
        return i < s.size() && s[i].isLetter();
    }
    double number()
    {
        skip();
        const int st = i;
        if (i < s.size() && (s[i] == '-' || s[i] == '+'))
            ++i;
        bool dot = false;
        while (i < s.size() && (s[i].isDigit() || (s[i] == '.' && !dot))) {
            if (s[i] == '.')
                dot = true;
            ++i;
        }
        if (i < s.size() && (s[i] == 'e' || s[i] == 'E')) {
            ++i;
            if (i < s.size() && (s[i] == '-' || s[i] == '+'))
                ++i;
            while (i < s.size() && s[i].isDigit())
                ++i;
        }
        return s.mid(st, i - st).toDouble();
    }
    // Las banderas de arco pueden ir pegadas ("1 1" o "11").
    int flag()
    {
        skip();
        const int v = (i < s.size() && s[i] == '1') ? 1 : 0;
        ++i;
        return v;
    }
};

void arcTo(QPainterPath &p, QPointF from, double rx, double ry, double rotDeg, int large, int sweep, QPointF to)
{
    if (from == to)
        return;
    rx = std::abs(rx);
    ry = std::abs(ry);
    if (rx == 0 || ry == 0) {
        p.lineTo(to);
        return;
    }
    const double phi = rotDeg * M_PI / 180.0, cp = std::cos(phi), sp = std::sin(phi);
    const double dx = (from.x() - to.x()) / 2, dy = (from.y() - to.y()) / 2;
    const double x1 = cp * dx + sp * dy, y1 = -sp * dx + cp * dy;
    const double lambda = x1 * x1 / (rx * rx) + y1 * y1 / (ry * ry);
    if (lambda > 1) {
        rx *= std::sqrt(lambda);
        ry *= std::sqrt(lambda);
    }
    const double num = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1;
    const double den = rx * rx * y1 * y1 + ry * ry * x1 * x1;
    double coef = den == 0 ? 0 : std::sqrt(std::max(0.0, num / den));
    if (large == sweep)
        coef = -coef;
    const double cxp = coef * rx * y1 / ry, cyp = -coef * ry * x1 / rx;
    const double cx = cp * cxp - sp * cyp + (from.x() + to.x()) / 2;
    const double cy = sp * cxp + cp * cyp + (from.y() + to.y()) / 2;
    auto angle = [](double ux, double uy, double vx, double vy) {
        const double a = std::atan2(ux * vy - uy * vx, ux * vx + uy * vy);
        return a;
    };
    const double th1 = angle(1, 0, (x1 - cxp) / rx, (y1 - cyp) / ry);
    double dth = angle((x1 - cxp) / rx, (y1 - cyp) / ry, (-x1 - cxp) / rx, (-y1 - cyp) / ry);
    if (!sweep && dth > 0)
        dth -= 2 * M_PI;
    else if (sweep && dth < 0)
        dth += 2 * M_PI;
    const int segs = std::max(1, int(std::ceil(std::abs(dth) / (M_PI / 2))));
    const double step = dth / segs;
    const double t = 4.0 / 3.0 * std::tan(step / 4);
    double a = th1;
    for (int k = 0; k < segs; ++k) {
        const double a2 = a + step;
        const double c1 = std::cos(a), s1 = std::sin(a), c2 = std::cos(a2), s2 = std::sin(a2);
        auto map = [&](double x, double y) {
            return QPointF(cp * rx * x - sp * ry * y + cx, sp * rx * x + cp * ry * y + cy);
        };
        p.cubicTo(map(c1 - t * s1, s1 + t * c1), map(c2 + t * s2, s2 - t * c2), map(c2, s2));
        a = a2;
    }
}
} // namespace

QPainterPath parseSvgPath(const QString &d)
{
    QPainterPath path;
    Cursor c(d);
    QPointF cur, start, lastCtl;
    QChar cmd, prev;
    while (c.more()) {
        if (c.isCmd()) {
            prev = cmd;
            cmd = d[c.i++];
        }
        const bool rel = cmd.isLower();
        const QChar up = cmd.toUpper();
        auto pt = [&](double x, double y) { return rel ? QPointF(cur.x() + x, cur.y() + y) : QPointF(x, y); };
        if (up == 'Z') {
            path.closeSubpath();
            cur = start;
            continue;
        }
        if (up == 'M') {
            const double x = c.number(), y = c.number();
            cur = pt(x, y);
            start = cur;
            path.moveTo(cur);
            cmd = rel ? 'l' : 'L';
        } else if (up == 'L') {
            const double x = c.number(), y = c.number();
            cur = pt(x, y);
            path.lineTo(cur);
        } else if (up == 'H') {
            const double x = c.number();
            cur.setX(rel ? cur.x() + x : x);
            path.lineTo(cur);
        } else if (up == 'V') {
            const double y = c.number();
            cur.setY(rel ? cur.y() + y : y);
            path.lineTo(cur);
        } else if (up == 'C') {
            const double a = c.number(), b = c.number(), e = c.number(), f = c.number(), g = c.number(), h = c.number();
            const QPointF p1 = pt(a, b), p2 = pt(e, f), p3 = pt(g, h);
            path.cubicTo(p1, p2, p3);
            lastCtl = p2;
            cur = p3;
        } else if (up == 'S') {
            const double e = c.number(), f = c.number(), g = c.number(), h = c.number();
            const QPointF p1 = (prev.toUpper() == 'C' || prev.toUpper() == 'S') ? 2 * cur - lastCtl : cur;
            const QPointF p2 = pt(e, f), p3 = pt(g, h);
            path.cubicTo(p1, p2, p3);
            lastCtl = p2;
            cur = p3;
        } else if (up == 'Q') {
            const double a = c.number(), b = c.number(), e = c.number(), f = c.number();
            const QPointF p1 = pt(a, b), p2 = pt(e, f);
            path.quadTo(p1, p2);
            lastCtl = p1;
            cur = p2;
        } else if (up == 'A') {
            const double rx = c.number(), ry = c.number(), rot = c.number();
            const int large = c.flag(), sweep = c.flag();
            const double x = c.number(), y = c.number();
            const QPointF to = pt(x, y);
            arcTo(path, cur, rx, ry, rot, large, sweep, to);
            cur = to;
        } else {
            break; // comando desconocido
        }
        prev = cmd;
    }
    return path;
}
