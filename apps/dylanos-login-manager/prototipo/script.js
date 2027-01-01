/* =========================================================================
   DylanOS — Lock Screen (prototipo Crimson Glass)
   Lógica en JS vanilla. Reemplaza DCLogic/support.js del Artifact original.
   Toda la DATA simulada (texto quemado) está centralizada aquí arriba:
   solo hay que sustituir estos valores por los datos reales del sistema.
   ========================================================================= */

const DATA = {
  // --- Usuario / sesión ---
  username: 'Dylan Rodríguez',
  password: 'dylanos', // contraseña esperada para desbloquear (demo)
  avatarUrl: '',       // si hay foto real: poner la ruta aquí y usar <img> en vez del SVG de silueta

  // --- Reloj ---
  timeHour: '09',
  timeMinute: '00',
  timeAmPm: 'PM',
  dateText: 'Martes, 04 de agosto',
  clockTimeText: '9:00 PM',

  // --- Sistema ---
  batteryPercent: 78,
  storageFree: '237 GB',

  // --- Clima ---
  weatherTemp: 19,
  weatherCondition: 'Nublado',
  forecast: [
    { label: 'Mié', hi: 23, lo: 14 },
    { label: 'Jue', hi: 24, lo: 15 },
    { label: 'Vie', hi: 22, lo: 13 },
    { label: 'Sáb', hi: 20, lo: 12 },
    { label: 'Dom', hi: 21, lo: 13 }
  ],

  // --- Agenda ---
  eventTitle: 'Reunión de proyecto',
  eventTime: 'Mañana · 10:00 AM – 11:30 AM',

  // --- Reproducción ---
  trackTitle: 'Dream It Possible',
  trackArtist: 'Delacey',

  // --- Calendario ---
  calendarMonth: 'Agosto 2025',
  weekdays: ['D', 'L', 'M', 'M', 'J', 'V', 'S'],
  calendarDays: [27,28,29,30,31,1,2, 3,4,5,6,7,8,9, 10,11,12,13,14,15,16, 17,18,19,20,21,22,23, 24,25,26,27,28,29,30],
  calendarTodayIndex: 11, // índice (0-based) dentro de calendarDays que se resalta como "hoy"

  // --- Recordatorios ---
  reminders: [
    { label: 'Estudiar para examen', done: false },
    { label: 'Editar video de DylanTube', done: true },
    { label: 'Revisar proyecto DylanOS', done: false },
    { label: 'Entrenar', done: false }
  ]
};

/* ===== Estado interactivo (equivalente a this.state en el Component original) ===== */
const state = {
  openPanel: null,     // null | 'wifi' | 'bluetooth' | 'display' | 'battery'
  theme: 'dark',       // 'dark' | 'light'
  dndOn: false,
  wifiChipOn: true,
  btChipOn: true,
  pwError: false,
  shakeCount: 0,
  unlocked: false
};

const $ = (id) => document.getElementById(id);

/* ===== Render de datos estáticos / listas ===== */
function renderStaticData() {
  $('clockTimeText').textContent = DATA.clockTimeText;
  $('timeAmPm').textContent = DATA.timeAmPm;
  $('timeHour').textContent = DATA.timeHour;
  $('timeMinute').textContent = DATA.timeMinute;
  $('dateText').textContent = DATA.dateText;

  $('username').textContent = DATA.username;

  $('batteryPctTop').textContent = DATA.batteryPercent + '%';
  $('batteryPctPopover').textContent = DATA.batteryPercent;
  $('batteryPctGauge').textContent = DATA.batteryPercent;
  $('batteryPctLabel').textContent = DATA.batteryPercent;
  $('storageFree').textContent = DATA.storageFree + ' libres';
  $('batteryFillRect').setAttribute('width', Math.max(1, Math.round((DATA.batteryPercent / 100) * 19)));
  $('batteryGaugeCircle').setAttribute('stroke-dashoffset', Math.round(157 - (157 * DATA.batteryPercent) / 100));

  $('weatherTemp').textContent = DATA.weatherTemp;
  $('weatherCondition').textContent = DATA.weatherCondition;
  $('forecastRow').innerHTML = DATA.forecast.map(d => `
    <div style="display:flex; flex-direction:column; align-items:center; gap:4px;">
      <span style="font-size:11.5px; color:rgba(255,255,255,.5);">${d.label}</span>
      <span style="font-size:12.5px; font-weight:600;">${d.hi}°</span>
      <span style="font-size:11px; color:rgba(255,255,255,.4);">${d.lo}°</span>
    </div>`).join('');

  $('eventTitle').textContent = DATA.eventTitle;
  $('eventTime').textContent = DATA.eventTime;
  $('trackTitle').textContent = DATA.trackTitle;
  $('trackArtist').textContent = DATA.trackArtist;

  $('calendarMonth').textContent = DATA.calendarMonth;
  const weekdayHtml = DATA.weekdays.map(wd =>
    `<span style="font-size:10.5px; color:rgba(255,255,255,.4);">${wd}</span>`).join('');
  const dayHtml = DATA.calendarDays.map((n, i) => {
    const isToday = i === DATA.calendarTodayIndex;
    const isOtherMonth = i < 7 && n > 20;
    const color = isToday ? '#ffffff' : (isOtherMonth ? 'rgba(255,255,255,0.25)' : 'rgba(255,255,255,0.75)');
    const bg = isToday ? 'var(--crimson)' : 'transparent';
    return `<span style="font-size:12px; padding:4px 0; border-radius:7px; color:${color}; background:${bg};">${n}</span>`;
  }).join('');
  $('calendarGrid').innerHTML = weekdayHtml + dayHtml;

  $('remindersList').innerHTML = DATA.reminders.map(r => {
    const ringColor = r.done ? 'var(--crimson)' : 'rgba(255,255,255,0.3)';
    const fill = r.done ? 'var(--crimson)' : 'transparent';
    const textColor = r.done ? 'rgba(255,255,255,0.45)' : 'rgba(255,255,255,0.75)';
    const check = r.done
      ? `<svg width="9" height="9" viewBox="0 0 24 24" fill="none"><path d="M5 12l5 5 9-9" stroke="#fff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"></path></svg>`
      : '';
    return `
      <div class="widget-row">
        <div style="width:16px; height:16px; border-radius:50%; border:1.6px solid ${ringColor}; background:${fill}; flex-shrink:0; display:flex; align-items:center; justify-content:center;">${check}</div>
        <span style="font-size:13.5px; color:${textColor};">${r.label}</span>
      </div>`;
  }).join('');
}

