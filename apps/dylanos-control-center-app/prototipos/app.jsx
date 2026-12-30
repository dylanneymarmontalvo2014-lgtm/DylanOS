// Tres prototipos del Centro de Control Crimson sobre los mismos datos simulados.
// Cada acción muestra el comando real de Linux/DylanOS que ejecutaría el plasmoid.

function usarHojas() {
  const [hoja, setHoja] = React.useState(null);
  return [hoja, setHoja, () => setHoja(null)];
}

function renderHoja(hoja, props) {
  if (hoja === "wifi") return <HojaWifi {...props} />;
  if (hoja === "bluetooth") return <HojaBluetooth {...props} />;
  if (hoja === "foco") return <HojaConcentracion {...props} />;
  if (hoja === "salida") return <HojaSalida {...props} />;
  return null;
}

function nombreFoco(e) {
  const m = e.concentracion.modos.find((x) => x.id === e.concentracion.activo);
  return m ? m.nombre : "Concentración";
}

/* ─── A · Referencia: la composición de la imagen con funciones Linux ─── */
function PanelReferencia({ e, set, avisar }) {
  const [hoja, setHoja, volver] = usarHojas();
  const alternar = (clave, comando) => {
    set((s) => ({ ...s, [clave]: !s[clave] }));
    avisar(comando(!e[clave]));
  };
  const focoActivo = e.concentracion.activo !== "ninguno";
  return (
    <div className="panel" style={{ width: 708 }}>
      <div style={{ display: "grid", gridTemplateColumns: "302px minmax(0, 1fr)", gap: 22 }}>
        <div style={{ display: "flex", flexDirection: "column", gap: 26 }}>
        <button className="tarjeta wifi" onClick={() => setHoja("wifi")}>
          <span className={`circulo burbuja ${e.wifi.activo ? "activo" : ""}`}
            onClick={(ev) => { ev.stopPropagation(); set((s) => ({ ...s, wifi: { ...s.wifi, activo: !s.wifi.activo } })); avisar(`nmcli radio wifi ${e.wifi.activo ? "off" : "on"}`); }}>
            <Icono nombre={e.wifi.activo ? "wifi" : "wifiOff"} tam={44} grosor={2.4} />
          </span>
          <span className="wifi-texto">
            <div className="titulo">Wi-Fi</div>
            <div className="sub">{e.wifi.activo ? e.wifi.red : "Desactivado"}</div>
          </span>
          <Icono nombre="chevron" tam={26} className="flecha" />
        </button>

        <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: "26px 30px", padding: "4px 18px 0" }}>
          <Circulo icono="bluetooth" etiqueta="Bluetooth" activo={e.bluetooth.activo}
            onClick={() => setHoja("bluetooth")} />
          <Circulo icono="kdeconnect" etiqueta="KDE Connect" activo={e.kdeconnect}
            onClick={() => alternar("kdeconnect", (v) => v ? "kdeconnect-cli --refresh" : "kdeconnect-cli --unpair")} />
          <Circulo icono="mosaico" etiqueta="Mosaico de ventanas" activo={e.mosaico}
            onClick={() => alternar("mosaico", (v) => `qdbus org.kde.KWin /KWin reconfigure  # mosaico ${v ? "on" : "off"}`)} />
          <Circulo icono="proyectar" etiqueta="Proyectar pantalla" activo={e.proyectar}
            onClick={() => alternar("proyectar", () => "kcmshell6 kcm_kscreen")} />
        </div>

        </div>
        <div style={{ display: "flex", flexDirection: "column", gap: 30, minWidth: 0 }}>
          <Musica e={e} set={set} avisar={avisar} />
        <button className={`tarjeta foco ${focoActivo ? "pildora-roja" : ""}`} onClick={() => setHoja("foco")}>
          <Icono nombre="luna" tam={52} />
          <span className="titulo">{nombreFoco(e)}</span>
          <Icono nombre="chevron" tam={28} />
        </button>
        </div>
      </div>

      <div className="rejilla" style={{ marginTop: 22 }}>
        <TarjetaDeslizador titulo="Pantalla" icono="sol" izquierda="solPeq" derecha="sol" valor={e.brillo}
          onCambio={(v) => { set((s) => ({ ...s, brillo: v })); avisar(`qdbus org.kde.Solid.PowerManagement … setBrightness ${v}`); }} />
        <TarjetaDeslizador titulo="Sonido" icono="altavoz" izquierda="altavozBajo" derecha="altavoz" valor={e.volumen}
          onCambio={(v) => { set((s) => ({ ...s, volumen: v })); avisar(`pactl set-sink-volume @DEFAULT_SINK@ ${v}%`); }}
          extra={<button className="boton-mini" aria-label="Salida de audio" onClick={() => setHoja("salida")}><Icono nombre="salida" tam={34} /></button>} />

        <div className="fila-accesos" style={{ marginTop: 14 }}>
          <Circulo icono="contraste" etiqueta="Modo oscuro" tam={54} activo={e.modoOscuro}
            onClick={() => alternar("modoOscuro", (v) => `plasma-apply-colorscheme ${v ? "DylanOSDark" : "DylanOSLight"}`)} />
          <Circulo icono="calculadora" etiqueta="Calculadora" tam={50} onClick={() => avisar("calculator")} />
          <Circulo icono="temporizador" etiqueta="Pomodoro" tam={50} onClick={() => avisar("plasmawindowed com.dylanos.widgets.pomodoro")} />
          <Circulo icono="captura" etiqueta="Captura de pantalla" tam={50} onClick={() => avisar("spectacle --region")} />
        </div>

        <button className="tarjeta ajustes" onClick={() => avisar("dylanos-configuration")}>
          <Icono nombre="engranaje" tam={34} grosor={2} />Configuración rápida<Icono nombre="chevron" tam={26} className="flecha" />
        </button>
      </div>

      {renderHoja(hoja, { e, set, avisar, volver })}
    </div>
  );
}

