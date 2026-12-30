#include "scenewidget.h"

#include <algorithm>

#include <QApplication>
#include <QCursor>
#include <QFontMetricsF>
#include <QIcon>
#include <QImageReader>
#include <QKeyEvent>
#include <QKeySequence>
#include <QMouseEvent>
#include <QPainter>
#include <QWheelEvent>
#include <cmath>
#include <limits>

namespace {
constexpr double INF = std::numeric_limits<double>::infinity();
constexpr double NaN = std::numeric_limits<double>::quiet_NaN();

bool isAbs(const Node *n) { return n->flag("abs"); }
bool hiddenNode(const Node *n) { return n->str("display") == QLatin1String("none"); }

const QStringList kNumeric = {"opacity", "tx", "ty", "scale", "rot", "w", "h", "dash"};
const QStringList kColors = {"bg", "bg2", "borderColor", "color"};
} // namespace

SceneWidget::SceneWidget(QWidget *parent) : QWidget(parent)
{
    clock_.start();
    setMouseTracking(true);
    setFocusPolicy(Qt::StrongFocus);
    setAttribute(Qt::WA_TranslucentBackground);
    setAttribute(Qt::WA_OpaquePaintEvent, false);
    animTimer_.setInterval(16);
    connect(&animTimer_, &QTimer::timeout, this, [this] { update(); });
    commitTimer_.setSingleShot(true);
    commitTimer_.setInterval(0);
    connect(&commitTimer_, &QTimer::timeout, this, [this] {
        if (dirtyLayout_)
            relayout();
        update();
    });
}

// ── Mutaciones del árbol ───────────────────────────────────────────────────

void SceneWidget::create(int id, const QString &type, const QVariantMap &props, const QStringList &handlers)
{
    auto n = std::make_shared<Node>();
    n->id = id;
    n->type = type;
    n->props = props;
    n->handlers = handlers;
    nodes_.insert(id, n);
    startMountAnimation(n.get());
}

void SceneWidget::startTween(Node *n, const QString &key, const QVariant &from, const QVariant &to)
{
    const qint64 t = now();
    if (kColors.contains(key)) {
        ColorTween c;
        c.from = parseColor(from, Qt::transparent);
        c.to = parseColor(to, Qt::transparent);
        c.start = t;
        c.duration = std::max(1, int(n->target("transition", 180)));
        n->colorTweens.insert(key, c);
    } else {
        Tween tw;
        tw.from = from.toDouble();
        tw.to = to.toDouble();
        tw.start = t;
        tw.duration = std::max(1, int(n->target("transition", 180)));
        n->tweens.insert(key, tw);
    }
}

void SceneWidget::startMountAnimation(Node *n)
{
    const QVariantMap a = n->props.value("anim").toMap();
    if (a.isEmpty())
        return;
    const qint64 t = now();
    for (auto it = a.constBegin(); it != a.constEnd(); ++it) {
        const QVariantList range = it->toList();
        if (range.size() != 2)
            continue;
        Tween tw;
        tw.from = range[0].toDouble();
        tw.to = range[1].toDouble();
        tw.start = t;
        tw.duration = std::max(1, a.value("dur", 250).toInt());
        tw.delay = a.value("delay", 0).toInt();
        tw.loop = a.value("loop", false).toBool();
        const QString ease = a.value("ease", "out").toString();
        tw.curve = QEasingCurve(ease == "inout" ? QEasingCurve::InOutSine : ease == "linear" ? QEasingCurve::Linear
                                                                                              : QEasingCurve::OutCubic);
        n->tweens.insert(it.key(), tw);
    }
}

void SceneWidget::setProps(int id, const QVariantMap &props, const QStringList &handlers)
{
    Node *n = node(id);
    if (!n)
        return;
    n->handlers = handlers;
    const bool restartAnim = props.contains("animKey") && props.value("animKey") != n->props.value("animKey");
    const qint64 t = now();
    for (auto it = props.constBegin(); it != props.constEnd(); ++it) {
        const QString &k = it.key();
        const QVariant old = n->props.value(k);
        if (it->isNull() || !it->isValid())
            n->props.remove(k);
        else
            n->props.insert(k, *it);
        if (old == *it)
            continue;
        const bool animatable = kNumeric.contains(k) || kColors.contains(k);
        if (animatable && n->target("transition", 0) > 0 && !n->flag("noTransition")) {
            const QVariant from = kColors.contains(k) ? QVariant(n->color(k.toLatin1().constData(), Qt::transparent, t)) : QVariant(n->num(k.toLatin1().constData(), 0, t));
            // El color se anima desde el valor visible actual.
            if (kColors.contains(k)) {
                ColorTween c;
                c.from = n->color(k.toLatin1().constData(), Qt::transparent, t);
                c.to = parseColor(*it, Qt::transparent);
                c.start = t;
                c.duration = std::max(1, int(n->target("transition", 180)));
                n->colorTweens.insert(k, c);
            } else {
                Tween tw;
                tw.from = from.toDouble();
                tw.to = it->toDouble();
                tw.start = t;
                tw.duration = std::max(1, int(n->target("transition", 180)));
                n->tweens.insert(k, tw);
            }
        } else if (animatable) {
            n->tweens.remove(k);
            n->colorTweens.remove(k);
        }
        if (k == "value" && n->type == "input")
            n->caret = std::min(n->caret, int(n->props.value("value").toString().size()));
    }
    if (restartAnim) {
        n->tweens.clear();
        startMountAnimation(n);
    }
    n->layoutKey.clear();
    dirtyLayout_ = true;
}

void SceneWidget::append(int parent, int child)
{
    Node *p = node(parent), *c = node(child);
    if (!p || !c)
        return;
    if (c->parent)
        c->parent->kids.removeOne(c);
    c->parent = p;
    p->kids.append(c);
    dirtyLayout_ = true;
}

void SceneWidget::insertBefore(int parent, int child, int before)
{
    Node *p = node(parent), *c = node(child), *b = node(before);
    if (!p || !c)
        return;
    if (c->parent)
        c->parent->kids.removeOne(c);
    c->parent = p;
    const int idx = b ? p->kids.indexOf(b) : -1;
    if (idx < 0)
        p->kids.append(c);
    else
        p->kids.insert(idx, c);
    dirtyLayout_ = true;
}

void SceneWidget::remove(int parent, int child)
{
    Node *p = node(parent), *c = node(child);
    if (p && c) {
        p->kids.removeOne(c);
        c->parent = nullptr;
    }
    dirtyLayout_ = true;
}