/* ===== Paneles emergentes (Wi-Fi / Bluetooth / Pantalla / Batería) ===== */
const panelMap = {
  wifi: { btn: 'btnWifi', panel: 'panelWifi' },
  bluetooth: { btn: 'btnBt', panel: 'panelBt' },
  display: { btn: 'btnDisplay', panel: 'panelDisplay' },
  battery: { btn: 'btnBattery', panel: 'panelBattery' }
};

function renderPanels() {
  Object.entries(panelMap).forEach(([name, ids]) => {
    const isOpen = state.openPanel === name;
    $(ids.btn).classList.toggle('is-open', isOpen);
    $(ids.panel).toggleAttribute('data-hidden', !isOpen);
  });
  $('overlayClick').toggleAttribute('data-hidden', !state.openPanel);
}

function togglePanel(name) {
  state.openPanel = state.openPanel === name ? null : name;
  renderPanels();
}

Object.entries(panelMap).forEach(([name, ids]) => {
  $(ids.btn).addEventListener('click', (e) => { e.stopPropagation(); togglePanel(name); });
});
$('overlayClick').addEventListener('click', () => { state.openPanel = null; renderPanels(); });

/* ===== Tema claro/oscuro (inversión de filtro CSS) ===== */
function renderTheme() {
  $('themeRoot').classList.toggle('light', state.theme === 'light');
  $('chipTheme').classList.toggle('is-open', state.theme === 'light');
  $('chipThemeLabel').textContent = state.theme === 'light' ? 'Modo claro' : 'Modo oscuro';
}
$('chipTheme').addEventListener('click', () => {
  state.theme = state.theme === 'dark' ? 'light' : 'dark';
  renderTheme();
});

/* ===== Atajos: No molestar / Wi-Fi / Bluetooth (chips independientes) ===== */
$('chipDnd').addEventListener('click', () => {
  state.dndOn = !state.dndOn;
  $('chipDnd').classList.toggle('is-open', state.dndOn);
});
$('chipWifi').addEventListener('click', () => {
  state.wifiChipOn = !state.wifiChipOn;
  $('chipWifi').classList.toggle('is-open', state.wifiChipOn);
});
$('chipBt').addEventListener('click', () => {
  state.btChipOn = !state.btChipOn;
  $('chipBt').classList.toggle('is-open', state.btChipOn);
});

/* ===== Contraseña: validación + animación de error (shake) ===== */
function tryUnlock() {
  const input = $('pwInput');
  if (input.value === DATA.password) {
    state.unlocked = true;
    state.pwError = false;
    $('lockText').textContent = 'Desbloqueado';
    input.value = '';
    input.classList.remove('is-error');
    $('pwErrorText').setAttribute('data-hidden', '');
  } else {
    state.pwError = true;
    state.shakeCount++;
    input.value = '';
    input.classList.add('is-error');
    $('pwErrorText').removeAttribute('data-hidden');

    const wrap = $('pwShakeWrap');
    wrap.classList.remove('pw-shake-a', 'pw-shake-b');
    // forzar reflow para poder reiniciar la animación en intentos consecutivos
    void wrap.offsetWidth;
    wrap.classList.add(state.shakeCount % 2 ? 'pw-shake-a' : 'pw-shake-b');
  }
}
$('btnUnlock').addEventListener('click', tryUnlock);
$('pwInput').addEventListener('keydown', (e) => { if (e.key === 'Enter') tryUnlock(); });
$('pwInput').addEventListener('input', () => {
  state.pwError = false;
  $('pwInput').classList.remove('is-error');
  $('pwErrorText').setAttribute('data-hidden', '');
});

/* ===== Init ===== */
renderStaticData();
renderPanels();
renderTheme();
