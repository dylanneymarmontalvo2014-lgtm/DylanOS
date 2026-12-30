#ifndef AVATARPROVIDER_H
#define AVATARPROVIDER_H

#include <QQuickImageProvider>

// Proveedor "image://avatar/<ruta codificada>": devuelve la foto recortada en
// círculo. Se hace con QPainter y no con un shader para que funcione igual con
// el renderizado por software (máquinas virtuales y GPU sin aceleración).
class AvatarProvider : public QQuickImageProvider
{
public:
    AvatarProvider();
    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;
};

#endif