void SceneWidget::destroyNode(int id)
{
    Node *n = node(id);
    if (!n)
        return;
    if (hover_ == n)
        hover_ = nullptr;
    if (focus_ == n)
        focus_ = nullptr;
    if (pressTarget_ == n)
        pressTarget_ = nullptr;
    if (drag_ == n)
        drag_ = nullptr;
    if (root_ == n)
        root_ = nullptr;
    for (Node *k : n->kids)
        k->parent = nullptr;
    if (n->parent)
        n->parent->kids.removeOne(n);
    nodes_.remove(id);
}

void SceneWidget::setRoot(int id)
{
    root_ = node(id);
    dirtyLayout_ = true;
}

void SceneWidget::commit()
{
    if (!commitTimer_.isActive())
        commitTimer_.start();
}

// ── Texto ──────────────────────────────────────────────────────────────────

QFont SceneWidget::fontFor(const Node *n) const
{
    QFont f;
    if (n->flag("mono"))
        f.setFamilies({"JetBrains Mono", "DejaVu Sans Mono", "monospace"});
    else
        f.setFamilies({"Inter", "Noto Sans", "Cantarell", "sans-serif"});
    f.setPixelSize(std::max(1, int(std::round(n->target("size", 13)))));
    f.setWeight(QFont::Weight(std::clamp(int(n->target("weight", 400)), 1, 1000)));
    f.setItalic(n->flag("italic"));
    const double ls = n->target("spacing", 0);
    if (ls != 0)
        f.setLetterSpacing(QFont::AbsoluteSpacing, ls);
    f.setHintingPreference(QFont::PreferNoHinting);
    return f;
}

void SceneWidget::ensureText(Node *n, double wrapWidth)
{
    QString text = n->str("text");
    const QVariantList spans = n->props.value("spans").toList();
    if (!spans.isEmpty()) {
        text.clear();
        for (const QVariant &s : spans)
            text += s.toMap().value("text").toString();
    }
    if (n->flag("upper"))
        text = text.toUpper();
    const QFont font = fontFor(n);
    const int maxLines = int(n->target("lines", 0));
    const bool wrapOff = !std::isfinite(wrapWidth) || n->flag("nowrap");
    if (maxLines == 1 && std::isfinite(wrapWidth) && n->flag("ellipsis"))
        text = QFontMetricsF(font).elidedText(text, Qt::ElideRight, std::max(1.0, wrapWidth));
    const QString key = text + QChar(1) + font.key() + QChar(1) + QString::number(wrapOff ? -1 : std::round(wrapWidth * 4)) + QChar(1)
        + QString::number(n->target("lh", 0)) + QString::number(maxLines) + QString::number(spans.size());
    if (n->layout && n->layoutKey == key)
        return;
    n->layoutKey = key;
    n->layout = std::make_unique<QTextLayout>(text, font);
    QTextOption opt;
    opt.setWrapMode(wrapOff ? QTextOption::NoWrap : QTextOption::WrapAtWordBoundaryOrAnywhere);
    n->layout->setTextOption(opt);
    if (!spans.isEmpty()) {
        QList<QTextLayout::FormatRange> ranges;
        int pos = 0;
        for (const QVariant &sv : spans) {
            const QVariantMap s = sv.toMap();
            const QString t = s.value("text").toString();
            QTextCharFormat cf;
            if (s.contains("weight"))
                cf.setFontWeight(s.value("weight").toInt());
            if (s.contains("color"))
                cf.setForeground(parseColor(s.value("color")));
            if (s.value("mono").toBool())
                cf.setFontFamilies({"JetBrains Mono", "DejaVu Sans Mono", "monospace"});
            QTextLayout::FormatRange r;
            r.start = pos;
            r.length = int(t.size());
            r.format = cf;
            ranges.append(r);
            pos += int(t.size());
        }
        n->layout->setFormats(ranges);
    }
    const double lh = n->target("lh", 0);
    const double lineH = lh > 0 ? lh * font.pixelSize() : 0;
    double y = 0, widest = 0;
    int count = 0;
    n->layout->beginLayout();
    for (;;) {
        QTextLine line = n->layout->createLine();
        if (!line.isValid())
            break;
        line.setLineWidth(wrapOff ? 1e7 : std::max(1.0, wrapWidth));
        const double h = lineH > 0 ? lineH : line.height();
        line.setPosition(QPointF(0, y + (h - line.height()) / 2));
        widest = std::max(widest, line.naturalTextWidth());
        y += h;
        if (maxLines > 0 && ++count >= maxLines)
            break;
    }
    n->layout->endLayout();
    n->layoutWidth = wrapWidth;
    n->layoutHeight = y;
    n->layoutNatural = std::ceil(widest);
}

QPixmap SceneWidget::pixmapFor(const Node *n, QSizeF size) const
{
    const qreal dpr = devicePixelRatioF();
    const QSize px(std::max(1, int(std::ceil(size.width() * dpr))), std::max(1, int(std::ceil(size.height() * dpr))));
    const QString icon = n->str("icon");
    const QString src = n->str("src");
    const QString key = (QStringLiteral("icon:") + icon + QStringLiteral("|") + src) + QStringLiteral("@%1x%2").arg(px.width()).arg(px.height());
    if (auto it = pixmaps_.constFind(key); it != pixmaps_.constEnd())
        return *it;
    QPixmap pm;
    if (!icon.isEmpty()) {
        const QIcon ic = QIcon::fromTheme(icon);
        if (!ic.isNull())
            pm = ic.pixmap(px);
    }
    if (pm.isNull() && !src.isEmpty()) {
        QImageReader r(src);
        r.setAutoTransform(true);
        if (r.format() == "svg" || r.format() == "svgz") {
            r.setScaledSize(px);
        } else {
            const QSize natural = r.size();
            if (natural.isValid() && (natural.width() > px.width() * 2))
                r.setScaledSize(natural.scaled(px.width() * 2, px.height() * 2, Qt::KeepAspectRatioByExpanding));
        }
        pm = QPixmap::fromImage(r.read());
    }
    if (!pm.isNull())
        pm.setDevicePixelRatio(pm.devicePixelRatio());
    pixmaps_.insert(key, pm);
    return pm;
}

// ── Maquetación ────────────────────────────────────────────────────────────

