#pragma once

#include "node.h"

#include <QElapsedTimer>
#include <QHash>
#include <QPixmap>
#include <QTimer>
#include <QWidget>
#include <functional>
#include <memory>

// Ventana que maqueta (flexbox), pinta (QPainter) y atiende eventos del árbol
// de nodos que React produce. No hay motor web: todo es Qt nativo.
class SceneWidget : public QWidget
{
    Q_OBJECT
public:
    using Dispatch = std::function<bool(int id, const QString &name, const QVariantMap &event)>;

    explicit SceneWidget(QWidget *parent = nullptr);

    void setDispatch(Dispatch d) { dispatch_ = std::move(d); }

    void create(int id, const QString &type, const QVariantMap &props, const QStringList &handlers);
    void setProps(int id, const QVariantMap &props, const QStringList &handlers);
    void append(int parent, int child);
    void insertBefore(int parent, int child, int before);
    void remove(int parent, int child);
    void destroyNode(int id);
    void setRoot(int id);
    void commit();

    qint64 now() const { return clock_.elapsed(); }
    QSize sceneSize() const { return size(); }
    // Tamaño que pide el árbol para un ancho dado (ventanas que se ajustan al contenido).
    QSizeF preferredSize(double width);

signals:
    void windowMoveRequested();

protected:
    void paintEvent(QPaintEvent *) override;
    void resizeEvent(QResizeEvent *) override;
    void mouseMoveEvent(QMouseEvent *) override;
    void mousePressEvent(QMouseEvent *) override;
    void mouseReleaseEvent(QMouseEvent *) override;
    void leaveEvent(QEvent *) override;
    void wheelEvent(QWheelEvent *) override;
    void keyPressEvent(QKeyEvent *) override;
    bool focusNextPrevChild(bool) override { return false; }

private:
    Node *node(int id) const { return nodes_.value(id).get(); }
    void relayout();
    void tick();
    void startTween(Node *n, const QString &key, const QVariant &from, const QVariant &to);
    void startMountAnimation(Node *n);

    // maquetación
    QSizeF measure(Node *n, double maxW);
    void arrange(Node *n, double w, double h);
    QSizeF layoutChildren(Node *n, double innerW, double innerH, bool commit);
    void ensureText(Node *n, double wrapWidth);
    QFont fontFor(const Node *n) const;
    QPixmap pixmapFor(const Node *n, QSizeF size) const;

    // pintado
    void paintNode(QPainter &p, Node *n, QPointF origin, double opacity, bool &animating);
    void paintShadow(QPainter &p, const QRectF &r, double radius, const Node *n);
    void paintText(QPainter &p, Node *n, const QRectF &box);
    void paintInput(QPainter &p, Node *n, const QRectF &box);
    void paintIcon(QPainter &p, Node *n, const QRectF &box);

    // eventos
    Node *hitTest(Node *n, QPointF pos, QPointF origin, QPointF *outOrigin = nullptr) const;
    QPointF originOf(const Node *n) const;
    Node *ancestorWith(Node *n, const QString &handler) const;
    void setHover(Node *target);
    void focusNode(Node *n, bool visible);
    void moveFocus(bool forward);
    void collectFocusable(Node *n, QList<Node *> &out) const;
    bool fire(Node *n, const QString &name, const QVariantMap &ev = {});
    bool handleInputKey(Node *n, QKeyEvent *e);
    void click(Node *n);
    Node *scrollableAt(Node *n) const;
    void fireDrag(QPointF pos);

    QHash<int, std::shared_ptr<Node>> nodes_;
    Node *root_ = nullptr;
    Node *hover_ = nullptr;
    Node *pressTarget_ = nullptr;
    Node *drag_ = nullptr;
    Node *focus_ = nullptr;
    Dispatch dispatch_;
    QElapsedTimer clock_;
    QTimer animTimer_;
    QTimer commitTimer_;
    bool dirtyLayout_ = true;
    mutable QHash<QString, QPixmap> pixmaps_;
    QHash<QString, QPainterPath> paths_;
};
