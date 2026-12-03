/* Familiar v0.10 — widgets : Post-it, Carnet, Calculatrice, Jauges du temps, Soleil & Lune, Cadre photo. Chargé avant app.js. */
(() => {
"use strict";
const { surface } = window.FPXH, A = (t, c, x) => el(t, c, x), mono = "ui-monospace, Consolas, monospace";
const head = (box, title) => { box.classList.add("calw"); const h = A("div", "cal-h"), b = A("div", "cal-b"); h.append(A("b", "", title)); box.append(h, b); return [h, b]; };
const btn = (t, f, label, cls) => { const b = A("button", cls || "", t); b.type = "button"; b.setAttribute("aria-label", label || t); b.onclick = f; return b; };

/* — Post-it : texte libre, 4 couleurs, autant d'exemplaires que voulu */
const PCOL = ["#f6d860", "#7bd36b", "#6ea8fe", "#f58fb0"];
const POSTIT = { name: "Post-it", w: 2, h: 2, mount(box, wd) {
  box.classList.add("postit"); wd.c = wd.c | 0; const ta = A("textarea"), bar = A("div", "pcols"); ta.value = wd.t || ""; ta.placeholder = "Écrivez ici…"; ta.setAttribute("aria-label", "Post-it"); ta.maxLength = 2000;
  const paint = () => { box.style.setProperty("--pc", PCOL[wd.c]); }; ta.oninput = () => { wd.t = ta.value; save(); };
  PCOL.forEach((c, i) => { const b = btn("", () => { wd.c = i; save(); paint(); }, "Couleur " + (i + 1)); b.style.background = c; bar.append(b); }); box.append(ta, bar); paint();
} };

/* — Carnet : plusieurs notes avec recherche */
const CARNET = { name: "Carnet", w: 2, h: 2, mount(box, wd) {
  const [h, body] = head(box, "Carnet"); if (!Array.isArray(wd.n)) wd.n = []; let cur = null, q = ""; const back = btn("‹", () => { cur = null; paint(); }, "Retour à la liste"); back.hidden = true; h.prepend(back);
  const title = (n) => (n.b.split("\n")[0] || "Sans titre").slice(0, 40);
  function paint() { body.replaceChildren(); back.hidden = !cur;
    if (cur) { const ta = A("textarea", "carnet-t"); ta.value = cur.b; ta.setAttribute("aria-label", "Note"); ta.oninput = () => { cur.b = ta.value; cur.u = Date.now(); save(); }; const del = btn("Supprimer", () => { wd.n = wd.n.filter((x) => x !== cur); cur = null; save(); paint(); }, "Supprimer la note"); body.append(ta, del); ta.focus(); return; }
    const f = A("div", "cal-f"), s = A("input"); s.placeholder = "Chercher…"; s.value = q; s.oninput = () => { q = s.value; list(); }; f.append(s, btn("+", () => { if (wd.n.length < 100) { cur = { id: "n" + Date.now(), b: "", u: Date.now() }; wd.n.unshift(cur); save(); paint(); } }, "Nouvelle note", "go")); const ul = A("ul", "cal-l"); body.append(f, ul);
    function list() { ul.replaceChildren(); const L = wd.n.filter((n) => !q || n.b.toLowerCase().includes(q.toLowerCase())).sort((a, b) => b.u - a.u); if (!L.length) ul.append(A("li", "none", "Aucune note."));
      L.forEach((n) => { const li = A("li"), b = A("button", "n", title(n)); b.type = "button"; b.style.cssText = "text-align:left;flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap"; b.onclick = () => { cur = n; paint(); }; li.append(b, A("span", "t", new Date(n.u).toLocaleDateString(undefined, { day: "numeric", month: "short" }))); ul.append(li); }); } list(); }
  paint();
} };

/* — Calculatrice */
const CALC = { name: "Calculatrice", w: 2, h: 3, mount(box) {
  const [, body] = head(box, "Calculatrice"), disp = A("div", "calc-d", "0"), g = A("div", "calc-g"); let ex = "", fresh = false;
  const show = () => (disp.textContent = ex.replace(/\*/g, "×").replace(/\//g, "÷") || "0");
  const press = (k) => { if (k === "C") ex = ""; else if (k === "⌫") ex = ex.slice(0, -1); else if (k === "=") { try { if (/^[\d\s+\-*/().%]+$/.test(ex) && ex) { const r = window.safeCalc(ex); ex = isFinite(r) ? String(+r.toPrecision(12)) : "Erreur"; fresh = true; } } catch { ex = "Erreur"; fresh = true; } }
    else { if (fresh && /[\d.]/.test(k)) ex = ""; fresh = false; if (ex === "Erreur") ex = ""; ex += k; } show(); };
  ["C", "⌫", "%", "/", "7", "8", "9", "*", "4", "5", "6", "-", "1", "2", "3", "+", "0", ".", "(", ")", "="].forEach((k) => { const b = btn(k === "*" ? "×" : k === "/" ? "÷" : k, () => press(k), k); if (k === "=") b.classList.add("go"); g.append(b); }); body.append(disp, g);
} };

/* — Jauges du temps : jour, semaine, mois, année */
const JAUGES = { name: "Jauges", w: 2, h: 2, mount(box) {
  const S = surface(box), ctx = S.ctx;
  return () => { if (!S.fit()) return; const { W, H } = S, n = new Date(), sod = new Date(n.getFullYear(), n.getMonth(), n.getDate()), dow = (n.getDay() + 6) % 7, rows = [["JOUR", (n - sod) / 864e5], ["SEMAINE", (dow + (n - sod) / 864e5) / 7], ["MOIS", (n.getDate() - 1 + (n - sod) / 864e5) / new Date(n.getFullYear(), n.getMonth() + 1, 0).getDate()], ["ANNÉE", (n - new Date(n.getFullYear(), 0, 1)) / (new Date(n.getFullYear() + 1, 0, 1) - new Date(n.getFullYear(), 0, 1))]];
    ctx.clearRect(0, 0, W, H); const c = 20, sp = (W - 24) / c; ctx.font = "10px " + mono; ctx.textBaseline = "middle";
    rows.forEach(([l, v], r) => { const y = 18 + r * ((H - 30) / 4); ctx.fillStyle = css("--mute"); ctx.textAlign = "left"; ctx.fillText(l, 12, y); ctx.textAlign = "right"; ctx.fillStyle = css("--ink"); ctx.fillText(Math.floor(v * 100) + " %", W - 12, y);
      for (let i = 0; i < c; i++) { ctx.fillStyle = i < v * c ? pal.acc : "rgba(255,255,255,.12)"; ctx.beginPath(); ctx.arc(14 + i * sp, y + 14, 2.6, 0, 6.283); ctx.fill(); } }); };
} };

/* — Soleil & Lune : lever / coucher (ville choisie dans la météo) et phase de la Lune */
const MOON = ["🌑", "🌒", "🌓", "🌔", "🌕", "🌖", "🌗", "🌘"];
const moonPhase = (d) => { const jd = d / 864e5 + 2440587.5, p = (((jd - 2451550.1) / 29.530588853) % 1 + 1) % 1; return p; };
const SOLEIL = { name: "Soleil", w: 2, h: 2, mount(box) {
  const S = surface(box), ctx = S.ctx; let sun = null, at = 0, err = "";
  async function load() { at = Date.now(); const c = rawGet("wxCity", null); if (!c) { err = "Choisissez une ville dans la météo (en haut)."; return; } try { const j = await (await fetch(`https://api.open-meteo.com/v1/forecast?latitude=${c.lat}&longitude=${c.lon}&daily=sunrise,sunset&timezone=auto&forecast_days=1`)).json(); sun = { r: new Date(j.daily.sunrise[0]), s: new Date(j.daily.sunset[0]), name: c.name }; err = ""; } catch { err = "Hors ligne."; at = Date.now() - 50 * 6e4; } }
  const hm = (d) => pad(d.getHours()) + ":" + pad(d.getMinutes());
  return () => { if (Date.now() - at > 60 * 6e4) load(); if (!S.fit()) return; const { W, H } = S, ph = moonPhase(Date.now()); ctx.clearRect(0, 0, W, H); ctx.textAlign = "center"; ctx.textBaseline = "middle";
    const cx = W / 2, cy = H * .56, R = Math.min(W / 2 - 18, H * .42); ctx.strokeStyle = "rgba(255,255,255,.18)"; ctx.lineWidth = 1.5; ctx.beginPath(); ctx.arc(cx, cy, R, Math.PI, 0); ctx.stroke(); ctx.beginPath(); ctx.moveTo(cx - R - 8, cy); ctx.lineTo(cx + R + 8, cy); ctx.stroke();
    if (sun) { const f = Math.max(0, Math.min(1, (Date.now() - sun.r) / (sun.s - sun.r))), a = Math.PI * (1 + f); ctx.fillStyle = Date.now() >= sun.r && Date.now() <= sun.s ? "#ffb347" : "rgba(255,255,255,.25)"; ctx.beginPath(); ctx.arc(cx + R * Math.cos(a), cy + R * Math.sin(a), 7, 0, 6.283); ctx.fill();
      ctx.font = "11px " + mono; ctx.fillStyle = css("--ink"); ctx.fillText("↑ " + hm(sun.r) + "   ↓ " + hm(sun.s), cx, cy + 16); const dur = (sun.s - sun.r) / 36e5; ctx.fillStyle = css("--mute"); ctx.fillText("jour : " + Math.floor(dur) + " h " + pad(Math.round((dur % 1) * 60)), cx, cy + 32); }
    else { ctx.font = "11px " + mono; ctx.fillStyle = css("--mute"); ctx.fillText(err || "Chargement…", cx, cy + 20); }
    ctx.font = "26px system-ui"; ctx.fillText(MOON[Math.round(ph * 8) % 8], cx, 20); ctx.font = "10px " + mono; ctx.fillStyle = css("--mute"); ctx.fillText("Lune " + Math.round((1 - Math.cos(ph * 6.283)) / 2 * 100) + " % éclairée", cx, H - 10); };
} };

/* — Cadre photo : vos images (réduites à 1280 px), stockées sur ce PC (IndexedDB), diaporama */
const DB = () => new Promise((ok, no) => { const r = indexedDB.open("familiar-frame", 1); r.onupgradeneeded = () => r.result.createObjectStore("img", { keyPath: "id" }); r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); });
const dbAll = async () => { const d = await DB(); return new Promise((ok) => { const q = d.transaction("img").objectStore("img").getAll(); q.onsuccess = () => ok(q.result || []); q.onerror = () => ok([]); }); };
const dbPut = async (o) => { const d = await DB(); return new Promise((ok) => { const t = d.transaction("img", "readwrite"); t.objectStore("img").put(o); t.oncomplete = ok; t.onerror = ok; }); };
const dbDel = async (id) => { const d = await DB(); return new Promise((ok) => { const t = d.transaction("img", "readwrite"); t.objectStore("img").delete(id); t.oncomplete = ok; t.onerror = ok; }); };
async function shrink(f) { const bm = await createImageBitmap(f), k = Math.min(1, 1280 / Math.max(bm.width, bm.height)), c = document.createElement("canvas"); c.width = Math.round(bm.width * k); c.height = Math.round(bm.height * k); c.getContext("2d").drawImage(bm, 0, 0, c.width, c.height); return await new Promise((ok) => c.toBlob(ok, "image/jpeg", .82)); }
const CADRE = { name: "Cadre photo", w: 2, h: 2, mount(box) {
  box.classList.add("frame"); const img = A("img"), add = A("div", "frame-add", "Cliquez pour ajouter des photos"), file = A("input"), ctl = A("div", "frame-ctl"); file.type = "file"; file.accept = "image/*"; file.multiple = true; file.hidden = true; img.alt = ""; img.draggable = false;
  let L = [], i = 0, url = ""; const show = () => { if (url) URL.revokeObjectURL(url); if (!L.length) { img.hidden = true; add.hidden = false; return; } add.hidden = true; img.hidden = false; url = URL.createObjectURL(L[i % L.length].b); img.src = url; };
  const reload = async () => { L = (await dbAll()).sort((a, b) => a.id - b.id); i = Math.min(i, Math.max(0, L.length - 1)); show(); };
  file.onchange = async () => { for (const f of [...file.files].slice(0, 20)) { if ((await dbAll()).length >= 40) { toast("Cadre plein (40 photos).", 2500, "warn"); break; } try { await dbPut({ id: Date.now() + Math.random(), b: await shrink(f) }); } catch { toast("Image illisible.", 2000, "warn"); } } file.value = ""; reload(); };
  ctl.append(btn("+", () => file.click(), "Ajouter des photos"), btn("›", () => { i++; show(); last = performance.now(); }, "Photo suivante"), btn("✕", async () => { if (L.length) { await dbDel(L[i % L.length].id); reload(); } }, "Supprimer cette photo"));
  add.onclick = () => file.click(); box.append(img, add, ctl, file); let last = performance.now(); reload();
  return () => { if (L.length > 1 && performance.now() - last > 12000) { last = performance.now(); i++; show(); } };
} };

Object.assign((window.FPX = window.FPX || {}), { postit: POSTIT, carnet: CARNET, calculatrice: CALC, jauges: JAUGES, soleil: SOLEIL, cadre: CADRE });
})();