QSizeF SceneWidget::measure(Node *n, double maxW)
{
    const qint64 t = now();
    const double fw = n->num("w", NaN, t), fh = n->num("h", NaN, t);
    double w = 0, h = 0;
    if (n->type == "text") {
        const double avail = std::isnan(fw) ? maxW : fw;
        ensureText(n, avail);
        w = std::isnan(fw) ? std::min(n->layoutNatural, maxW) : fw;
        h = std::isnan(fh) ? n->layoutHeight : fh;
    } else if (n->type == "image") {
        w = std::isnan(fw) ? n->target("iw", 0) : fw;
        h = std::isnan(fh) ? n->target("ih", w) : fh;
    } else if (n->type == "icon") {
        const double s = n->target("size", 20);
        w = std::isnan(fw) ? s : fw;
        h = std::isnan(fh) ? s : fh;
    } else if (n->type == "input") {
        const Insets pad = insetsOf(n, "pad");
        w = std::isnan(fw) ? std::min(maxW, 240.0) : fw;
        h = std::isnan(fh) ? QFontMetricsF(fontFor(n)).height() + pad.v() : fh;
    } else {
        const Insets pad = insetsOf(n, "pad");
        const double inner = (std::isnan(fw) ? maxW : fw) - pad.h();
        const QSizeF c = layoutChildren(n, inner, NaN, false);
        w = std::isnan(fw) ? c.width() + pad.h() : fw;
        h = std::isnan(fh) ? c.height() + pad.v() : fh;
    }
    w = std::max(w, n->target("minW", 0.0));
    h = std::max(h, n->target("minH", 0.0));
    if (n->has("maxW"))
        w = std::min(w, n->target("maxW", INF));
    if (n->has("maxH"))
        h = std::min(h, n->target("maxH", INF));
    return {w, h};
}

void SceneWidget::arrange(Node *n, double w, double h)
{
    n->rect.setSize({w, h});
    if (n->type == "text") {
        ensureText(n, w);
    } else if (n->type == "box") {
        const Insets pad = insetsOf(n, "pad");
        const bool scroll = n->str("overflow") == QLatin1String("scroll");
        const QSizeF c = layoutChildren(n, w - pad.h(), scroll ? NaN : h - pad.v(), true);
        n->contentH = c.height() + pad.v();
        n->scrollY = std::clamp(n->scrollY, 0.0, std::max(0.0, n->contentH - h));
    }
}

