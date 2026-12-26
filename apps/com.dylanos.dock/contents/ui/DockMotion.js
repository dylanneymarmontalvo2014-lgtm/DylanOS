.pragma library

// Campana cosenoidal con derivada nula en los dos extremos.
function influence(pointerX, centerX, pitch, magnification) {
    if (!isFinite(pointerX) || !isFinite(centerX) || !isFinite(pitch) || pitch <= 0)
        return 0
    var proximity = Math.max(0, 1 - Math.abs(pointerX - centerX) / (pitch * 1.5))
    return Math.max(0, Math.min(1, magnification)) * (0.5 - 0.5 * Math.cos(Math.PI * proximity))
}

// La reserva evita que dos iconos magnificados invadan sus áreas de clic.
// Con radio 1.5, en el punto medio cada vecino alcanza 75% del incremento.
function slotWidth(baseSize, hoverSize) {
    return Math.ceil(baseSize + Math.max(0, hoverSize - baseSize) * 0.8 + 6)
}