/* ─── B · Gaming: mismo lenguaje, centrado en perfiles de DylanOS Configuration ─── */
function PanelGaming({ e, set, avisar }) {
  const [hoja, setHoja, volver] = usarHojas();
  const g = e.gaming;
  const iconosPerfil = { balanced: "contraste", performance: "rayo", competitive: "mando", streaming: "proyectar", emulation: "monitor" };
  const metricas = [
    { nombre: "CPU", valor: g.cpu, unidad: "%" },
    { nombre: "GPU", valor: g.gpu, unidad: "%" },
    { nombre: "Temp", valor: g.temp, unidad: "°C", pct: g.temp },
    { nombre: "FPS", valor: g.fps, unidad: "", pct: Math.min(100, g.fps / 1.65) },
  ];
  return (
    <div className="panel" style={{ width: 708 }}>
      <div className="rejilla">
        <div style={{ display: "flex", alignItems: "center", gap: 16, padding: "0 8px" }}>
          <Icono nombre="mando" tam={40} />
          <div style={{ flex: 1 }}>
            <div className="titulo">Modo Gaming</div>
            <div className="sub" style={{ fontSize: 16 }}>Perfil {g.perfiles.find((p) => p.id === g.perfil).nombre} · GameMode {g.gamemode ? "activo" : "inactivo"}</div>
          </div>
          <Interruptor on={g.gamemode} etiqueta="GameMode" onClick={() => {
            set((s) => ({ ...s, gaming: { ...s.gaming, gamemode: !s.gaming.gamemode } }));
            avisar(g.gamemode ? "gamemoded -r  # liberar" : "gamemoded -r  # solicitar");
          }} />
        </div>

        <div className="perfiles">
          {g.perfiles.map((p) => (
            <button key={p.id} className={`tarjeta perfil ${g.perfil === p.id ? "activo" : ""}`} onClick={() => {
              set((s) => ({ ...s, gaming: { ...s.gaming, perfil: p.id } }));
              avisar(`dylanos-configuration --gaming-profile ${p.id} --headless`);
            }}>
              <Icono nombre={iconosPerfil[p.id]} tam={30} />{p.nombre}
            </button>
          ))}
        </div>

        <div className="metricas">
          {metricas.map((m) => (
            <div key={m.nombre} className="tarjeta metrica">
              <div className="valor">{m.valor}<small>{m.unidad}</small></div>
              <div className="nombre-metrica">{m.nombre}</div>
              <div className="barra-metrica"><div style={{ width: `${m.pct ?? m.valor}%` }} /></div>
            </div>
          ))}
        </div>

        <div style={{ display: "grid", gridTemplateColumns: "minmax(0, 1.5fr) minmax(0, 1fr)", gap: 22 }}>
          <Musica e={e} set={set} avisar={avisar} compacta />
          <button className={`tarjeta foco ${e.concentracion.activo !== "ninguno" ? "pildora-roja" : ""}`} onClick={() => setHoja("foco")}
            style={{ height: "auto", padding: "0 22px", gap: 14 }}>
            <Icono nombre="luna" tam={40} />
            <span className="titulo" style={{ fontSize: 21 }}>{nombreFoco(e)}</span>
            <Icono nombre="chevron" tam={24} />
          </button>
        </div>

        <TarjetaDeslizador titulo="Sonido" icono="altavoz" izquierda="altavozBajo" derecha="altavoz" valor={e.volumen}
          onCambio={(v) => { set((s) => ({ ...s, volumen: v })); avisar(`pactl set-sink-volume @DEFAULT_SINK@ ${v}%`); }}
          extra={<button className="boton-mini" aria-label="Salida de audio" onClick={() => setHoja("salida")}><Icono nombre="salida" tam={34} /></button>} />

        <div className="fila-accesos">
          <Circulo icono="captura" etiqueta="Grabar clip" tam={48} onClick={() => avisar("spectacle --record region")} mostrarEtiqueta />
          <Circulo icono="ojo" etiqueta="Overlay FPS" tam={48} activo={e.overlay} onClick={() => { set((s) => ({ ...s, overlay: !s.overlay })); avisar(`MANGOHUD=${e.overlay ? 0 : 1}  # siguiente juego`); }} mostrarEtiqueta />
          <Circulo icono="bluetooth" etiqueta="Mandos" tam={48} activo={e.bluetooth.activo} onClick={() => setHoja("bluetooth")} mostrarEtiqueta />
          <Circulo icono="temporizador" etiqueta="Restaurar" tam={48} onClick={() => avisar("dylanos-configuration --restore-gaming-profile --headless")} mostrarEtiqueta />
        </div>

        <button className="tarjeta ajustes" onClick={() => avisar("dylanos-configuration --page gaming")}>
          <Icono nombre="engranaje" tam={34} />Gaming avanzado<Icono nombre="chevron" tam={26} className="flecha" />
        </button>
      </div>
      {renderHoja(hoja, { e, set, avisar, volver })}
    </div>
  );
}

