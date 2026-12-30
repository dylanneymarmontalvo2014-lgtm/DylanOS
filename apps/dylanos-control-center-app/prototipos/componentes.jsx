const { useState, useRef, useCallback } = React;

function Deslizador({ valor, onCambio, etiqueta }) {
  const ref = useRef(null);
  const mover = useCallback((e) => {
    const r = ref.current.getBoundingClientRect();
    const v = Math.round(Math.min(1, Math.max(0, (e.clientX - r.left) / r.width)) * 100);
    onCambio(v);
  }, [onCambio]);
  const bajar = (e) => {
    e.currentTarget.setPointerCapture(e.pointerId);
    mover(e);
  };
  const tecla = (e) => {
    if (e.key === "ArrowRight" || e.key === "ArrowUp") onCambio(Math.min(100, valor + 5));
    if (e.key === "ArrowLeft" || e.key === "ArrowDown") onCambio(Math.max(0, valor - 5));
  };
  return (
    <div
      className="deslizador" ref={ref} role="slider" tabIndex={0}
      aria-label={etiqueta} aria-valuemin={0} aria-valuemax={100} aria-valuenow={valor}
      onPointerDown={bajar}
      onPointerMove={(e) => e.buttons === 1 && mover(e)}
      onKeyDown={tecla}
    >
      <div className="pista" />
      <div className="relleno" style={{ width: `${valor}%` }} />
      <div className="perilla" style={{ left: `${valor}%` }} />
    </div>
  );
}

function Circulo({ icono, activo, onClick, etiqueta, tam = 50, mostrarEtiqueta = false }) {
  return (
    <div>
      <button className={`circulo ${activo ? "activo" : ""}`} onClick={onClick} aria-pressed={!!activo} aria-label={etiqueta} title={etiqueta}>
        <Icono nombre={icono} tam={tam} grosor={1.9} />
      </button>
      {mostrarEtiqueta && <div className="etiqueta-circulo">{etiqueta}</div>}
    </div>
  );
}

function Interruptor({ on, onClick, etiqueta }) {
  return <button className={`interruptor ${on ? "on" : ""}`} onClick={onClick} role="switch" aria-checked={on} aria-label={etiqueta} />;
}

function Hoja({ titulo, onVolver, accion, children, pie }) {
  return (
    <div className="hoja" role="dialog" aria-label={titulo}>
      <div className="hoja-cabecera">
        <button className="boton-mini" onClick={onVolver} aria-label="Volver" style={{ width: 54, height: 54 }}>
          <Icono nombre="atras" tam={28} />
        </button>
        <div className="titulo">{titulo}</div>
        {accion}
      </div>
      {children}
      {pie && <div className="pie-hoja">{pie}</div>}
    </div>
  );
}

function Senal({ nivel }) {
  return (
    <svg width="26" height="20" viewBox="0 0 26 20" aria-hidden="true">
      {[0, 1, 2, 3].map((i) => (
        <rect key={i} x={i * 7} y={14 - i * 4.5} width="4.5" height={6 + i * 4.5} rx="1.5"
          fill={i < nivel ? "#fff" : "rgba(255,255,255,.22)"} />
      ))}
    </svg>
  );
}