QSizeF SceneWidget::layoutChildren(Node *n, double innerW, double innerH, bool commit)
{
    const qint64 t = now();
    const Insets pad = insetsOf(n, "pad");
    QList<Node *> kids;
    for (Node *k : n->kids)
        if (!isAbs(k) && !hiddenNode(k))
            kids.append(k);

    const bool column = n->str("dir", "column") != QLatin1String("row");
    const double gap = n->target("gap", 0);
    const QString alignAll = n->str("align", "stretch");
    const QString justify = n->str("justify", "start");
    double contentW = 0, contentH = 0;

    const int cols = int(n->target("grid", 0));
    if (cols > 0) {
        const double gx = n->has("colGap") ? n->target("colGap", 0) : gap;
        const double gy = n->has("rowGap") ? n->target("rowGap", 0) : gap;
        const double avail = std::isfinite(innerW) ? innerW : 600;
        const double cell = std::max(0.0, (avail - gx * (cols - 1)) / cols);
        double y = 0;
        for (int i = 0; i < kids.size(); i += cols) {
            double rowH = 0;
            for (int j = i; j < std::min<int>(i + cols, kids.size()); ++j) {
                Node *k = kids[j];
                const double fh = k->num("h", NaN, t);
                rowH = std::max(rowH, std::isnan(fh) ? measure(k, cell).height() : fh);
            }
            for (int j = i; j < std::min<int>(i + cols, kids.size()); ++j) {
                Node *k = kids[j];
                if (commit) {
                    arrange(k, cell, rowH);
                    k->rect.moveTo(pad.l + (j - i) * (cell + gx), pad.t + y);
                }
            }
            y += rowH + (i + cols < kids.size() ? gy : 0);
        }
        contentW = avail;
        contentH = y;
    } else if (column) {
        struct Item { Node *n; double w, h, grow; Insets m; QString align; };
        QList<Item> items;
        double used = 0, growSum = 0;
        for (Node *k : kids) {
            Item it;
            it.n = k;
            it.m = insetsOf(k, "m");
            it.align = k->str("self", alignAll);
            const double fw = k->num("w", NaN, t), fh = k->num("h", NaN, t);
            const double availW = std::isfinite(innerW) ? innerW - it.m.h() : INF;
            if (!std::isnan(fw))
                it.w = fw;
            else if (it.align == QLatin1String("stretch") && std::isfinite(availW) && commit)
                it.w = availW;
            else
                it.w = measure(k, availW).width();
            const double flex = k->target("flex", 0);
            it.grow = flex > 0 ? flex : k->target("grow", 0);
            it.h = (flex > 0 && std::isnan(fh)) ? 0 : (std::isnan(fh) ? measure(k, it.w).height() : fh);
            growSum += it.grow;
            used += it.h + it.m.v();
            items.append(it);
        }
        used += gap * std::max<qsizetype>(0, items.size() - 1);
        double free = std::isfinite(innerH) ? innerH - used : 0;
        double offset = 0, between = 0;
        if (free > 0 && growSum > 0) {
            for (Item &it : items)
                it.h += free * it.grow / growSum;
            free = 0;
        } else if (free > 0) {
            if (justify == QLatin1String("center"))
                offset = free / 2;
            else if (justify == QLatin1String("end"))
                offset = free;
            else if (justify == QLatin1String("between") && items.size() > 1)
                between = free / (items.size() - 1);
        }
        double y = offset;
        for (int i = 0; i < items.size(); ++i) {
            Item &it = items[i];
            y += it.m.t;
            double x = it.m.l;
            const double avail = std::isfinite(innerW) ? innerW : it.w + it.m.h();
            if (it.align == QLatin1String("center"))
                x = it.m.l + (avail - it.m.h() - it.w) / 2;
            else if (it.align == QLatin1String("end"))
                x = avail - it.m.r - it.w;
            if (commit) {
                arrange(it.n, it.w, it.h);
                it.n->rect.moveTo(pad.l + x, pad.t + y);
            }
            contentW = std::max(contentW, x + it.w + it.m.r);
            y += it.h + it.m.b + gap + between;
        }
        contentH = std::max(0.0, y - gap - between);
        if (items.isEmpty())
            contentH = 0;
    } else {
        struct Item { Node *n; double w, h, grow, shrink; Insets m; QString align; bool fixedW; };
        QList<Item> items;
        for (Node *k : kids) {
            Item it;
            it.n = k;
            it.m = insetsOf(k, "m");
            it.align = k->str("self", alignAll);
            const double fw = k->num("w", NaN, t);
            it.fixedW = !std::isnan(fw);
            const double flex = k->target("flex", 0);
            it.grow = flex > 0 ? flex : k->target("grow", 0);
            it.shrink = it.fixedW ? 0 : k->target("shrink", k->type == "image" || k->type == "icon" ? 0 : 1);
            it.w = it.fixedW ? fw : (flex > 0 && std::isfinite(innerW) ? 0 : measure(k, INF).width());
            it.h = 0;
            items.append(it);
        }
        const bool wrap = n->flag("wrap");
        const double gy = n->has("rowGap") ? n->target("rowGap", 0) : gap;
        // Reparto en líneas.
        QList<QList<int>> lines(1);
        if (wrap && std::isfinite(innerW)) {
            double acc = 0;
            for (int i = 0; i < items.size(); ++i) {
                const double wi = items[i].w + items[i].m.h();
                if (!lines.last().isEmpty() && acc + gap + wi > innerW + 0.5) {
                    lines.append(QList<int>());
                    acc = 0;
                }
                acc += (lines.last().isEmpty() ? 0 : gap) + wi;
                lines.last().append(i);
            }
        } else {
            for (int i = 0; i < items.size(); ++i)
                lines.last().append(i);
        }
        double y = 0;
        for (int li = 0; li < lines.size(); ++li) {
            const QList<int> &ln = lines[li];
            double used = gap * std::max<qsizetype>(0, ln.size() - 1), growSum = 0, shrinkBase = 0;
            for (int i : ln) {
                used += items[i].w + items[i].m.h();
                growSum += items[i].grow;
                shrinkBase += items[i].shrink * items[i].w;
            }
            double free = std::isfinite(innerW) ? innerW - used : 0;
            if (free < 0 && shrinkBase > 0) {
                for (int i : ln)
                    items[i].w = std::max(0.0, items[i].w + free * items[i].shrink * items[i].w / shrinkBase);
                free = 0;
            } else if (free > 0 && growSum > 0) {
                for (int i : ln)
                    items[i].w += free * items[i].grow / growSum;
                free = 0;
            }
            if (!commit)
                free = 0; // al medir no se centra ni reparte: solo contenido
            double lineH = 0;
            for (int i : ln) {
                Item &it = items[i];
                const double fh = it.n->num("h", NaN, t);
                it.h = std::isnan(fh) ? measure(it.n, it.w).height() : fh;
                lineH = std::max(lineH, it.h + it.m.v());
            }
            const bool single = lines.size() == 1;
            if (single && std::isfinite(innerH))
                lineH = std::max(lineH, innerH);
            double offset = 0, between = 0;
            if (free > 0) {
                if (justify == QLatin1String("center"))
                    offset = free / 2;
                else if (justify == QLatin1String("end"))
                    offset = free;
                else if (justify == QLatin1String("between") && ln.size() > 1)
                    between = free / (ln.size() - 1);
            }
            double x = offset;
            for (int i : ln) {
                Item &it = items[i];
                x += it.m.l;
                double cy = it.m.t, ch = it.h;
                if (it.align == QLatin1String("center"))
                    cy = it.m.t + (lineH - it.m.v() - it.h) / 2;
                else if (it.align == QLatin1String("end"))
                    cy = lineH - it.m.b - it.h;
                else if (it.align == QLatin1String("stretch") && std::isnan(it.n->num("h", NaN, t))) {
                    ch = lineH - it.m.v();
                }
                if (commit) {
                    arrange(it.n, it.w, ch);
                    it.n->rect.moveTo(pad.l + x, pad.t + y + cy);
                }
                x += it.w + it.m.r + gap + between;
            }
            contentW = std::max(contentW, x - gap - between);
            y += lineH + (li + 1 < lines.size() ? gy : 0);
        }
        contentH = y;
        if (items.isEmpty()) {
            contentW = 0;
            contentH = 0;
        }
    }

    // Hijos absolutos: relativos a la caja de borde del padre.
    if (commit) {
        const double W = n->rect.width(), H = n->rect.height();
        for (Node *k : n->kids) {
            if (!isAbs(k) || hiddenNode(k))
                continue;
            const double l = k->target("left", NaN), r = k->target("right", NaN);
            const double tp = k->target("top", NaN), b = k->target("bottom", NaN);
            double kw = k->num("w", NaN, t), kh = k->num("h", NaN, t);
            if (std::isnan(kw))
                kw = (!std::isnan(l) && !std::isnan(r)) ? W - l - r : measure(k, W).width();
            if (std::isnan(kh))
                kh = (!std::isnan(tp) && !std::isnan(b)) ? H - tp - b : measure(k, kw).height();
            const double x = !std::isnan(l) ? l : (!std::isnan(r) ? W - r - kw : (W - kw) / 2);
            const double y = !std::isnan(tp) ? tp : (!std::isnan(b) ? H - b - kh : (H - kh) / 2);
            arrange(k, kw, kh);
            k->rect.moveTo(x, y);
        }
    }
    return {contentW, contentH};
}

void SceneWidget::relayout()
{
    dirtyLayout_ = false;
    if (!root_)
        return;
    arrange(root_, width(), height());
    root_->rect.moveTo(0, 0);
}

// ── Pintado ────────────────────────────────────────────────────────────────

void SceneWidget::paintShadow(QPainter &p, const QRectF &r, double radius, const Node *n)
{
    const double blur = n->target("shadowBlur", 0);
    if (blur <= 0)
        return;
    QColor c = parseColor(n->props.value("shadowColor"), QColor(0, 0, 0, 110));
    const double dy = n->target("shadowY", 0);
    const int steps = 9;
    p.save();
    p.setPen(Qt::NoPen);
    for (int i = steps; i >= 1; --i) {
        const double f = double(i) / steps;
        QColor cc = c;
        cc.setAlphaF(c.alphaF() * 0.16 * (1.0 - f * 0.55));
        p.setBrush(cc);
        const double e = blur * f;
        p.drawRoundedRect(r.adjusted(-e, -e + dy, e, e + dy), radius + e, radius + e);
    }
    p.restore();
}

