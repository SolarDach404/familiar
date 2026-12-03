/* Familiar — extras (chargé APRÈS app.js) : thème Calm, Dock à loupe, île audio-réactive, pastilles micro/caméra, horloge */
(() => {
"use strict";
if (!THEMES.includes("calm")) THEMES.push("calm");
if (!rawGet("calmDefault", false)) { rawSet("calmDefault", true); setTheme("calm"); } // une seule fois : le look officiel par défaut

// Dock : effet de loupe (les icônes grossissent selon la distance au pointeur)
const dock = $("dock");
dock.addEventListener("pointermove", (e) => {
  const r = dock.getBoundingClientRect(); let x = r.left + 14;
  for (const b of dock.querySelectorAll("button")) {
    const s = 1 + .8 * Math.pow(Math.max(0, 1 - Math.abs(e.clientX - (x + 24)) / 125), 2);
    b.style.transform = `translateY(${-(s - 1) * 16}px) scale(${s})`; x += 58;
  }
});
dock.addEventListener("pointerleave", () => dock.querySelectorAll("button").forEach((b) => (b.style.transform = "")));

// Île dynamique : barres + halo qui suivent le son
const top = document.querySelector(".isl-top"), bars = el("canvas"); bars.id = "islBars"; bars.width = 44; bars.height = 28; top.prepend(bars);
const bx = bars.getContext("2d"), island = $("island"); let lv = 0;
tickers.add((t) => {
  const on = musicOn(); let sum = 0; bx.clearRect(0, 0, 44, 28); bx.fillStyle = pal.acc;
  for (let i = 0; i < 5; i++) { const v = on ? level(i * 6, 32, t) : .08; sum += v; const h = Math.max(3, v * 26); bx.fillRect(i * 9, 28 - h, 6, h); }
  const n = on ? sum / 5 : 0; if (Math.abs(n - lv) > .02) { lv = n; island.style.setProperty("--lv", lv.toFixed(2)); }
});

// Pastilles micro / caméra : réelles dans l'appli (Windows/Linux le disent), manuelles dans un simple navigateur. + météo + langue + horloge
const dot = (cls, name) => { const b = el("button", "pdot " + cls); b.setAttribute("aria-label", name); b.setAttribute("aria-pressed", "false");
  b.title = name + (tauri ? " : s'allume quand une application l'utilise" : " : indicateur manuel (clic)");
  if (!tauri) { b.onclick = () => { const on = !b.classList.contains("on"); b.classList.toggle("on", on); b.setAttribute("aria-pressed", on); rawSet("pd_" + cls, on); }; if (rawGet("pd_" + cls, false)) { b.classList.add("on"); b.setAttribute("aria-pressed", "true"); } }
  return b; };
const dMic = dot("mic", "Micro"), dCam = dot("cam", "Caméra"), lang = el("span"), wx = el("button", "chip"), clk = el("span"); clk.id = "clk"; lang.id = "lang"; wx.id = "wx";
const setDot = (b, name, app) => { const on = !!app; if (on && !b.classList.contains("on") && window.faceMood) window.faceMood("alert", 1800); b.classList.toggle("on", on); b.setAttribute("aria-pressed", String(on)); b.title = b.getAttribute("aria-label") + (on ? " utilisé par : " + app : " : inutilisé"); };
async function pollPrivacy() { try { const p = await invoke("privacy_status"); setDot(dMic, "Micro", p.mic); setDot(dCam, "Caméra", p.cam); lang.textContent = p.layout || ""; } catch {} }
if (tauri) { pollPrivacy(); setInterval(pollPrivacy, 2500); } else lang.textContent = (navigator.language || "").slice(0, 2).toUpperCase();
// Météo (Open-Meteo, sans clé) : la ville se choisit d'un clic
const WX = (c) => (c === 0 ? "☀" : c <= 2 ? "⛅" : c === 3 ? "☁" : c <= 48 ? "🌫" : c <= 67 ? "🌧" : c <= 77 ? "❄" : c <= 82 ? "🌦" : c <= 86 ? "❄" : "⛈");
async function paintWx() {
  const c = rawGet("wxCity", null); if (!c) { wx.textContent = "Météo"; wx.title = "Cliquez pour choisir votre ville"; return; }
  try { const j = await (await fetch(`https://api.open-meteo.com/v1/forecast?latitude=${c.lat}&longitude=${c.lon}&current=temperature_2m,weather_code`)).json();
    wx.textContent = `${WX(j.current.weather_code)} ${Math.round(j.current.temperature_2m)}°C`; wx.title = c.name + " — clic pour changer de ville"; } catch { wx.textContent = "Météo ?"; }
}
wx.onclick = async () => {
  const q = (prompt("Votre ville (météo)", (rawGet("wxCity", null) || {}).name || "") || "").trim(); if (!q) return;
  try { const j = await (await fetch("https://geocoding-api.open-meteo.com/v1/search?count=1&language=fr&name=" + encodeURIComponent(q))).json(), r = j.results && j.results[0];
    if (!r) { alert("Ville introuvable."); return; } rawSet("wxCity", { name: r.name, lat: r.latitude, lon: r.longitude }); paintWx(); } catch { alert("Impossible de joindre le service météo."); }
};
paintWx(); setInterval(paintWx, 15 * 60 * 1000);
$("battery").before(dMic, dCam, wx, lang, clk);
const paintClk = () => { const d = new Date(); clk.textContent = d.toLocaleDateString(undefined, { weekday: "short", day: "numeric", month: "short" }) + " " + pad(d.getHours()) + ":" + pad(d.getMinutes()); };
paintClk(); setInterval(paintClk, 15000);
// Plein écran automatique : dans l'appli, la fenêtre démarre maximisée sans bordure (tauri.conf.json) puis applyDesk() la place ; en navigateur, au premier geste
if (!tauri) { const fs = () => { if (!document.fullscreenElement) document.documentElement.requestFullscreen && document.documentElement.requestFullscreen().catch(() => {}); }; addEventListener("pointerdown", fs, { once: true }); addEventListener("keydown", fs, { once: true }); }
})();