function HojaWifi({ e, set, avisar, volver }) {
  const conectar = (ssid) => {
    set((s) => ({ ...s, wifi: { ...s.wifi, red: ssid, redes: s.wifi.redes.map((r) => ({ ...r, conectada: r.ssid === ssid })) } }));
    avisar(`nmcli device wifi connect "${ssid}"`);
  };
  return (
    <Hoja titulo="Wi-Fi" onVolver={volver}
      accion={<Interruptor on={e.wifi.activo} etiqueta="Wi-Fi" onClick={() => {
        set((s) => ({ ...s, wifi: { ...s.wifi, activo: !s.wifi.activo } }));
        avisar(`nmcli radio wifi ${e.wifi.activo ? "off" : "on"}`);
      }} />}
      pie={<button className="enlace" onClick={() => avisar("dylanos-configuration --page network")}>Configuración de red…</button>}>
      {e.wifi.activo ? (
        <div className="lista">
          <div className="etiqueta-seccion">Redes disponibles</div>
          {e.wifi.redes.map((r) => (
            <button key={r.ssid} className={`item ${r.conectada ? "sel" : ""}`} onClick={() => conectar(r.ssid)}>
              <span className="icono-item"><Senal nivel={r.senal} /></span>
              <span className="nombre">{r.ssid}<span className="detalle">{r.conectada ? "Conectada" : r.segura ? "WPA2/WPA3" : "Abierta"}</span></span>
              {r.segura && <Icono nombre="candado" tam={18} style={{ opacity: .6 }} />}
              {r.conectada && <Icono nombre="check" tam={22} />}
            </button>
          ))}
        </div>
      ) : <div className="sub" style={{ textAlign: "center", marginTop: 40 }}>Wi-Fi desactivado</div>}
    </Hoja>
  );
}

function HojaBluetooth({ e, set, avisar, volver }) {
  const iconoDe = { audio: "auriculares", teclado: "teclado", mando: "mando" };
  return (
    <Hoja titulo="Bluetooth" onVolver={volver}
      accion={<Interruptor on={e.bluetooth.activo} etiqueta="Bluetooth" onClick={() => {
        set((s) => ({ ...s, bluetooth: { ...s.bluetooth, activo: !s.bluetooth.activo } }));
        avisar(`bluetoothctl power ${e.bluetooth.activo ? "off" : "on"}`);
      }} />}
      pie={<button className="enlace" onClick={() => avisar("dylanos-configuration --page bluetooth")}>Configuración de Bluetooth…</button>}>
      <div className="lista">
        <div className="etiqueta-seccion">Dispositivos</div>
        {e.bluetooth.dispositivos.map((d, i) => (
          <button key={d.nombre} className={`item ${d.conectado ? "sel" : ""}`} onClick={() => {
            set((s) => ({ ...s, bluetooth: { ...s.bluetooth, dispositivos: s.bluetooth.dispositivos.map((x, j) => j === i ? { ...x, conectado: !x.conectado } : x) } }));
            avisar(`bluetoothctl ${d.conectado ? "disconnect" : "connect"} XX:XX:XX:XX:XX:${String(10 + i)}`);
          }}>
            <span className="icono-item"><Icono nombre={iconoDe[d.tipo]} tam={22} /></span>
            <span className="nombre">{d.nombre}<span className="detalle">{d.conectado ? `Conectado${d.bateria ? ` · ${d.bateria} %` : ""}` : "No conectado"}</span></span>
          </button>
        ))}
      </div>
    </Hoja>
  );
}

function HojaConcentracion({ e, set, avisar, volver }) {
  const iconos = { nomolestar: "luna", trabajo: "monitor", gaming: "mando", dormir: "campana" };
  const elegir = (id) => {
    const nuevo = e.concentracion.activo === id ? "ninguno" : id;
    set((s) => ({ ...s, concentracion: { ...s.concentracion, activo: nuevo } }));
    avisar(nuevo === "ninguno" ? "qdbus org.freedesktop.Notifications … UnInhibit" : `dylanos-configuration --focus ${nuevo} --headless`);
  };
  return (
    <Hoja titulo="Concentración" onVolver={volver}
      pie={<button className="enlace" onClick={() => avisar("dylanos-configuration --page notifications")}>Notificaciones…</button>}>
      <div className="lista">
        {e.concentracion.modos.map((m) => (
          <button key={m.id} className={`item ${e.concentracion.activo === m.id ? "sel" : ""}`} onClick={() => elegir(m.id)}>
            <span className="icono-item"><Icono nombre={iconos[m.id]} tam={22} /></span>
            <span className="nombre">{m.nombre}<span className="detalle">{m.detalle}</span></span>
            {e.concentracion.activo === m.id && <Icono nombre="check" tam={22} />}
          </button>
        ))}
      </div>
    </Hoja>
  );
}