void SceneWidget::paintText(QPainter &p, Node *n, const QRectF &box)
{
    if (!n->layout)
        return;
    const QColor col = n->color("color", QColor("#f4f1f1"), now());
    p.setPen(col);
    const QString align = n->str("textAlign", "left");
    const double maxLines = n->target("lines", 0);
    Q_UNUSED(maxLines)
    for (int i = 0; i < n->layout->lineCount(); ++i) {
        const QTextLine line = n->layout->lineAt(i);
        double off = 0;
        const double lw = line.naturalTextWidth();
        if (align == QLatin1String("center"))
            off = (box.width() - lw) / 2;
        else if (align == QLatin1String("right"))
            off = box.width() - lw;
        line.draw(&p, QPointF(box.left() + off, box.top()));
    }
}

void SceneWidget::paintInput(QPainter &p, Node *n, const QRectF &box)
{
    const Insets pad = insetsOf(n, "pad");
    const QRectF inner = box.adjusted(pad.l, pad.t, -pad.r, -pad.b);
    const QFont font = fontFor(n);
    const QFontMetricsF fm(font);
    const QString value = n->str("value");
    p.save();
    p.setClipRect(inner);
    p.setFont(font);
    const double y = inner.top() + (inner.height() - fm.height()) / 2 + fm.ascent();
    if (value.isEmpty()) {
        p.setPen(parseColor(n->props.value("placeholderColor"), QColor(125, 118, 119)));
        p.drawText(QPointF(inner.left(), y), n->str("placeholder"));
    } else {
        p.setPen(n->color("color", QColor("#f4f1f1"), now()));
        p.drawText(QPointF(inner.left(), y), value);
    }
    if (n->focused && (now() / 530) % 2 == 0) {
        const double cx = inner.left() + fm.horizontalAdvance(value.left(n->caret));
        p.setPen(QPen(QColor("#ff5274"), 1.5));
        p.drawLine(QPointF(cx, inner.top() + 2), QPointF(cx, inner.bottom() - 2));
    }
    p.restore();
}

void SceneWidget::paintIcon(QPainter &p, Node *n, const QRectF &box)
{
    const QString d = n->str("d");
    if (d.isEmpty())
        return;
    if (!paths_.contains(d))
        paths_.insert(d, parseSvgPath(d));
    const QPainterPath &path = paths_[d];
    const double vb = n->target("vb", 24);
    const double s = std::min(box.width(), box.height()) / vb;
    p.save();
    p.translate(box.center() - QPointF(vb * s / 2, vb * s / 2));
    p.scale(s, s);
    QPen pen(n->color("color", QColor("#f4f1f1"), now()));
    const double sw = n->target("strokeW", 1.8);
    pen.setWidthF(sw);
    pen.setCapStyle(Qt::RoundCap);
    pen.setJoinStyle(Qt::RoundJoin);
    const double dash = n->num("dash", -1, now());
    if (dash >= 0) {
        const double len = path.length();
        pen.setDashPattern({std::max(0.0, dash) * len / sw + 0.001, len / sw + 10});
    }
    // `fill` rellena el trazado (iconos sólidos); strokeW 0 omite el contorno.
    p.setPen(sw > 0 ? pen : QPen(Qt::NoPen));
    p.setBrush(n->has("fill") ? QBrush(n->color("fill", QColor("#f4f1f1"), now())) : QBrush(Qt::NoBrush));
    p.setRenderHint(QPainter::Antialiasing);
    p.drawPath(path);
    p.restore();
}