/* ─── C · Compacto: una columna para portátiles y pantallas pequeñas ─── */
function PanelCompacto({ e, set, avisar }) {
  const [hoja, setHoja, volver] = usarHojas();
  const toggles = [
    { id: "wifi", icono: e.wifi.activo ? "wifi" : "wifiOff", etiqueta: e.wifi.activo ? e.wifi.red : "Wi-Fi", activo: e.wifi.activo, accion: () => setHoja("wifi") },
    { id: "bt", icono: "bluetooth", etiqueta: "Bluetooth", activo: e.bluetooth.activo, accion: () => setHoja("bluetooth") },
    { id: "kdc", icono: "kdeconnect", etiqueta: "KDE Connect", activo: e.kdeconnect, accion: () => { set((s) => ({ ...s, kdeconnect: !s.kdeconnect })); avisar("kdeconnect-cli --refresh"); } },
    { id: "foco", icono: "luna", etiqueta: nombreFoco(e), activo: e.concentracion.activo !== "ninguno", accion: () => setHoja("foco") },
    { id: "mosaico", icono: "mosaico", etiqueta: "Mosaico", activo: e.mosaico, accion: () => { set((s) => ({ ...s, mosaico: !s.mosaico })); avisar("qdbus org.kde.KWin /KWin reconfigure"); } },
    { id: "luz", icono: "sol", etiqueta: "Luz nocturna", activo: e.luzNocturna, accion: () => { set((s) => ({ ...s, luzNocturna: !s.luzNocturna })); avisar("qdbus org.kde.KWin /org/kde/KWin/NightLight toggleInhibition"); } },
    { id: "oscuro", icono: "contraste", etiqueta: "Modo oscuro", activo: e.modoOscuro, accion: () => { set((s) => ({ ...s, modoOscuro: !s.modoOscuro })); avisar(`plasma-apply-colorscheme ${e.modoOscuro ? "DylanOSLight" : "DylanOSDark"}`); } },
    { id: "captura", icono: "captura", etiqueta: "Captura", activo: false, accion: () => avisar("spectacle --region") },
  ];
  const perfiles = [
    { id: "ahorro", nombre: "Ahorro", icono: "hoja" },
    { id: "equilibrado", nombre: "Equilibrado", icono: "contraste" },
    { id: "rendimiento", nombre: "Rendimiento", icono: "cohete" },
  ];
  return (
    <div className="panel compacto" style={{ width: 460 }}>
      <div className="rejilla">
        <div className="cuadricula-toggles">
          {toggles.map((t) => <Circulo key={t.id} icono={t.icono} etiqueta={t.etiqueta} activo={t.activo} onClick={t.accion} tam={30} mostrarEtiqueta />)}
        </div>
        <Musica e={e} set={set} avisar={avisar} compacta />
        <div className="tarjeta deslizador-tarjeta" style={{ padding: "16px 20px" }}>
          <div className="deslizador-fila">
            <Icono nombre="sol" tam={28} />
            <Deslizador valor={e.brillo} etiqueta="Pantalla" onCambio={(v) => { set((s) => ({ ...s, brillo: v })); avisar(`setBrightness ${v}`); }} />
          </div>
          <div className="deslizador-fila" style={{ marginTop: 12 }}>
            <Icono nombre="altavoz" tam={28} />
            <Deslizador valor={e.volumen} etiqueta="Sonido" onCambio={(v) => { set((s) => ({ ...s, volumen: v })); avisar(`pactl set-sink-volume @DEFAULT_SINK@ ${v}%`); }} />
            <button className="boton-mini" style={{ width: 44, height: 44 }} aria-label="Salida de audio" onClick={() => setHoja("salida")}><Icono nombre="salida" tam={24} /></button>
          </div>
        </div>
        <div className="tarjeta bateria-fila">
          <Icono nombre="bateria" tam={30} />
          <div className="nivel"><div style={{ width: `${e.bateria.nivel}%` }} /></div>
          <span style={{ fontWeight: 600 }}>{e.bateria.nivel} %</span>
          <span className="sub" style={{ fontSize: 13.5, marginTop: 0 }}>{e.bateria.restante}</span>
        </div>
        <div className="tarjeta energia" role="radiogroup" aria-label="Perfil de energía">
          {perfiles.map((p) => (
            <button key={p.id} role="radio" aria-checked={e.perfilEnergia === p.id} className={e.perfilEnergia === p.id ? "activo" : ""}
              onClick={() => { set((s) => ({ ...s, perfilEnergia: p.id })); avisar(`powerprofilesctl set ${{ ahorro: "power-saver", equilibrado: "balanced", rendimiento: "performance" }[p.id]}`); }}>
              <Icono nombre={p.icono} tam={16} />{p.nombre}
            </button>
          ))}
        </div>
        <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
          <button className="tarjeta ajustes" style={{ margin: 0, fontSize: 15, padding: "10px 18px", gap: 10 }} onClick={() => avisar("dylanos-configuration")}>
            <Icono nombre="engranaje" tam={22} />Configuración
          </button>
          <div className="sesion">
            <button className="circulo" aria-label="Bloquear" title="Bloquear" onClick={() => avisar("loginctl lock-session")}><Icono nombre="bloquear" tam={22} /></button>
            <button className="circulo" aria-label="Apagar" title="Apagar" onClick={() => avisar("qdbus org.kde.LogoutPrompt /LogoutPrompt promptShutDown")}><Icono nombre="apagar" tam={22} /></button>
          </div>
        </div>
      </div>
      {renderHoja(hoja, { e, set, avisar, volver })}
    </div>
  );
}

