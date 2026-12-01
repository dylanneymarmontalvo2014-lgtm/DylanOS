/*
    DylanOS — Efecto KWin de revelación escalonada del escritorio.

    Secuencia coordinada tanto al cerrar el splash de bienvenida tras el login
    como al despertar la pantalla (tapa de laptop, encendido de monitor, DPMS o
    desbloqueo):
      1. Primero aparece el fondo de pantalla del escritorio.
      2. A continuación aparecen simultáneamente la barra de tareas inferior
         (de abajo a arriba) y el dock superior (de arriba a abajo).
      3. Los widgets del escritorio se revelan instantes después mediante
         RevealBridge, seguidos por cualquier ventana abierta no fullscreen.
*/
/*global effect, effects, animate, cancel, animationTime, Effect, QEasingCurve */

"use strict";

var dylanosDesktopReveal = {
    lastTriggerMs: 0,
    debounceMs: 700,

    isSplashWindow: function (window) {
        if (!window || !window.windowClass) {
            return false;
        }
        return window.windowClass.toString().toLowerCase().indexOf("ksplashqml") !== -1;
    },

    classifyDockPanel: function (window) {
        if (!window || !window.dock || !window.visible || !window.screen) {
            return "";
        }
        var screenGeo = window.screen.geometry;
        var rect = window.geometry;
        if (!screenGeo || !rect || screenGeo.height <= 0 || screenGeo.width <= 0) {
            return "";
        }
        if (rect.y <= screenGeo.y + 12 && rect.height < screenGeo.height * 0.35 && rect.width >= screenGeo.width * 0.4) {
            return "top";
        }
        if (rect.y + rect.height >= screenGeo.y + screenGeo.height - 12 && rect.height < screenGeo.height * 0.5 && rect.width >= screenGeo.width * 0.3) {
            return "bottom";
        }
        return "other";
    },

    isWorkspaceWindow: function (window) {
        if (!window || !window.visible || window.minimized) {
            return false;
        }
        if (window.desktopWindow || window.dock || window.lockScreen || window.popupWindow || window.outline) {
            return false;
        }
        if (dylanosDesktopReveal.isSplashWindow(window)) {
            return false;
        }
        return Boolean(window.normalWindow || window.dialog);
    },

    hasFullscreenBlocker: function (stackingOrder) {
        if (effects.hasActiveFullScreenEffect) {
            return true;
        }
        for (var i = 0; i < stackingOrder.length; ++i) {
            var w = stackingOrder[i];
            if (w.visible && !w.minimized && w.fullScreen && !w.desktopWindow && !w.dock) {
                return true;
            }
        }
        return false;
    },

    cancelExisting: function (window) {
        if (!window || !window.dylanosRevealAnims) {
            return;
        }
        for (var i = 0; i < window.dylanosRevealAnims.length; ++i) {
            cancel(window.dylanosRevealAnims[i]);
        }
        window.dylanosRevealAnims = [];
    },

    trackAnim: function (window, animId) {
        if (!window.dylanosRevealAnims) {
            window.dylanosRevealAnims = [];
        }
        if (animId !== undefined && animId !== null) {
            window.dylanosRevealAnims.push(animId);
        }
    },

    playDesktopReveal: function () {
        var stackingOrder = effects.stackingOrder;
        if (!stackingOrder || dylanosDesktopReveal.hasFullscreenBlocker(stackingOrder)) {
            return;
        }

        var now = Date.now();
        if (now - dylanosDesktopReveal.lastTriggerMs < dylanosDesktopReveal.debounceMs) {
            return;
        }
        dylanosDesktopReveal.lastTriggerMs = now;

        // Si el usuario desactivó animaciones en el sistema (animationTime(1) === 0),
        // degradamos a un fundido breve sin desplazamientos.
        var reducedMotion = animationTime(100) === 0;
        var desktopOpacityMs = reducedMotion ? 140 : 280;
        var desktopScaleMs = reducedMotion ? 140 : 360;
        var panelDelayMs = reducedMotion ? 60 : 120;
        var panelDurationMs = reducedMotion ? 150 : 340;
        var windowDelayMs = reducedMotion ? 110 : 220;
        var windowDurationMs = reducedMotion ? 140 : 260;

        for (var i = 0; i < stackingOrder.length; ++i) {
            var w = stackingOrder[i];
            if (!w.visible) {
                continue;
            }
            if (w.desktopWindow) {
                dylanosDesktopReveal.cancelExisting(w);
                var desktopAnims = [{
                    type: Effect.Opacity,
                    curve: QEasingCurve.OutCubic,
                    duration: desktopOpacityMs,
                    from: 0.0,
                    to: 1.0
                }];
                if (!reducedMotion) {
                    desktopAnims.push({
                        type: Effect.Scale,
                        curve: QEasingCurve.OutCubic,
                        duration: desktopScaleMs,
                        from: 1.022,
                        to: 1.0
                    });
                }
                dylanosDesktopReveal.trackAnim(w, animate({
                    window: w,
                    animations: desktopAnims
                }));
                continue;
            }

            if (w.dock) {
                var side = dylanosDesktopReveal.classifyDockPanel(w);
                if (!side) {
                    continue;
                }
                dylanosDesktopReveal.cancelExisting(w);
                var dy = 0;
                if (!reducedMotion) {
                    if (side === "top") {
                        dy = -Math.max(36, Math.round(w.geometry.height + 16));
                    } else if (side === "bottom") {
                        dy = Math.max(48, Math.round(w.geometry.height + 24));
                    }
                }
                var holdAnims = [{
                    type: Effect.Opacity,
                    duration: panelDelayMs,
                    from: 0.0,
                    to: 0.0
                }];
                var slideAnims = [{
                    type: Effect.Opacity,
                    curve: QEasingCurve.OutCubic,
                    duration: panelDurationMs,
                    delay: panelDelayMs,
                    from: 0.0,
                    to: 1.0
                }];
                if (dy !== 0) {
                    holdAnims.push({
                        type: Effect.Translation,
                        duration: panelDelayMs,
                        from: { value1: 0.0, value2: dy },
                        to: { value1: 0.0, value2: dy }
                    });
                    slideAnims.push({
                        type: Effect.Translation,
                        curve: QEasingCurve.OutCubic,
                        duration: panelDurationMs,
                        delay: panelDelayMs,
                        from: { value1: 0.0, value2: dy },
                        to: { value1: 0.0, value2: 0.0 }
                    });
                }
                dylanosDesktopReveal.trackAnim(w, animate({ window: w, animations: holdAnims }));
                dylanosDesktopReveal.trackAnim(w, animate({ window: w, animations: slideAnims }));
                continue;
            }

            if (dylanosDesktopReveal.isWorkspaceWindow(w)) {
                dylanosDesktopReveal.cancelExisting(w);
                dylanosDesktopReveal.trackAnim(w, animate({
                    window: w,
                    animations: [{
                        type: Effect.Opacity,
                        duration: windowDelayMs,
                        from: 0.0,
                        to: 0.0
                    }, {
                        type: Effect.Opacity,
                        curve: QEasingCurve.OutCubic,
                        duration: windowDurationMs,
                        delay: windowDelayMs,
                        from: 0.0,
                        to: 1.0
                    }]
                }));
            }
        }
    },

    onWindowClosed: function (window) {
        if (dylanosDesktopReveal.isSplashWindow(window)) {
            dylanosDesktopReveal.playDesktopReveal();
        }
    },

    onScreenLockingChanged: function (locked) {
        if (locked === false) {
            dylanosDesktopReveal.playDesktopReveal();
        }
    },

    onConfigChanged: function () {
        dylanosDesktopReveal.playDesktopReveal();
    },

    init: function () {
        effects.windowClosed.connect(dylanosDesktopReveal.onWindowClosed);
        if (effects.screenLockingChanged) {
            effects.screenLockingChanged.connect(dylanosDesktopReveal.onScreenLockingChanged);
        }
        effect.configChanged.connect(dylanosDesktopReveal.onConfigChanged);
    }
};

dylanosDesktopReveal.init();