void SceneWidget::paintNode(QPainter &p, Node *n, QPointF origin, double opacity, bool &animating)
{
    if (hiddenNode(n))
        return;
    const qint64 t = now();
    for (auto it = n->tweens.constBegin(); it != n->tweens.constEnd(); ++it)
        if (it->loop || t < it->start + it->delay + it->duration)
            animating = true;
    for (auto it = n->colorTweens.constBegin(); it != n->colorTweens.constEnd(); ++it)
        if (t < it->start + it->duration)
            animating = true;

    const double op = n->num("opacity", 1, t) * opacity;
    if (op <= 0.001)
        return;
    QRectF r(origin + n->rect.topLeft(), n->rect.size());
    const double tx = n->num("tx", 0, t), ty = n->num("ty", 0, t);
    const double scale = n->num("scale", 1, t), rot = n->num("rot", 0, t);

    p.save();
    p.setOpacity(1.0);
    if (tx != 0 || ty != 0 || scale != 1 || rot != 0) {
        p.translate(r.center());
        p.translate(tx, ty);
        if (rot != 0)
            p.rotate(rot);
        p.scale(scale, scale);
        p.translate(-r.center());
    }
    const double radius = std::min(n->target("radius", 0), std::min(r.width(), r.height()) / 2);
    const QRectF local = r;

    p.setRenderHint(QPainter::Antialiasing);
    p.setRenderHint(QPainter::SmoothPixmapTransform);
    p.setRenderHint(QPainter::TextAntialiasing);
    p.setOpacity(op);

    if (n->type == "box") {
        paintShadow(p, local, radius, n);
        const QColor c1 = n->color("bg", Qt::transparent, t);
        if (c1.alpha() > 0 || n->has("bg2")) {
            QBrush brush(c1);
            if (n->has("bg2")) {
                const QColor c2 = n->color("bg2", c1, t);
                const QString g = n->str("grad", "v");
                if (g == QLatin1String("radial")) {
                    QRadialGradient rg(local.center().x(), local.top() + local.height() * n->target("glowY", 0.0), std::max(local.width(), local.height()) * n->target("glowR", 0.7));
                    rg.setColorAt(0, c1);
                    rg.setColorAt(1, c2);
                    brush = QBrush(rg);
                } else {
                    QLinearGradient lg;
                    if (g == QLatin1String("h"))
                        lg = QLinearGradient(local.topLeft(), local.topRight());
                    else if (g == QLatin1String("d"))
                        lg = QLinearGradient(local.topLeft(), local.bottomRight());
                    else
                        lg = QLinearGradient(local.topLeft(), local.bottomLeft());
                    lg.setColorAt(0, c1);
                    lg.setColorAt(1, c2);
                    brush = QBrush(lg);
                }
            }
            p.setPen(Qt::NoPen);
            p.setBrush(brush);
            p.drawRoundedRect(local, radius, radius);
        }
        const double bw = n->num("borderW", 0, t);
        if (bw > 0) {
            p.setPen(QPen(n->color("borderColor", QColor(255, 255, 255, 20), t), bw));
            p.setBrush(Qt::NoBrush);
            p.drawRoundedRect(local.adjusted(bw / 2, bw / 2, -bw / 2, -bw / 2), std::max(0.0, radius - bw / 2), std::max(0.0, radius - bw / 2));
        }
        // Brillo especular superior.
        if (n->flag("specular")) {
            QLinearGradient sg(local.topLeft(), local.topRight());
            sg.setColorAt(0, QColor(255, 255, 255, 0));
            sg.setColorAt(0.2, parseColor(n->props.value("specularColor"), QColor(255, 255, 255, 60)));
            // El filo crimson de en medio es la marca "Crimson Glass" (AGENTS.md); una
            // app puede pasar `specularMid` para tintarlo con su propio color de acento.
            sg.setColorAt(0.5, n->color("specularMid", QColor(220, 20, 60, 140), t));
            sg.setColorAt(0.8, parseColor(n->props.value("specularColor"), QColor(255, 255, 255, 60)));
            sg.setColorAt(1, QColor(255, 255, 255, 0));
            p.setPen(QPen(QBrush(sg), 1));
            p.drawLine(local.topLeft() + QPointF(radius, 0.5), local.topRight() + QPointF(-radius, 0.5));
        }
    } else if (n->type == "text") {
        paintText(p, n, local);
    } else if (n->type == "image") {
        const QPixmap pm = pixmapFor(n, local.size());
        if (pm.isNull() && n->has("fallbackD")) {
            // Icono del tema ausente: baldosa oscura con el glifo de la app.
            const double side = std::min(local.width(), local.height());
            const QRectF tile = QRectF(0, 0, side, side).translated(local.center() - QPointF(side / 2, side / 2));
            QRadialGradient rg(tile.center().x(), tile.top(), side * 0.9);
            rg.setColorAt(0, QColor(220, 20, 60, 110));
            rg.setColorAt(1, QColor("#0a0a0a"));
            p.setPen(QPen(QColor("#2e2736"), 1));
            p.setBrush(rg);
            p.drawRoundedRect(tile, side * 0.24, side * 0.24);
            const QString d = n->str("fallbackD");
            if (!paths_.contains(d))
                paths_.insert(d, parseSvgPath(d));
            const double sc = side * 0.5 / 24.0;
            p.save();
            p.translate(tile.center() - QPointF(12 * sc, 12 * sc));
            p.scale(sc, sc);
            QPen pen(QColor("#ffffff"), 2.0);
            pen.setCapStyle(Qt::RoundCap);
            pen.setJoinStyle(Qt::RoundJoin);
            p.setPen(pen);
            p.setBrush(Qt::NoBrush);
            p.drawPath(paths_[d]);
            p.restore();
        } else if (!pm.isNull()) {
            const QSizeF src = QSizeF(pm.size()) / pm.devicePixelRatio();
            QRectF dst = local;
            const bool cover = n->str("fit", "contain") == QLatin1String("cover");
            if (src.width() > 0 && src.height() > 0) {
                const double sc = cover ? std::max(local.width() / src.width(), local.height() / src.height())
                                        : std::min(local.width() / src.width(), local.height() / src.height());
                dst = QRectF(0, 0, src.width() * sc, src.height() * sc);
                dst.moveCenter(local.center());
            }
            p.save();
            if (radius > 0) {
                QPainterPath clip;
                clip.addRoundedRect(local, radius, radius);
                p.setClipPath(clip, Qt::IntersectClip);
            } else {
                p.setClipRect(local);
            }
            p.drawPixmap(dst, pm, QRectF(QPointF(0, 0), QSizeF(pm.size())));
            p.restore();
        }
    } else if (n->type == "icon") {
        paintIcon(p, n, local);
    } else if (n->type == "input") {
        const QColor c1 = n->color("bg", Qt::transparent, t);
        p.setPen(Qt::NoPen);
        p.setBrush(c1);
        p.drawRoundedRect(local, radius, radius);
        const double bw = n->num("borderW", 0, t);
        if (bw > 0) {
            p.setPen(QPen(n->focused ? QColor("#ff5274") : n->color("borderColor", QColor(255, 255, 255, 20), t), bw));
            p.setBrush(Qt::NoBrush);
            p.drawRoundedRect(local.adjusted(bw / 2, bw / 2, -bw / 2, -bw / 2), radius, radius);
        }
        paintInput(p, n, local);
    }

    // Hijos
    const bool clip = n->str("overflow") == QLatin1String("hidden") || n->str("overflow") == QLatin1String("scroll");
    p.save();
    if (clip) {
        QPainterPath cp;
        cp.addRoundedRect(local, radius, radius);
        p.setClipPath(cp, Qt::IntersectClip);
    }
    const QPointF childOrigin = local.topLeft() - QPointF(0, n->scrollY);
    for (Node *k : n->kids)
        paintNode(p, k, childOrigin, op, animating);
    p.restore();

    // Barra de desplazamiento
    if (n->str("overflow") == QLatin1String("scroll") && n->contentH > r.height() + 1) {
        const double ratio = r.height() / n->contentH;
        const double th = std::max(30.0, r.height() * ratio);
        const double ty2 = r.top() + (r.height() - th) * (n->scrollY / std::max(1.0, n->contentH - r.height()));
        p.setPen(Qt::NoPen);
        p.setBrush(QColor(255, 255, 255, 55));
        p.drawRoundedRect(QRectF(r.right() - 7, ty2 + 2, 4, th - 4), 2, 2);
    }

    // Anillo de foco (solo con teclado)
    if (n->focused && n->focusVisible && n->type != "input" && n->flag("focusable")) {
        p.setPen(QPen(QColor("#ff5274"), 2));
        p.setBrush(Qt::NoBrush);
        p.drawRoundedRect(local.adjusted(-2, -2, 2, 2), radius + 2, radius + 2);
    }
    p.restore();
}

void SceneWidget::paintEvent(QPaintEvent *)
{
    QPainter p(this);
    p.setCompositionMode(QPainter::CompositionMode_Source);
    p.fillRect(rect(), Qt::transparent);
    p.setCompositionMode(QPainter::CompositionMode_SourceOver);
    if (dirtyLayout_)
        relayout();
    bool animating = false;
    if (root_)
        paintNode(p, root_, QPointF(0, 0), 1.0, animating);
    // La relación de aspecto cambia con las animaciones de tamaño.
    if (animating) {
        dirtyLayout_ = true;
        if (!animTimer_.isActive())
            animTimer_.start();
    } else if (animTimer_.isActive() && !(focus_ && focus_->type == "input")) {
        animTimer_.stop();
    }
    if (focus_ && focus_->type == "input" && !animTimer_.isActive())
        animTimer_.start();
}