function HojaSalida({ e, set, avisar, volver }) {
  return (
    <Hoja titulo="Salida de audio" onVolver={volver}
      pie={<button className="enlace" onClick={() => avisar("dylanos-configuration --page sound")}>Configuración de sonido…</button>}>
      <div className="lista">
        <div className="etiqueta-seccion">PipeWire</div>
        {e.salidas.map((s) => (
          <button key={s.id} className={`item ${e.salidaActiva === s.id ? "sel" : ""}`} onClick={() => {
            set((x) => ({ ...x, salidaActiva: s.id }));
            avisar(`pactl set-default-sink ${s.id}`);
          }}>
            <span className="icono-item"><Icono nombre={s.tipo} tam={22} /></span>
            <span className="nombre">{s.nombre}</span>
            {e.salidaActiva === s.id && <Icono nombre="check" tam={22} />}
          </button>
        ))}
        <div className="etiqueta-seccion">Micrófono</div>
        <div className="tarjeta deslizador-tarjeta" style={{ padding: "14px 20px" }}>
          <div className="deslizador-fila">
            <Icono nombre="microfono" tam={26} />
            <Deslizador valor={e.microfono} etiqueta="Micrófono" onCambio={(v) => set((x) => ({ ...x, microfono: v }))} />
            <span style={{ width: 44, textAlign: "right", color: "var(--gris-texto)" }}>{e.microfono} %</span>
          </div>
        </div>
      </div>
    </Hoja>
  );
}

function Musica({ e, set, avisar, compacta }) {
  const m = e.musica;
  const alternar = () => {
    set((s) => ({ ...s, musica: { ...s.musica, reproduciendo: !s.musica.reproduciendo } }));
    avisar("playerctl play-pause");
  };
  return (
    <div className="tarjeta musica" style={compacta ? { padding: "16px 18px" } : null}>
      <div className="musica-cabecera">
        <div className="caratula" style={compacta ? { width: 70, height: 70, borderRadius: 14 } : null} />
        <div style={{ minWidth: 0, flex: 1 }}>
          <div className="titulo">{m.titulo}</div>
          <div className="sub">{m.artista}</div>
        </div>
        {compacta && (
          <div className="controles" style={{ marginTop: 0, gap: 4 }}>
            <button onClick={() => avisar("playerctl previous")} aria-label="Anterior"><Icono nombre="anterior" tam={24} /></button>
            <button onClick={alternar} aria-label={m.reproduciendo ? "Pausar" : "Reproducir"}><Icono nombre={m.reproduciendo ? "pausa" : "play"} tam={30} /></button>
            <button onClick={() => avisar("playerctl next")} aria-label="Siguiente"><Icono nombre="siguiente" tam={24} /></button>
          </div>
        )}
      </div>
      {!compacta && (
        <div className="controles">
          <button onClick={() => avisar("playerctl previous")} aria-label="Anterior"><Icono nombre="anterior" tam={34} /></button>
          <button onClick={alternar} aria-label={m.reproduciendo ? "Pausar" : "Reproducir"}><Icono nombre={m.reproduciendo ? "pausa" : "play"} tam={46} /></button>
          <button onClick={() => avisar("playerctl next")} aria-label="Siguiente"><Icono nombre="siguiente" tam={34} /></button>
        </div>
      )}
    </div>
  );
}

function TarjetaDeslizador({ titulo, icono, valor, onCambio, izquierda, derecha, extra }) {
  return (
    <div className="tarjeta deslizador-tarjeta">
      <div className="deslizador-cabecera"><Icono nombre={icono} tam={36} grosor={1.8} />{titulo}</div>
      <div className="deslizador-fila">
        <Icono nombre={izquierda} tam={30} grosor={1.8} />
        <Deslizador valor={valor} onCambio={onCambio} etiqueta={titulo} />
        <Icono nombre={derecha} tam={36} grosor={1.8} />
        {extra}
      </div>
    </div>
  );
}

Object.assign(window, { Deslizador, Circulo, Interruptor, Hoja, HojaWifi, HojaBluetooth, HojaConcentracion, HojaSalida, Musica, TarjetaDeslizador });
