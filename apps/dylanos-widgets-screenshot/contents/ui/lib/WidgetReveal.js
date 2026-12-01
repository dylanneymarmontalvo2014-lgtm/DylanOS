.pragma library

function horizontalOffset(itemX, itemWidth, viewportWidth) {
    if (!isFinite(itemX) || !isFinite(itemWidth) || !isFinite(viewportWidth)
            || itemWidth <= 0 || viewportWidth <= 0) {
        return 0;
    }
    const itemCenter = itemX + itemWidth / 2;
    if (itemCenter < viewportWidth / 2) {
        return -(itemX + itemWidth);
    }
    return viewportWidth - itemX;
}