void SceneWidget::resizeEvent(QResizeEvent *)
{
    dirtyLayout_ = true;
    update();
}

// ── Eventos ────────────────────────────────────────────────────────────────

QPointF SceneWidget::originOf(const Node *n) const
{
    QPointF o(0, 0);
    for (const Node *p = n->parent; p; p = p->parent)
        o += p->rect.topLeft() - QPointF(0, p->scrollY);
    return o;
}

Node *SceneWidget::hitTest(Node *n, QPointF pos, QPointF origin, QPointF *outOrigin) const
{
    if (hiddenNode(n) || n->str("pointer") == QLatin1String("none"))
        return nullptr;
    const QRectF r(origin + n->rect.topLeft(), n->rect.size());
    if (!r.contains(pos))
        return nullptr;
    const QPointF childOrigin = r.topLeft() - QPointF(0, n->scrollY);
    for (int i = n->kids.size() - 1; i >= 0; --i) {
        if (Node *h = hitTest(n->kids[i], pos, childOrigin, outOrigin))
            return h;
    }
    if (outOrigin)
        *outOrigin = origin;
    return n;
}

Node *SceneWidget::ancestorWith(Node *n, const QString &handler) const
{
    for (Node *p = n; p; p = p->parent)
        if (p->handles(handler) && !p->flag("disabled"))
            return p;
    return nullptr;
}

bool SceneWidget::fire(Node *n, const QString &name, const QVariantMap &ev)
{
    if (!n || !dispatch_ || !n->handles(name))
        return false;
    return dispatch_(n->id, name, ev);
}

void SceneWidget::setHover(Node *target)
{
    if (target == hover_)
        return;
    QList<Node *> oldChain, newChain;
    for (Node *p = hover_; p; p = p->parent)
        oldChain.append(p);
    for (Node *p = target; p; p = p->parent)
        newChain.append(p);
    for (Node *p : oldChain)
        if (!newChain.contains(p)) {
            p->hover = false;
            fire(p, "onLeave");
        }
    for (Node *p : newChain)
        if (!oldChain.contains(p)) {
            p->hover = true;
            fire(p, "onEnter");
        }
    hover_ = target;
    Node *c = target;
    Qt::CursorShape shape = Qt::ArrowCursor;
    for (; c; c = c->parent) {
        if (c->type == "input") {
            shape = Qt::IBeamCursor;
            break;
        }
        if (c->handles("onClick") && !c->flag("disabled")) {
            shape = Qt::PointingHandCursor;
            break;
        }
        if (c->flag("disabled")) {
            shape = Qt::ForbiddenCursor;
            break;
        }
    }
    setCursor(shape);
}

void SceneWidget::mouseMoveEvent(QMouseEvent *e)
{
    if (!root_)
        return;
    if (drag_ && (e->buttons() & Qt::LeftButton))
        fireDrag(e->position());
    setHover(hitTest(root_, e->position(), QPointF(0, 0)));
    update();
}

QSizeF SceneWidget::preferredSize(double width)
{
    return root_ ? measure(root_, width) : QSizeF();
}

// Arrastre (deslizadores): posición relativa 0..1 dentro del nodo con onDrag.
void SceneWidget::fireDrag(QPointF pos)
{
    if (!drag_)
        return;
    const QPointF o = originOf(drag_) + drag_->rect.topLeft();
    const double w = std::max(1.0, drag_->rect.width());
    const double h = std::max(1.0, drag_->rect.height());
    fire(drag_, "onDrag", {{"x", std::clamp((pos.x() - o.x()) / w, 0.0, 1.0)},
                           {"y", std::clamp((pos.y() - o.y()) / h, 0.0, 1.0)},
                           {"w", w},
                           {"h", h}});
}

void SceneWidget::leaveEvent(QEvent *)
{
    setHover(nullptr);
}

void SceneWidget::focusNode(Node *n, bool visible)
{
    if (focus_ == n) {
        if (n)
            n->focusVisible = visible;
        return;
    }
    if (focus_) {
        focus_->focused = false;
        fire(focus_, "onBlur");
    }
    focus_ = n;
    if (n) {
        n->focused = true;
        n->focusVisible = visible;
        fire(n, "onFocus");
    }
    update();
}

void SceneWidget::mousePressEvent(QMouseEvent *e)
{
    if (!root_ || e->button() != Qt::LeftButton)
        return;
    QWidget::setFocus();
    Node *target = hitTest(root_, e->position(), QPointF(0, 0));
    pressTarget_ = target;
    for (Node *p = target; p; p = p->parent)
        p->pressed = true;
    Node *f = target;
    while (f && !(f->flag("focusable") && !f->flag("disabled")) && f->type != "input")
        f = f->parent;
    focusNode(f, false);
    if (f && f->type == "input") {
        const double rel = e->position().x() - originOf(f).x() - f->rect.left() - insetsOf(f, "pad").l;
        const QFontMetricsF fm(fontFor(f));
        const QString v = f->str("value");
        int best = 0;
        double bestD = 1e9;
        for (int i = 0; i <= v.size(); ++i) {
            const double d = std::abs(fm.horizontalAdvance(v.left(i)) - rel);
            if (d < bestD) {
                bestD = d;
                best = i;
            }
        }
        f->caret = best;
    }
    fire(ancestorWith(target, "onDown"), "onDown");
    drag_ = ancestorWith(target, "onDrag");
    fireDrag(e->position());
    if (target && !ancestorWith(target, "onClick") && !drag_ && !(f && f->type == "input")) {
        for (Node *p = target; p; p = p->parent)
            if (p->flag("dragWindow")) {
                emit windowMoveRequested();
                break;
            }
    }
    update();
}

void SceneWidget::click(Node *n)
{
    if (Node *h = ancestorWith(n, "onClick"))
        fire(h, "onClick");
}