const PROTOTIPOS = [
  { id: "referencia", nombre: "A · Referencia", Panel: PanelReferencia, escala: .62 },
  { id: "gaming", nombre: "B · Gaming", Panel: PanelGaming, escala: .62 },
  { id: "compacto", nombre: "C · Compacto", Panel: PanelCompacto, escala: .8 },
];

function App() {
  const [e, set] = React.useState(() => ({ ...window.DATOS, overlay: false }));
  const [proto, setProto] = React.useState(() => {
    try { return localStorage.getItem("cc-proto") || "referencia"; } catch { return "referencia"; }
  });
  const [abierto, setAbierto] = React.useState(true);
  const [aviso, setAviso] = React.useState(null);
  const temporizador = React.useRef(null);
  const avisar = React.useCallback((cmd) => {
    setAviso(cmd);
    clearTimeout(temporizador.current);
    temporizador.current = setTimeout(() => setAviso(null), 2200);
  }, []);
  const elegir = (id) => {
    setProto(id); setAbierto(true);
    try { localStorage.setItem("cc-proto", id); } catch {}
  };
  const actual = PROTOTIPOS.find((p) => p.id === proto) || PROTOTIPOS[0];
  const Panel = actual.Panel;
  const caja = React.useRef(null);
  const [escala, setEscala] = React.useState(actual.escala);
  React.useLayoutEffect(() => {
    const ajustar = () => {
      const panel = caja.current && caja.current.firstElementChild;
      if (!panel) return;
      const alto = panel.offsetHeight, ancho = panel.offsetWidth;
      setEscala(Math.min(actual.escala, (window.innerHeight - 140) / alto, (window.innerWidth - 32) / ancho));
    };
    ajustar();
    window.addEventListener("resize", ajustar);
    return () => window.removeEventListener("resize", ajustar);
  }, [actual, abierto]);

  return (
    <div className="escritorio">
      <header className="barra">
        <div className="barra-izq">
          <img className="barra-logo" src="../../../branding/logo.png" alt="DylanOS" />
          {e.espacios.map((n) => <span key={n} className={`espacio ${n === 1 ? "activo" : ""}`}>{n}</span>)}
          <span className="separador" />
        </div>
        <div className="barra-centro"><span>{e.fecha}</span><span>{e.hora}</span></div>
        <div className="barra-der">
          <span className="barra-icono"><Icono nombre={e.wifi.activo ? "wifi" : "wifiOff"} tam={22} /></span>
          <span className="barra-icono"><Icono nombre="buscar" tam={21} /></span>
          <button className={`barra-icono ${abierto ? "activo" : ""}`} aria-label="Centro de control" aria-expanded={abierto} onClick={() => setAbierto((v) => !v)}>
            <Icono nombre="conmutador" tam={22} />
          </button>
          <span className="barra-icono" title="Cortafuegos activo"><Icono nombre="escudo" tam={21} /></span>
          <span className="barra-icono"><Icono nombre={e.volumen === 0 ? "silencio" : "altavoz"} tam={22} /></span>
          <span className="barra-icono"><Icono nombre="bateria" tam={24} /></span>
        </div>
      </header>

      <div className="marca"><img src="../../../branding/logo.png" alt="" /><span>Dylan<b>OS</b></span></div>

      {abierto && (
        <div className="ancla">
          <div ref={caja} style={{ zoom: escala }}>
            <Panel key={actual.id} e={e} set={set} avisar={avisar} />
          </div>
        </div>
      )}

      <nav className="selector" aria-label="Prototipos">
        {PROTOTIPOS.map((p) => <button key={p.id} className={p.id === proto ? "activo" : ""} onClick={() => elegir(p.id)}>{p.nombre}</button>)}
      </nav>
      {aviso && <div className="aviso" role="status">$ {aviso}</div>}
    </div>
  );
}

ReactDOM.createRoot(document.getElementById("raiz")).render(<App />);
