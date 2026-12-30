#include "AvatarProvider.h"

#include <QPainter>
#include <QPainterPath>
#include <QUrl>

AvatarProvider::AvatarProvider()
    : QQuickImageProvider(QQuickImageProvider::Image)
{
}

QImage AvatarProvider::requestImage(const QString &id, QSize *size, const QSize &requestedSize)
{
    const QString path = QUrl::fromPercentEncoding(id.toUtf8());
    const int side = requestedSize.isValid() && requestedSize.width() > 0 ? requestedSize.width() : 144;
    QImage source(path);
    QImage out(side, side, QImage::Format_ARGB32_Premultiplied);
    out.fill(Qt::transparent);
    if (!source.isNull()) {
        const QImage scaled = source.scaled(side, side, Qt::KeepAspectRatioByExpanding, Qt::SmoothTransformation);
        QPainter p(&out);
        p.setRenderHint(QPainter::Antialiasing);
        QPainterPath circle;
        circle.addEllipse(0, 0, side, side);
        p.setClipPath(circle);
        p.drawImage((side - scaled.width()) / 2, (side - scaled.height()) / 2, scaled);
    }
    if (size)
        *size = out.size();
    return source.isNull() ? QImage() : out;
}