void SceneWidget::mouseReleaseEvent(QMouseEvent *e)
{
    if (!root_ || e->button() != Qt::LeftButton)
        return;
    Node *target = hitTest(root_, e->position(), QPointF(0, 0));
    Node *start = pressTarget_;
    for (Node *p = start; p; p = p->parent)
        p->pressed = false;
    pressTarget_ = nullptr;
    if (drag_) {
        fire(drag_, "onDragEnd");
        drag_ = nullptr;
    }
    fire(ancestorWith(target, "onUp"), "onUp");
    if (target && start) {
        Node *h = ancestorWith(start, "onClick");
        if (h) {
            bool inside = false;
            for (Node *p = target; p; p = p->parent)
                if (p == h)
                    inside = true;
            if (inside)
                fire(h, "onClick");
        }
    }
    update();
}

Node *SceneWidget::scrollableAt(Node *n) const
{
    for (Node *p = n; p; p = p->parent)
        if (p->str("overflow") == QLatin1String("scroll") && p->contentH > p->rect.height() + 1)
            return p;
    return nullptr;
}

void SceneWidget::wheelEvent(QWheelEvent *e)
{
    if (!root_)
        return;
    Node *target = hitTest(root_, e->position(), QPointF(0, 0));
    if (Node *s = scrollableAt(target)) {
        const double delta = e->pixelDelta().y() != 0 ? e->pixelDelta().y() : e->angleDelta().y() / 120.0 * 54.0;
        s->scrollY = std::clamp(s->scrollY - delta, 0.0, std::max(0.0, s->contentH - s->rect.height()));
        update();
    }
    e->accept();
}

void SceneWidget::collectFocusable(Node *n, QList<Node *> &out) const
{
    if (hiddenNode(n))
        return;
    if ((n->flag("focusable") || n->type == "input") && !n->flag("disabled"))
        out.append(n);
    for (Node *k : n->kids)
        collectFocusable(k, out);
}

void SceneWidget::moveFocus(bool forward)
{
    if (!root_)
        return;
    QList<Node *> list;
    collectFocusable(root_, list);
    if (list.isEmpty())
        return;
    int i = list.indexOf(focus_);
    if (i < 0)
        i = forward ? -1 : 0;
    i = (i + (forward ? 1 : -1) + list.size()) % list.size();
    focusNode(list[i], true);
    // Mantener visible el elemento enfocado dentro de su zona de scroll.
    Node *s = scrollableAt(list[i]);
    if (s) {
        double top = 0;
        for (Node *p = list[i]; p && p != s; p = p->parent)
            top += p->rect.top();
        const double bottom = top + list[i]->rect.height();
        if (top < s->scrollY)
            s->scrollY = std::max(0.0, top - 24);
        else if (bottom > s->scrollY + s->rect.height())
            s->scrollY = std::min(s->contentH - s->rect.height(), bottom - s->rect.height() + 24);
    }
}

bool SceneWidget::handleInputKey(Node *n, QKeyEvent *e)
{
    QString v = n->str("value");
    int &caret = n->caret;
    caret = std::clamp(caret, 0, int(v.size()));
    bool changed = false;
    switch (e->key()) {
    case Qt::Key_Left:
        caret = std::max(0, caret - 1);
        break;
    case Qt::Key_Right:
        caret = std::min(int(v.size()), caret + 1);
        break;
    case Qt::Key_Home:
        caret = 0;
        break;
    case Qt::Key_End:
        caret = int(v.size());
        break;
    case Qt::Key_Backspace:
        if (caret > 0) {
            v.remove(caret - 1, 1);
            --caret;
            changed = true;
        }
        break;
    case Qt::Key_Delete:
        if (caret < v.size()) {
            v.remove(caret, 1);
            changed = true;
        }
        break;
    default: {
        if ((e->modifiers() & (Qt::ControlModifier | Qt::AltModifier | Qt::MetaModifier)) || e->text().isEmpty() || e->text()[0].isNonCharacter()
            || e->text()[0].unicode() < 32)
            return false;
        v.insert(caret, e->text());
        caret += int(e->text().size());
        changed = true;
    }
    }
    if (changed) {
        n->props.insert("value", v);
        fire(n, "onChange", {{"value", v}});
    }
    update();
    return true;
}

static QString keyName(QKeyEvent *e)
{
    switch (e->key()) {
    case Qt::Key_Left: return "ArrowLeft";
    case Qt::Key_Right: return "ArrowRight";
    case Qt::Key_Up: return "ArrowUp";
    case Qt::Key_Down: return "ArrowDown";
    case Qt::Key_Escape: return "Escape";
    case Qt::Key_Return:
    case Qt::Key_Enter: return "Enter";
    case Qt::Key_Home: return "Home";
    case Qt::Key_End: return "End";
    case Qt::Key_PageUp: return "PageUp";
    case Qt::Key_PageDown: return "PageDown";
    case Qt::Key_Delete: return "Delete";
    case Qt::Key_Backspace: return "Backspace";
    case Qt::Key_Space: return " ";
    case Qt::Key_Tab: return "Tab";
    case Qt::Key_Shift:
    case Qt::Key_Control:
    case Qt::Key_Alt:
    case Qt::Key_Meta:
    case Qt::Key_AltGr:
    case Qt::Key_CapsLock: return {};
    default: break;
    }
    const int k = e->key();
    if (k > Qt::Key_Space && k <= Qt::Key_AsciiTilde)
        return QString(QChar(k)).toUpper();
    return QKeySequence(k).toString();
}

void SceneWidget::keyPressEvent(QKeyEvent *e)
{
    if (e->key() == Qt::Key_Tab || e->key() == Qt::Key_Backtab) {
        moveFocus(e->key() == Qt::Key_Tab && !(e->modifiers() & Qt::ShiftModifier));
        e->accept();
        return;
    }
    if (focus_ && focus_->type == "input" && handleInputKey(focus_, e)) {
        e->accept();
        return;
    }
    if ((e->key() == Qt::Key_Return || e->key() == Qt::Key_Enter || e->key() == Qt::Key_Space) && focus_ && focus_->handles("onClick")
        && !focus_->flag("disabled")) {
        fire(focus_, "onClick");
        e->accept();
        return;
    }
    QVariantMap ev{{"key", keyName(e)}, {"ctrl", bool(e->modifiers() & Qt::ControlModifier)}, {"alt", bool(e->modifiers() & Qt::AltModifier)},
                   {"shift", bool(e->modifiers() & Qt::ShiftModifier)}, {"meta", bool(e->modifiers() & Qt::MetaModifier)}};
    for (Node *p = focus_ ? focus_ : root_; p; p = p->parent) {
        if (p->handles("onKey") && fire(p, "onKey", ev)) {
            e->accept();
            return;
        }
    }
    QWidget::keyPressEvent(e);
}
