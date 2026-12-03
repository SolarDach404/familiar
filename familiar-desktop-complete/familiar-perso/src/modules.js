/* Familiar — modules : SIGNAL/01, Calendrier, familiar-tty (chargé AVANT app.js ; app.js les ajoute à WIDGETS) */
(() => {
"use strict";
const TAU = Math.PI * 2, clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const mono = () => getComputedStyle(document.documentElement).getPropertyValue("--mono").trim() || "monospace";
const rr = (c, x, y, w, h, r) => { c.beginPath(); c.roundRect(x, y, w, h, r); };
function surface(box) { // canvas plein cadre, net sur écrans HD, avec zones cliquables
  const cv = el("canvas", "fx"), ctx = cv.getContext("2d"), dpr = devicePixelRatio || 1; box.classList.add("fxw"); box.append(cv);
  const S = { cv, ctx, W: 0, H: 0, hits: [], fit() {
    const W = cv.clientWidth, H = cv.clientHeight; if (!W || !H) return false;
    if (cv.width !== Math.round(W * dpr) || cv.height !== Math.round(H * dpr)) { cv.width = Math.round(W * dpr); cv.height = Math.round(H * dpr); S.dirty = true; }
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0); S.W = W; S.H = H; S.hits = []; return true;
  }, hit(x, y, w, h, f, label) { S.hits.push({ x, y, w, h, f, label }); } };
  cv.addEventListener("click", (e) => {
    if (document.body.classList.contains("editing")) return;
    const r = cv.getBoundingClientRect(), x = e.clientX - r.left, y = e.clientY - r.top;
    for (const h of S.hits) if (x >= h.x && x <= h.x + h.w && y >= h.y && y <= h.y + h.h) { h.f(); break; }
  });
  cv.addEventListener("pointermove", (e) => {
    const r = cv.getBoundingClientRect(), x = e.clientX - r.left, y = e.clientY - r.top, h = S.hits.find((q) => x >= q.x && x <= q.x + q.w && y >= q.y && y <= q.y + q.h);
    S.hover = (h && h.label) || ""; cv.style.cursor = h ? "pointer" : "";
  });
  cv.addEventListener("pointerleave", () => { S.hover = ""; cv.style.cursor = ""; });
  return S;
}

/* ================= SIGNAL/01 : visage qui suit le curseur, cassette, oscilloscope, pavé de raccourcis ================= */
const mouse = { x: -1e4, y: -1e4 }; addEventListener("pointermove", (e) => { mouse.x = e.clientX; mouse.y = e.clientY; }, { passive: true });
/* — mimiques : état global (humeur imposée de l'extérieur, activité de l'utilisateur) */
const FACE = { mood: "", until: 0, ai: "" }; // ai : "" | "ok" | "busy" | "off" (renseigné par l'assistant IA)
let lastAct = performance.now() / 1000, lastMove = -99;
const act = (move) => { const n = performance.now() / 1000; if (n - lastAct > 120) { FACE.mood = "alert"; FACE.until = n + .8; } lastAct = n; if (move) lastMove = n; }; // réveil en sursaut après une longue inactivité
addEventListener("pointermove", () => act(true), { passive: true }); addEventListener("pointerdown", () => act(), { passive: true }); addEventListener("keydown", () => act(), { passive: true });
window.faceMood = (m, ms = 3000) => { FACE.mood = m; FACE.until = performance.now() / 1000 + ms / 1000; }; // "alert" | "focus" | "amused" | "sad" | "sleep"
window.faceAI = (s) => { FACE.ai = s; };
const FACE_HOVER = "Clic : sourire";
let grainCv = null; // texture « métal brossé + grain », générée une seule fois
function grain() {
  if (grainCv) return grainCv; grainCv = document.createElement("canvas"); grainCv.width = grainCv.height = 128;
  const g = grainCv.getContext("2d"), im = g.createImageData(128, 128);
  for (let i = 0; i < im.data.length; i += 4) { const v = Math.random() * 255 | 0; im.data[i] = im.data[i + 1] = im.data[i + 2] = v; im.data[i + 3] = Math.random() * 26 | 0; }
  g.putImageData(im, 0, 0);
  for (let y = 0; y < 128; y++) { g.fillStyle = `rgba(255,255,255,${(Math.random() * .045).toFixed(3)})`; g.fillRect(0, y, 128, 1); }
  return grainCv;
}
const SIGNAL = { name: "Signal/01", w: 6, h: 3, mount(box, wd) {
  const S = surface(box), ctx = S.ctx, PR = ["VISAGE", "PULSE", "ONDE", "TORE", "HORLOGE", "DÉFILANT"], N = 21, I = new Float32Array(N * N);
  wd.prog = wd.prog | 0;
  let over = false; S.cv.addEventListener("pointerenter", () => (over = true)); S.cv.addEventListener("pointerleave", () => (over = false));
  addEventListener("keydown", (e) => { // touches 1 à 6 : programme du visage (le pointeur doit survoler le widget)
    if (!over || !box.isConnected || e.ctrlKey || e.altKey || e.metaKey || /^(INPUT|TEXTAREA|SELECT)$/.test((e.target || {}).tagName || "")) return;
    const n = +e.key; if (n >= 1 && n <= 6) { wd.prog = n - 1; save(); say(PR[n - 1]); }
  });
  const off = document.createElement("canvas"); off.width = off.height = N; const og = off.getContext("2d", { willReadFrequently: true });
  let lt = 0, ang = 0, msg = "", msgAt = -9; const flash = {};
  // — mimiques : chaque paramètre est lissé (transitions fluides), calculé une fois par image (coût négligeable)
  const F = { lid: 0, squint: 0, wide: 0, arc: 0, smile: .5, open: 0, smirk: 0, sag: 0, bl: 0, wk: 0, lx: 0, ly: 0, gx: 0, gy: 0, nextGaze: 1, nextBlink: 2, blinkAt: -1, dbl: false, winkAt: -9, amusedUntil: 0, hov: false, hoverSince: 0, bPrev: 0, peakCool: 0, squintUntil: 0, mood: "" };
  function think(t, dt, now, tx, ty) {
    const f = F, b = (level(0, 32, t) + level(1, 32, t) + level(2, 32, t)) / 3, k = 1 - Math.exp(-dt * 9);
    let mood = now < FACE.until ? FACE.mood : FACE.ai === "busy" ? "focus" : now - lastAct > 120 ? "sleep" : now < f.amusedUntil ? "amused" : "";
    if (S.hover === FACE_HOVER) { if (!f.hov) { f.hov = true; f.hoverSince = now; } if (!mood && now - f.hoverSince > 1.1) mood = "amused"; } else f.hov = false;
    if (musicOn() && b > .72 && f.bPrev <= .72 && now > f.peakCool) { f.squintUntil = now + .5; f.peakCool = now + 1.5; } f.bPrev = b; // pic audio : yeux plissés
    const T = { lid: 0, squint: 0, wide: 0, arc: 0, smile: .5, open: 0, smirk: 0 }, w = (now - f.winkAt) / .55;
    if (mood === "focus") { T.squint = .3; T.smile = .25; } else if (mood === "alert") { T.wide = .8; T.smile = .1; T.open = .6; }
    else if (mood === "amused" || mood === "happy") { T.arc = 1; T.smile = 1; } else if (mood === "sleep") { T.lid = .7 + .04 * Math.sin(t * 1.3); T.smile = .3; } else if (mood === "sad") { T.lid = .15; T.smile = -.25; }
    
    f.wk = w >= 0 && w < 1 ? Math.min(1, Math.sin(w * Math.PI) * 1.5) : 0; T.smirk = f.wk; // clin d'œil + sourire en coin
    for (const key in T) f[key] += (T[key] - f[key]) * k; f.sag = f.lid * .06; f.mood = mood;
    // clignements : intervalle irrégulier, double clignement de temps en temps, jamais pendant la surprise
    if (mood !== "alert" && f.blinkAt < 0 && now > f.nextBlink) { f.blinkAt = now; f.dbl = false; f.nextBlink = now + (mood === "focus" ? 3.5 : 1.8) + Math.random() * 4.2; }
    f.bl = 0; if (f.blinkAt >= 0) { const u = (now - f.blinkAt) / .17; if (u >= 1) { if (f.dbl) { f.dbl = false; f.blinkAt = now + .09; } else f.blinkAt = -1; } else if (u > 0) f.bl = Math.sin(u * Math.PI); }
    // regard : suit le curseur s'il bouge, sinon petits regards curieux au hasard
    const follow = now - lastMove < 4.5 && mood !== "sleep" && mood !== "focus" && mood !== "alert"; let gx, gy;
    if (mood === "focus") { gx = .55 + .1 * Math.sin(t * .7); gy = -.4; } else if (mood === "sleep") { gx = 0; gy = .45; } else if (mood === "alert") { gx = 0; gy = 0; } else if (follow) { gx = tx; gy = ty; }
    else { if (now > f.nextGaze) { if (Math.random() < .3) { f.gx = 0; f.gy = 0; } else { f.gx = (Math.random() * 2 - 1) * .6; f.gy = (Math.random() * 2 - 1) * .35; } f.nextGaze = now + 2.5 + Math.random() * 4; } gx = f.gx; gy = f.gy; }
    const g = 1 - Math.exp(-dt * (follow ? 9 : 14)); f.lx += (gx - f.lx) * g; f.ly += (gy - f.ly) * g;
  }
  function faceCell(x, y, b) { // visage simple : deux yeux ronds, un petit sourire ; le regard déplace légèrement les yeux
    const f = F; let v = 0;
    for (const sx of [-1, 1]) {
      const cx = sx * .4 + f.lx * .06, cy = -.12 + f.sag + f.ly * .05, c = clamp(Math.max(f.lid, f.bl), 0, 1), rx = .17 * (1 + .12 * f.wide);
      const ry = Math.max(.035, .22 * (1 + .25 * f.wide) * (1 - .35 * f.squint) * (1 - c)), ex = (x - cx) / rx, ey = (y - cy) / ry; let e = ex * ex + ey * ey <= 1 ? 1 : 0;
      if (f.arc > .02) { const ax = (x - cx) / .19, yy = cy + .08 - .2 * (1 - ax * ax); e = Math.max(e * (1 - f.arc), Math.abs(ax) <= 1 && Math.abs(y - yy) < .07 ? f.arc : 0); } // yeux contents « ^ ^ »
      v = Math.max(v, e);
    }
    const mw = .3 + .08 * f.smile - .12 * f.open, ym = .4 + .22 * f.smile * (1 - (x / mw) ** 2);
    if (Math.abs(x) < mw && y >= ym - .055 && y <= ym + .055 + f.open * .22 + b * .2) v = 1;
    return v;
  }
  const say = (s) => { msg = s; msgAt = performance.now() / 1000; };
  const vol = (d) => { sys.volume = clamp(sys.volume + d, 0, 1); sys.muted = false; paintCC(); sysCall("set_volume", { level: sys.volume }); say("Volume " + Math.round(sys.volume * 100) + " %"); };
  const nextWp = () => { const l = ["", ...allWps().map((w) => w.id)], i = l.indexOf(store.get("wallpaper", "")); store.set("wallpaper", l[(i + 1) % l.length]); applyWallpaper(); renderWps(); say(store.get("wallpaper", "") ? "Fond d’écran changé" : "Fond animé"); };
  // — séquenceur 16 pas (grosse caisse / caisse claire / charleston) : synthèse WebAudio, motif et tempo sauvegardés
  if (!Array.isArray(wd.seq) || wd.seq.length !== 3 || wd.seq.some((r) => !Array.isArray(r) || r.length !== 16)) wd.seq = [[1,0,0,0,1,0,0,0,1,0,0,0,1,0,0,0], [0,0,0,0,1,0,0,0,0,0,0,0,1,0,0,0], [0,0,1,0,0,0,1,0,0,0,1,0,0,0,1,0]];
  const P4 = (k, s, h) => [k, s, h].map((r) => r.split("").map(Number)), okp = (p) => Array.isArray(p) && p.length === 3 && p.every((r) => Array.isArray(r) && r.length === 16);
  if (!Array.isArray(wd.pats) || wd.pats.length !== 4 || !wd.pats.every(okp)) wd.pats = [wd.seq, P4("1001001010010010", "0000100000001000", "1010101010101011"), P4("1000100010001000", "0000100000001000", "0010001000100010"), P4("1000000110100000", "0000100000001001", "1111111111111111")];
  wd.cur = clamp(wd.cur | 0, 0, 3); wd.seq = wd.pats[wd.cur];
  wd.bpm = clamp(wd.bpm | 0 || 100, 60, 180); wd.pane = wd.pane === 1 ? 1 : 0; wd.run = false;
  let ac = null, mg = null, noise = null, timer = 0, nextT = 0, stepI = 0; const sq = [];
  const seqVoice = (r, at) => {
    const g = ac.createGain(); g.connect(mg);
    if (r === 0) { const o = ac.createOscillator(); o.frequency.setValueAtTime(150, at); o.frequency.exponentialRampToValueAtTime(45, at + .12); g.gain.setValueAtTime(.9, at); g.gain.exponentialRampToValueAtTime(.001, at + .25); o.connect(g); o.start(at); o.stop(at + .27); return; }
    const n = ac.createBufferSource(), f = ac.createBiquadFilter(); n.buffer = noise; f.type = r === 1 ? "bandpass" : "highpass"; f.frequency.value = r === 1 ? 1800 : 7500; n.connect(f); f.connect(g);
    g.gain.setValueAtTime(r === 1 ? .5 : .22, at); g.gain.exponentialRampToValueAtTime(.001, at + (r === 1 ? .16 : .05)); n.start(at); n.stop(at + .2);
    if (r === 1) { const o = ac.createOscillator(); o.type = "triangle"; o.frequency.value = 190; o.connect(g); o.start(at); o.stop(at + .1); }
  };
  const seqStop = () => { wd.run = false; clearInterval(timer); timer = 0; sq.length = 0; };
  const seqStart = () => {
    try { ac = ac || new AudioContext(); } catch { say("Audio indisponible"); return; }
    if (!mg) { mg = ac.createGain(); mg.gain.value = .55; mg.connect(ac.destination); const len = (ac.sampleRate * .3) | 0; noise = ac.createBuffer(1, len, ac.sampleRate); const d = noise.getChannelData(0); for (let i = 0; i < len; i++) d[i] = Math.random() * 2 - 1; }
    ac.resume(); wd.run = true; stepI = 0; nextT = ac.currentTime + .06;
    timer = setInterval(() => { // ordonnanceur : programme les notes 120 ms à l'avance (précis même si l'image saccade)
      if (!box.isConnected) { seqStop(); return; }
      while (nextT < ac.currentTime + .12) { const i = stepI % 16; for (let r = 0; r < 3; r++) if (wd.seq[r][i]) seqVoice(r, nextT); sq.push({ at: nextT, i }); nextT += 60 / wd.bpm / 4; stepI++; }
      while (sq.length > 40) sq.shift();
    }, 25);
  };
  function drawSeq(x, y, w, h) {
    const ink = css("--ink"), mute = css("--mute"), acc = pal.acc, ff = mono(), bh = Math.min(18, h * .3), cur = wd.run && ac ? (sq.filter((e) => e.at <= ac.currentTime).pop() || { i: -1 }).i : -1;
    ctx.font = "11px " + ff; ctx.textBaseline = "middle";
    rr(ctx, x, y, bh * 1.6, bh, 6); ctx.fillStyle = wd.run ? acc : "rgba(255,255,255,.16)"; ctx.fill(); ctx.fillStyle = wd.run ? css("--bg") : ink; ctx.textAlign = "center"; ctx.fillText(wd.run ? "■" : "▶", x + bh * .8, y + bh / 2 + 1);
    S.hit(x, y, bh * 1.6, bh, () => (wd.run ? seqStop() : seqStart()), wd.run ? "Arrêter le séquenceur" : "Lire le motif");
    ctx.textAlign = "left"; ctx.fillStyle = mute; ctx.fillText(String(wd.bpm), x + bh * 1.6 + 6, y + bh / 2 + 1);
    const px0 = x + bh * 1.6 + 34; "ABCD".split("").forEach((L, k) => { ctx.fillStyle = wd.cur === k ? acc : mute; ctx.textAlign = "center"; ctx.fillText(L, px0 + k * 15 + 6, y + bh / 2 + 1); S.hit(px0 + k * 15, y, 13, bh, () => { wd.cur = k; wd.seq = wd.pats[k]; save(); }, "Motif " + L); });
    ctx.fillStyle = ink; ctx.fillText("↻", px0 + 66, y + bh / 2 + 1); S.hit(px0 + 59, y, 14, bh, () => { const q = (i, m2, a, b) => (Math.random() < (i % m2 === 0 ? a : b) ? 1 : 0); wd.seq.forEach((r, ri) => { for (let i = 0; i < 16; i++) r[i] = ri === 0 ? q(i, 4, .85, .12) : ri === 1 ? q(i + 4, 8, .9, .1) : q(i, 2, .85, .35); }); save(); }, "Motif aléatoire");
    [["−", -5], ["+", 5]].forEach(([g, d], k) => { const bx = x + w - (2 - k) * (bh + 3) + 3; rr(ctx, bx, y, bh, bh, 6); ctx.fillStyle = "rgba(255,255,255,.16)"; ctx.fill(); ctx.fillStyle = ink; ctx.textAlign = "center"; ctx.fillText(g, bx + bh / 2, y + bh / 2 + 1);
      S.hit(bx, y, bh, bh, () => { wd.bpm = clamp(wd.bpm + d, 60, 180); save(); }, "Tempo " + (d > 0 ? "+" : "−") + "5"); });
    const gy = y + bh + 6, ch = (h - bh - 6 - 4) / 3, cw = (w - 39) / 16;
    for (let r = 0; r < 3; r++) for (let i = 0; i < 16; i++) {
      const cx = x + i * (cw + 2) + Math.floor(i / 4) * 3, cy = gy + r * (ch + 2), on = wd.seq[r][i];
      rr(ctx, cx, cy, cw, ch, 3); ctx.fillStyle = on ? acc : "rgba(255,255,255,.1)"; ctx.globalAlpha = on ? (i === cur ? 1 : .8) : 1; ctx.fill(); ctx.globalAlpha = 1;
      if (i === cur) { ctx.strokeStyle = ink; ctx.lineWidth = 1.4; rr(ctx, cx - .5, cy - .5, cw + 1, ch + 1, 3); ctx.stroke(); }
      S.hit(cx, cy, cw, ch, () => { wd.seq[r][i] = on ? 0 : 1; save(); }, ["Grosse caisse", "Caisse claire", "Charleston"][r] + " · pas " + (i + 1));
    }
  }
  const PADS = [
    { g: "⏮", n: "Piste précédente", f: () => mediaCtl("prev") },
    { g: "⏯", n: "Lecture / pause", f: () => mediaCtl("toggle"), on: () => media.playing },
    { g: "⏭", n: "Piste suivante", f: () => mediaCtl("next") },
    { g: "🔇", n: "Muet", f: () => { sys.muted = !sys.muted; paintCC(); sysCall("set_mute", { muted: sys.muted }); say(sys.muted ? "Son coupé" : "Son rétabli"); }, on: () => sys.muted },
    { g: "−", n: "Volume −", f: () => vol(-.1) },
    { g: "+", n: "Volume +", f: () => vol(.1) },
    { g: "⏲", n: "Minuteur (durée réglée dans l’île)", f: () => { $("islGo").click(); say(tm.run ? "Minuteur lancé" : "Minuteur en pause"); }, on: () => tm.run },
    { g: "✨", n: "Thème surprise", f: () => { surprise(); say("Thème surprise"); } },
    { g: "◐", n: "Thème suivant", f: () => { $("themeBtn").click(); say("Thème : " + document.body.dataset.theme); } },
    { g: "▣", n: "Fond d’écran suivant", f: nextWp },
    { g: "⌁", n: "Wi-Fi activé / coupé", f: () => $("tWifi").click(), on: () => sys.wifi },
    { g: "✦", n: "Assistant IA", f: () => openAI() },
  ];
  const set = (x, y, w) => { const gx = Math.round(((x + 1) / 2) * (N - 1)), gy = Math.round(((y + 1) / 2) * (N - 1)); if (gx >= 0 && gx < N && gy >= 0 && gy < N) I[gy * N + gx] = Math.max(I[gy * N + gx], w); };
  function fill(t) {
    I.fill(0); const p = wd.prog, b = (level(0, 32, t) + level(1, 32, t) + level(2, 32, t)) / 3;
    if (p === 3) { // tore filaire
      const a = t * .7, c = Math.cos(a), s = Math.sin(a), c2 = Math.cos(a * .6), s2 = Math.sin(a * .6);
      for (let u = 0; u < 28; u++) for (let v = 0; v < 14; v++) {
        const th = (u / 28) * TAU, ph = (v / 14) * TAU, R = .6 + .1 * b, r = .26 + .08 * b, q = R + r * Math.cos(ph);
        const x = q * Math.cos(th), y = q * Math.sin(th), z = r * Math.sin(ph), y1 = y * c2 - z * s2, z1 = y * s2 + z * c2;
        set((x * c + z1 * s) * .95, y1 * .95, .8);
      }
    } else if (p === 4) { // horloge
      const d = new Date(), h = ((d.getHours() % 12) + d.getMinutes() / 60) / 12 * TAU, m = (d.getMinutes() + d.getSeconds() / 60) / 60 * TAU, s = d.getSeconds() / 60 * TAU;
      for (let k = 0; k < 12; k++) { const a = (k / 12) * TAU; set(Math.sin(a) * .92, -Math.cos(a) * .92, k % 3 ? .35 : .9); }
      const hand = (a, l, w) => { for (let k = 0; k <= l * 24; k++) set(Math.sin(a) * (k / 24), -Math.cos(a) * (k / 24), w); };
      hand(h, .5, 1); hand(m, .78, .8); hand(s, .88, .4);
    } else if (p === 5) { // texte défilant
      og.fillStyle = "#000"; og.fillRect(0, 0, N, N); og.fillStyle = "#fff"; og.font = "bold 15px " + mono(); og.textBaseline = "middle";
      const str = (media.active ? media.title + " · " + media.artist : "SIGNAL/01 · FAMILIAR") + "     ", w = og.measureText(str).width || 100;
      og.fillText(str + str, -((performance.now() / 1000 * 9) % w), N / 2);
      const d = og.getImageData(0, 0, N, N).data; for (let k = 0; k < N * N; k++) I[k] = d[k * 4] > 100 ? 1 : 0;
    } else for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
      const x = (i / (N - 1)) * 2 - 1, y = (j / (N - 1)) * 2 - 1, r = Math.hypot(x, y); let v = 0;
      if (p === 0) { v = faceCell(x, y, b); // visage vivant (voir think / faceCell)
      } else if (p === 1) { const r0 = .25 + .6 * Math.pow(b, 1.2); v = Math.max(0, 1 - Math.abs(r - r0) / .16); }
      else v = Math.max(0, Math.sin(r * 13 - t * 5)) * (1 - r * .55);
      I[j * N + i] = v;
    }
  }
  return (t) => {
    if (!S.fit()) return; const dt = Math.min(.1, t - lt); lt = t;
    const W = S.W, H = S.H, ink = css("--ink"), mute = css("--mute"), acc = pal.acc, ff = mono(), live = musicOn(), m = 18, top = 36, now = performance.now() / 1000;
    ctx.clearRect(0, 0, W, H);
    // — châssis : dégradé, métal brossé, biseau, vis
    const body = ctx.createLinearGradient(0, 0, 0, H); body.addColorStop(0, "rgba(255,255,255,.10)"); body.addColorStop(.5, "rgba(255,255,255,.02)"); body.addColorStop(1, "rgba(0,0,0,.30)");
    rr(ctx, 0, 0, W, H, 22); ctx.fillStyle = body; ctx.fill(); ctx.fillStyle = ctx.createPattern(grain(), "repeat"); ctx.fill();
    ctx.lineWidth = 1; ctx.strokeStyle = "rgba(255,255,255,.2)"; rr(ctx, 1.5, 1.5, W - 3, H - 3, 21); ctx.stroke(); ctx.strokeStyle = "rgba(0,0,0,.35)"; rr(ctx, 3.5, 3.5, W - 7, H - 7, 19); ctx.stroke();
    for (const [sx, sy] of [[11, 11], [W - 11, 11], [11, H - 11], [W - 11, H - 11]]) {
      ctx.fillStyle = "rgba(255,255,255,.14)"; ctx.beginPath(); ctx.arc(sx, sy, 3.6, 0, TAU); ctx.fill(); ctx.strokeStyle = "rgba(0,0,0,.45)"; ctx.stroke();
      ctx.beginPath(); ctx.moveTo(sx - 2, sy + 1); ctx.lineTo(sx + 2, sy - 1); ctx.stroke();
    }
    ctx.textBaseline = "middle"; ctx.textAlign = "left"; ctx.font = "600 11px " + ff; ctx.fillStyle = mute; ctx.fillText("SIGNAL/01", m + 4, 20);
    const aiC = FACE.ai === "ok" ? "#34d399" : FACE.ai === "busy" ? acc : FACE.ai === "off" ? "#d83c30" : mute; ctx.fillStyle = aiC; ctx.beginPath(); ctx.arc(m + 90, 20, 3.2, 0, TAU); ctx.fill(); ctx.fillStyle = mute; ctx.fillText("IA", m + 98, 20);
    S.hit(m + 80, 10, 40, 20, () => openAI(), "Assistant IA (Alt + Espace) : " + ({ ok: "connecté", busy: "réfléchit", off: "hors ligne" }[FACE.ai] || "non configuré"));
    const txt = now - msgAt < 1.6 ? msg : S.hover; if (txt) { ctx.textAlign = "right"; ctx.fillStyle = now - msgAt < 1.6 ? acc : ink; ctx.fillText(txt, W - m - 4, 20); }
    // — fenêtre du visage (matrice de points rétro-éclairée)
    const es = Math.min(H - top - 36, W * .32), ex = m, ey = top, pitch = es / N;
    const r0 = S.cv.getBoundingClientRect(), tx = clamp((mouse.x - (r0.left + ex + es / 2)) / (innerWidth * .35), -1, 1), ty = clamp((mouse.y - (r0.top + ey + es / 2)) / (innerHeight * .35), -1, 1);
    think(t, dt, now, tx, ty); fill(t);
    rr(ctx, ex - 7, ey - 7, es + 14, es + 14, 18); ctx.fillStyle = "rgba(0,0,0,.5)"; ctx.fill(); ctx.strokeStyle = "rgba(255,255,255,.12)"; ctx.stroke();
    ctx.fillStyle = wd.prog === 0 && F.mood === "alert" ? "#d83c30" : acc;
    for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
      const x = (i / (N - 1)) * 2 - 1, y = (j / (N - 1)) * 2 - 1; if (Math.hypot(x, y) > 1.03) continue;
      const v = Math.min(1, I[j * N + i]), cx = ex + (i + .5) * pitch, cy = ey + (j + .5) * pitch;
      ctx.globalAlpha = .08 + .92 * v; ctx.beginPath(); ctx.arc(cx, cy, pitch * .34, 0, TAU); ctx.fill();
      if (v > .5) { ctx.globalAlpha = .16 * v; ctx.beginPath(); ctx.arc(cx, cy, pitch * .62, 0, TAU); ctx.fill(); }
    }
    ctx.globalAlpha = 1; const cyc = () => { wd.prog = (wd.prog + 1) % 6; save(); };
    S.hit(ex, ey, es, es, () => { if (wd.prog === 0) { F.amusedUntil = now + 1.4; } else cyc(); }, wd.prog === 0 ? FACE_HOVER : "Changer d’expression"); S.hit(ex, ey + es + 6, es, 24, cyc, "Changer d’expression");
    ctx.fillStyle = ink; ctx.textAlign = "center"; ctx.font = "600 11px " + ff; ctx.fillText(PR[wd.prog], ex + es / 2, ey + es + 20);
    // — cassette
    const x0 = ex + es + 24, rw = W - x0 - m, ch = (H - top - m) * .5;
    ctx.strokeStyle = ink; ctx.globalAlpha = .45; ctx.lineWidth = 1.5; rr(ctx, x0, top, rw, ch, 12); ctx.stroke(); ctx.globalAlpha = 1;
    ctx.textAlign = "left"; ctx.fillStyle = mute; ctx.font = "11px " + ff;
    const title = media.active ? (media.artist ? media.title + " — " + media.artist : media.title) : "SIGNAL C-60"; ctx.fillText(title.slice(0, Math.max(8, Math.floor(rw / 7))), x0 + 12, top + 14);
    const wx = x0 + rw * .14, wy = top + ch * .3, ww = rw * .72, wh = ch * .6, cy = wy + wh / 2, c1 = wx + ww * .26, c2 = wx + ww * .74;
    const pos = media.duration > 0 ? Math.min(1, (media.position + (media.playing ? (performance.now() - mediaAt) / 1000 : 0)) / media.duration) : (t % 90) / 90;
    ctx.globalAlpha = .4; rr(ctx, wx, wy, ww, wh, 8); ctx.stroke(); ctx.globalAlpha = 1;
    if (live) ang += dt * 2.4;
    const rMin = wh * .2, rMax = wh * .47, r1 = rMin + (rMax - rMin) * (1 - pos), r2 = rMin + (rMax - rMin) * pos;
    for (const [cx, r] of [[c1, r1], [c2, r2]]) {
      ctx.fillStyle = acc; ctx.globalAlpha = .22; ctx.beginPath(); ctx.arc(cx, cy, r, 0, TAU); ctx.fill(); ctx.globalAlpha = .9;
      ctx.strokeStyle = ink; ctx.lineWidth = 1.5; ctx.beginPath(); ctx.arc(cx, cy, rMin * .62, 0, TAU); ctx.stroke(); ctx.beginPath();
      for (let k = 0; k < 6; k++) { const a = ang + (k / 6) * TAU; ctx.moveTo(cx + Math.cos(a) * rMin * .18, cy + Math.sin(a) * rMin * .18); ctx.lineTo(cx + Math.cos(a) * rMin * .62, cy + Math.sin(a) * rMin * .62); }
      ctx.stroke();
    }
    ctx.globalAlpha = .7; ctx.strokeStyle = acc; ctx.beginPath(); ctx.moveTo(c1, cy + r1); ctx.lineTo(c2, cy + r2); ctx.stroke(); ctx.globalAlpha = 1;
    // — oscilloscope (phosphore)
    const y1 = top + ch + 12, lh = H - y1 - m, sw = rw * .4;
    ctx.fillStyle = "rgba(0,0,0,.4)"; rr(ctx, x0, y1, sw, lh, 10); ctx.fill(); ctx.strokeStyle = ink; ctx.globalAlpha = .12; ctx.lineWidth = 1; ctx.beginPath();
    for (let g = 1; g < 4; g++) { ctx.moveTo(x0, y1 + (lh * g) / 4); ctx.lineTo(x0 + sw, y1 + (lh * g) / 4); ctx.moveTo(x0 + (sw * g) / 4, y1); ctx.lineTo(x0 + (sw * g) / 4, y1 + lh); }
    ctx.stroke(); ctx.save(); rr(ctx, x0, y1, sw, lh, 10); ctx.clip(); ctx.strokeStyle = acc; ctx.lineWidth = 1.6;
    for (let pass = 0; pass < 3; pass++) {
      ctx.globalAlpha = [1, .35, .15][pass]; ctx.beginPath(); const tt = t - pass * .035;
      for (let px = 0; px <= sw; px += 3) { let s = 0; const u = px / sw; for (const k of [0, 2, 5, 9, 14]) s += level(k * 2, 32, tt) * Math.sin(u * (k + 2) * 3.1 + tt * (2 + k)); s = s / 2.6 + (live ? 0 : Math.sin(u * 9 + tt * 2) * .02);
        const py = y1 + lh / 2 - s * lh * .42; px ? ctx.lineTo(x0 + px, py) : ctx.moveTo(x0 + px, py); }
      ctx.stroke();
    }
    ctx.restore(); ctx.globalAlpha = 1;
    // — pavé de raccourcis : 4 colonnes, pads en caoutchouc, voyant allumé quand l’action est active
    const qx = x0 + sw + 12, qw = rw - sw - 12, cols = 4, rowsN = Math.ceil(PADS.length / cols), gap = 5, pw = (qw - gap * (cols - 1)) / cols, ph = Math.min(pw, (lh - gap * (rowsN - 1)) / rowsN);
    ctx.font = "9px " + ff; ctx.textAlign = "left"; ctx.textBaseline = "middle"; // onglets : pavé de raccourcis / séquenceur
    [["PAD", 0, 22], ["SÉQ 16", 1, 44]].forEach(([n, v, tw], k) => { const tx0 = qx + (k ? 30 : 0); ctx.fillStyle = (wd.pane === 1 ? 1 : 0) === v ? acc : mute; ctx.fillText(n, tx0, y1 - 6); S.hit(tx0 - 2, y1 - 13, tw, 12, () => { wd.pane = v; save(); }, v ? "Séquenceur 16 pas" : "Pavé de raccourcis"); });
    if (wd.pane === 1) drawSeq(qx, y1, qw, lh); else PADS.forEach((p, k) => {
      const px = qx + (k % cols) * (pw + gap), py = y1 + Math.floor(k / cols) * (ph + gap), act = p.on && p.on(), fl = clamp(1 - (now - (flash[k] || -9)) / .3, 0, 1);
      const pg = ctx.createLinearGradient(0, py, 0, py + ph); pg.addColorStop(0, `rgba(255,255,255,${.2 + .3 * fl})`); pg.addColorStop(1, `rgba(255,255,255,${.06 + .2 * fl})`);
      rr(ctx, px, py, pw, ph, 7); ctx.fillStyle = pg; ctx.fill(); ctx.strokeStyle = "rgba(255,255,255,.22)"; ctx.lineWidth = 1; ctx.stroke();
      if (fl) { ctx.globalAlpha = .55 * fl; ctx.fillStyle = acc; rr(ctx, px, py, pw, ph, 7); ctx.fill(); ctx.globalAlpha = 1; }
      ctx.textAlign = "center"; ctx.fillStyle = act ? acc : ink; ctx.font = Math.round(clamp(ph * .46, 10, 17)) + "px " + ff; ctx.fillText(p.g, px + pw / 2, py + ph / 2 + 1);
      if (act) { ctx.fillStyle = acc; ctx.beginPath(); ctx.arc(px + pw - 6, py + 6, 2.3, 0, TAU); ctx.fill(); }
      S.hit(px, py, pw, ph, () => { flash[k] = performance.now() / 1000; p.f(); }, p.n);
    });
    ctx.globalAlpha = 1;
  };
} };

/* ================= Calendrier : mois, événements créés ici, flux .ics (Google Agenda via l'adresse secrète iCal) ================= */
const CALM = { ver: 0 };
const dkey = (d) => d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate());
function icsDate(v) {
  const m = /^(\d{4})(\d\d)(\d\d)(?:T(\d\d)(\d\d)(\d\d)?(Z)?)?$/.exec(String(v).trim()); if (!m) return null;
  if (m[4] === undefined) return { d: new Date(+m[1], +m[2] - 1, +m[3]), all: true };
  return { d: m[7] ? new Date(Date.UTC(+m[1], +m[2] - 1, +m[3], +m[4], +m[5])) : new Date(+m[1], +m[2] - 1, +m[3], +m[4], +m[5]), all: false };
}
function icsParse(txt) { // VEVENT : DTSTART, SUMMARY, RRULE simple (DAILY / WEEKLY / MONTHLY / YEARLY, INTERVAL, COUNT, UNTIL)
  const out = []; let e = null;
  for (const L of String(txt).replace(/\r/g, "").replace(/\n[ \t]/g, "").split("\n")) {
    if (L === "BEGIN:VEVENT") e = {};
    else if (L === "END:VEVENT") { if (e && e.start) out.push(e); e = null; }
    else if (e) {
      const k = L.indexOf(":"); if (k < 0) continue; const name = L.slice(0, k).split(";")[0].toUpperCase(), val = L.slice(k + 1);
      if (name === "DTSTART") e.start = icsDate(val); else if (name === "RRULE") e.rr = val;
      else if (name === "SUMMARY") e.title = val.replace(/\\(.)/g, (q, c) => (c === "n" || c === "N" ? " " : c));
    }
  }
  return out;
}
function icsExpand(evs, from, to) {
  const out = [];
  for (const e of evs) {
    const push = (d) => { if (d >= from && d <= to) out.push({ d: dkey(d), t: e.start.all ? "" : pad(d.getHours()) + ":" + pad(d.getMinutes()), title: (e.title || "(sans titre)").slice(0, 120) }); };
    if (!e.rr) { push(e.start.d); continue; }
    const r = Object.fromEntries(e.rr.split(";").map((p) => p.split("="))), step = +r.INTERVAL || 1, until = r.UNTIL ? icsDate(r.UNTIL) : null, max = +r.COUNT || 1e9, cur = new Date(e.start.d);
    for (let g = 0, n = 0; g < 900 && n < max; g++, n++) {
      if ((until && cur > until.d) || cur > to) break; push(new Date(cur));
      if (r.FREQ === "DAILY") cur.setDate(cur.getDate() + step); else if (r.FREQ === "WEEKLY") cur.setDate(cur.getDate() + 7 * step);
      else if (r.FREQ === "MONTHLY") cur.setMonth(cur.getMonth() + step); else if (r.FREQ === "YEARLY") cur.setFullYear(cur.getFullYear() + step); else break;
    }
  }
  return out;
}
const calLocal = () => { const v = rawGet("calEvents", []); return Array.isArray(v) ? v : []; };
const calFeeds = () => { const v = rawGet("calFeeds", []); return Array.isArray(v) ? v : []; };
async function calFetch(url) {
  url = String(url).trim().replace(/^webcal:\/\//i, "https://"); if (!/^https:\/\//i.test(url)) throw "L’adresse doit commencer par https:// (ou webcal://).";
  return tauri ? await invoke("fetch_text", { url }) : await (await fetch(url)).text();
}
function calStore(feed, txt) { // garde les occurrences de -90 à +400 jours (léger, lisible hors ligne)
  const now = new Date(), items = icsExpand(icsParse(txt), new Date(now.getTime() - 90 * 864e5), new Date(now.getTime() + 400 * 864e5));
  if (!items.length && !/BEGIN:VCALENDAR/.test(txt)) throw "Ce n’est pas un calendrier .ics valide.";
  feed.items = items.slice(0, 1500); feed.at = Date.now();
}
async function calRefresh(force) {
  const fs = calFeeds(); let ch = false;
  for (const f of fs) { if (!f.url || (!force && Date.now() - (f.at || 0) < 30 * 6e4)) continue; try { calStore(f, await calFetch(f.url)); f.err = ""; } catch (e) { f.err = String(e).slice(0, 90); } ch = true; }
  if (ch) { rawSet("calFeeds", fs); CALM.ver++; }
}
const CALENDAR = { name: "Calendrier", w: 2, h: 2, mount(box) {
  box.classList.add("calw"); const head = el("div", "cal-h"), body = el("div", "cal-b"); box.append(head, body);
  const now0 = new Date(); let ym = now0.getFullYear() * 12 + now0.getMonth(), view = "grid", sel = dkey(now0), seen = "", msg = "";
  const evOf = () => { const map = {}, add = (x, src, id) => (map[x.d] = map[x.d] || []).push({ ...x, src, id });
    for (const x of calLocal()) add(x, "local", x.id); for (const f of calFeeds()) for (const x of f.items || []) add(x, f.name || "flux"); for (const x of rawGet("todos", [])) if (x && x.d && !x.done) add({ d: x.d, t: "", title: "☐ " + x.t }, "tâche");
    for (const k in map) map[k].sort((a, b) => (a.t || "").localeCompare(b.t || "")); return map; };
  const btn = (txt, f, label, cls) => { const b = el("button", cls || "", txt); b.type = "button"; b.setAttribute("aria-label", label || txt); b.onclick = f; return b; };
  function paint() {
    head.replaceChildren(); body.replaceChildren(); const map = evOf(), Y = Math.floor(ym / 12), M = ym % 12, today = dkey(new Date());
    const title = new Date(Y, M, 1).toLocaleDateString(undefined, Y === new Date().getFullYear() ? { month: "long" } : { month: "short", year: "numeric" });
    if (view === "grid") {
      head.append(btn("‹", () => { ym--; paint(); }, "Mois précédent"), el("b", "", title), btn("›", () => { ym++; paint(); }, "Mois suivant"), el("span", "sp"), btn("＋", () => { view = "day"; sel = today; paint(); }, "Ajouter un événement"), btn("⚙", () => { view = "feeds"; msg = ""; paint(); }, "Connecter un calendrier"));
      const g = el("div", "cal-g"); for (const d of ["L", "M", "M", "J", "V", "S", "D"]) g.append(el("i", "", d));
      const first = (new Date(Y, M, 1).getDay() + 6) % 7, nd = new Date(Y, M + 1, 0).getDate();
      for (let k = 0; k < first; k++) g.append(el("span"));
      for (let d = 1; d <= nd; d++) { const key = Y + "-" + pad(M + 1) + "-" + pad(d), n = (map[key] || []).length, b = el("button", (key === today ? "today " : "") + (n ? "has" : ""), String(d)); b.type = "button";
        b.title = n ? map[key].map((x) => (x.t ? x.t + " " : "") + x.title).join("\n") : "Ajouter un événement ce jour"; b.onclick = () => { sel = key; view = "day"; paint(); }; g.append(b); }
      body.append(g);
    } else if (view === "day") {
      const dd = new Date(sel + "T12:00:00");
      head.append(btn("‹", () => { view = "grid"; paint(); }, "Retour au mois"), el("b", "", dd.toLocaleDateString(undefined, { weekday: "long", day: "numeric", month: "long" })));
      const ul = el("ul", "cal-l"), L = map[sel] || []; if (!L.length) ul.append(el("li", "none", "Aucun événement"));
      for (const x of L) { const li = el("li"); li.append(el("span", "t", x.t || "jour"), el("span", "n", x.title)); li.title = x.src === "local" ? "Créé ici" : "Source : " + x.src;
        if (x.src === "local") li.append(btn("✕", () => { rawSet("calEvents", calLocal().filter((q) => q.id !== x.id)); CALM.ver++; }, "Supprimer " + x.title, "xb")); ul.append(li); }
      const f = el("div", "cal-f"), ti = el("input"), tt = el("input"); ti.placeholder = "Nouvel événement"; ti.maxLength = 120; tt.type = "time"; tt.setAttribute("aria-label", "Heure");
      const add = () => { const t = ti.value.trim(); if (!t) { ti.focus(); return; } rawSet("calEvents", [...calLocal(), { id: "e" + Date.now(), d: sel, t: tt.value, title: t }].slice(-500)); CALM.ver++; };
      ti.onkeydown = (e) => { if (e.key === "Enter") add(); }; f.append(ti, tt, btn("Ajouter", add, "Ajouter l’événement", "go")); body.append(ul, f);
    } else {
      head.append(btn("‹", () => { view = "grid"; paint(); }, "Retour au mois"), el("b", "", "Calendriers connectés"));
      const ul = el("ul", "cal-l"), fs = calFeeds(); if (!fs.length) ul.append(el("li", "none", "Aucun flux connecté"));
      fs.forEach((f) => { const li = el("li"); li.append(el("span", "n", (f.name || "flux") + " · " + (f.err ? "erreur : " + f.err : (f.items || []).length + " évén.")), btn("✕", () => { rawSet("calFeeds", calFeeds().filter((q) => q.id !== f.id)); CALM.ver++; }, "Retirer " + f.name, "xb")); ul.append(li); });
      const u = el("input"), n = el("input"), f = el("div", "cal-f"); u.placeholder = "Adresse .ics (Google Agenda : adresse secrète iCal)"; n.placeholder = "Nom"; n.maxLength = 30; n.style.maxWidth = "28%";
      const file = el("input"); file.type = "file"; file.accept = ".ics,text/calendar"; file.hidden = true;
      const say = (t) => { msg = t; const p = body.querySelector(".hint"); if (p) p.textContent = t; };
      const link = async () => { try { say("Connexion…"); const fd = { id: "f" + Date.now(), name: n.value.trim() || "Agenda", url: u.value.trim() }; calStore(fd, await calFetch(fd.url)); rawSet("calFeeds", [...calFeeds(), fd]); msg = ""; CALM.ver++; } catch (e) { say(String(e).slice(0, 140) + (tauri ? "" : " (dans un navigateur, le site peut refuser : utilisez l’import de fichier)")); } };
      file.onchange = async () => { const fl = file.files[0]; if (!fl) return; try { const fd = { id: "f" + Date.now(), name: fl.name.replace(/\.ics$/i, "").slice(0, 30), url: "" }; calStore(fd, await fl.text()); rawSet("calFeeds", [...calFeeds(), fd]); msg = ""; CALM.ver++; } catch (e) { say(String(e)); } };
      f.append(n, u, btn("Connecter", link, "Connecter le calendrier", "go")); const f2 = el("div", "cal-f"); f2.append(btn("Importer un fichier .ics", () => file.click(), "Importer un fichier .ics"), btn("Actualiser", () => calRefresh(true), "Actualiser les flux"), file);
      body.append(ul, f, f2, el("p", "hint", msg));
    }
  }
  calRefresh(false); setInterval(() => calRefresh(false), 10 * 6e4);
  return () => { const k = dkey(new Date()) + "|" + CALM.ver; if (k === seen) return; seen = k; paint(); };
} };

/* ================= familiar-tty : boot simulé + 5 espaces (fetch, cava, life, orb, rain) ================= */
const TTY = { name: "familiar-tty", w: 5, h: 3, mount(box, wd) {
  const S = surface(box), ctx = S.ctx, WS = ["sh", "fetch", "cava", "life", "orb", "rain"]; if (wd.v !== 2) { wd.v = 2; wd.ws = 0; } wd.ws = wd.ws | 0; box.tabIndex = 0;
  const BOOT = ["familiar-tty 0.5 — démarrage", "[ ok ] montage du bureau", "[ ok ] compositeur : verre dépoli", "[ ok ] audio : analyse du spectre", "[ ok ] réseau : flux de marché", "[ ok ] modules : signal/01 marche calendrier tty", "", "login: familiar", "Bienvenue. Tapez « aide » dans l’onglet sh."];
  let t0 = performance.now() / 1000; const BT = BOOT.length * .16 + .4; let life = null, lcols = 0, lrows = 0, lnext = 0, gen = 0, drops = [], lt = 0, key = "";
  const select = (i) => { wd.ws = i; life = null; drops = []; save(); box.focus({ preventScroll: true }); };
  box.addEventListener("pointerdown", () => { box.focus({ preventScroll: true }); if (performance.now() / 1000 - t0 < BT) t0 = -1e3; }); // clic = passer le démarrage
  const SH = { lines: ["familiar-tty · tapez « aide » pour voir les commandes."], input: "", hist: [], hi: -1, ver: 0 };
  const out = (...l) => { SH.lines.push(...l); if (SH.lines.length > 200) SH.lines.splice(0, SH.lines.length - 200); };
  const CMDS = {
    aide: ["aide — cette liste", "heure — date et heure", "theme [nom|suivant|surprise] — changer le thème", "fond [suivant|aucun] — fond d’écran", "musique [play|pause|suivant|precedent] — contrôle du lecteur", "volume [0-100] — régler le son", "muet — couper / rétablir le son", "minuteur [minutes] — lancer le minuteur", "note <texte> — ajouter une ligne aux Notes", "ouvre <appli> — lancer une application", "ia — ouvrir l’assistant", "ws <1-6> — changer d’espace", "clear — effacer l’écran"],
    heure: () => [new Date().toLocaleString("fr-FR", { dateStyle: "full", timeStyle: "medium" })],
    theme: (a) => { const k = (a[0] || "").toLowerCase(); if (!k) return ["thème : " + document.body.dataset.theme, "disponibles : " + [...THEMES, "perso"].join(", ")]; if (k === "surprise") { surprise(); return ["thème surprise appliqué"]; } if (k === "suivant") { $("themeBtn").click(); return ["thème : " + document.body.dataset.theme]; } if (![...THEMES, "perso"].includes(k)) return ["thème inconnu : " + k]; setTheme(k); paintStyle(); return ["thème : " + k]; },
    fond: (a) => { const k = (a[0] || "").toLowerCase(), l = ["", ...allWps().map((w) => w.id)], i = l.indexOf(store.get("wallpaper", "")); if (k === "aucun") store.set("wallpaper", ""); else store.set("wallpaper", l[(i + 1) % l.length]); applyWallpaper(); renderWps(); return [store.get("wallpaper", "") ? "fond d’écran changé" : "fond animé"]; },
    musique: (a) => { const m = { play: "toggle", pause: "toggle", suivant: "next", precedent: "prev", "précédent": "prev" }[(a[0] || "").toLowerCase()]; if (m) { mediaCtl(m); return ["ok"]; } return media.active ? [(media.playing ? "▶ " : "❚❚ ") + media.title + (media.artist ? " — " + media.artist : "")] : ["aucune musique détectée"]; },
    volume: (a) => { const n = parseInt(a[0], 10); if (isFinite(n)) { sys.volume = clamp(n, 0, 100) / 100; sys.muted = false; paintCC(); sysCall("set_volume", { level: sys.volume }); } return ["volume : " + Math.round(sys.volume * 100) + " %"]; },
    muet: () => { sys.muted = !sys.muted; paintCC(); sysCall("set_mute", { muted: sys.muted }); return [sys.muted ? "son coupé" : "son rétabli"]; },
    minuteur: (a) => { const n = parseInt(a[0], 10); if (isFinite(n) && n > 0) { tm.len = tm.rem = Math.min(600, n) * 60; tm.run = true; tm.end = Date.now() + tm.rem * 1000; paintIsland(); return ["minuteur : " + Math.min(600, n) + " min"]; } $("islGo").click(); return [tm.run ? "minuteur lancé" : "minuteur en pause"]; },
    note: (a) => { if (!a.length) return ["usage : note <texte>"]; const v = store.get("notes", ""); store.set("notes", (v ? v + "\n" : "") + a.join(" ")); document.querySelectorAll("textarea.note").forEach((t) => (t.value = store.get("notes", ""))); return ["ajouté aux Notes"]; },
    ouvre: (a) => { const q = a.join(" ").toLowerCase(); if (!q) return ["usage : ouvre <appli>"]; const f = apps.find((x) => x.name.toLowerCase() === q) || apps.find((x) => x.name.toLowerCase().includes(q)); if (!f) return ["aucune appli « " + q + " »"]; launch(f); return ["lancement : " + f.name]; },
    ia: () => { openAI(); return ["assistant ouvert"]; },
    ws: (a) => { const n = parseInt(a[0], 10); if (n >= 1 && n <= 6) { select(n - 1); return []; } return ["usage : ws <1-6>"]; },
    clear: () => { SH.lines.length = 0; return []; },
  };
  const run = (line) => {
    out("familiar@pc ~ $ " + line); const [c, ...a] = line.trim().split(/\s+/), f = CMDS[(c || "").toLowerCase()];
    if (!c) return; if (!f) { out("commande inconnue : " + c + " (tapez « aide »)"); return; }
    try { out(...(typeof f === "function" ? f(a) : f)); } catch { out("erreur"); }
  };
  box.addEventListener("keydown", (e) => {
    if (e.ctrlKey || e.metaKey) return;
    if (e.altKey) { const n = +e.key; if (n >= 1 && n <= 6) { e.preventDefault(); select(n - 1); } return; }
    if (wd.ws !== 0) { const n = +e.key; if (n >= 1 && n <= 6) select(n - 1); return; }
    if (e.key === "Enter") { SH.hist.unshift(SH.input); SH.hi = -1; run(SH.input); SH.input = ""; }
    else if (e.key === "Backspace") SH.input = SH.input.slice(0, -1);
    else if (e.key === "Escape") SH.input = "";
    else if (e.key === "ArrowUp") { SH.hi = Math.min(SH.hist.length - 1, SH.hi + 1); SH.input = SH.hist[SH.hi] || ""; }
    else if (e.key === "ArrowDown") { SH.hi = Math.max(-1, SH.hi - 1); SH.input = SH.hist[SH.hi] || ""; }
    else if (e.key === "Tab") { const m = Object.keys(CMDS).filter((k) => k.startsWith(SH.input.toLowerCase())); if (m.length === 1) SH.input = m[0] + " "; }
    else if (e.key.length === 1) SH.input += e.key; else return;
    e.preventDefault(); SH.ver++;
  });
  const LOGO = ["    ▄▄▄▄▄▄    ", "  ▄████▌  ▐▄  ", " ██████▌    ▐ ", " ██████▌    ▐ ", "  ▀████▌  ▐▀  ", "    ▀▀▀▀▀▀    "];
  return (t) => {
    if (!S.fit()) return; const dt = Math.min(.1, t - lt); lt = t; const now = performance.now() / 1000 - t0, ff = mono(), fs = clamp(S.H / 15, 10, 14);
    ctx.font = fs + "px " + ff; const cw = ctx.measureText("M").width || 8, lh = fs * 1.35, W = S.W, H = S.H, cols = Math.floor((W - 20) / cw), rows = Math.floor((H - 12) / lh), ox = 10, oy = 8;
    const booting = now < BT, ws = wd.ws;
    if (!booting && ws <= 1) { const k = [W, H, ws, Math.floor(t * (ws === 0 ? 2 : 1)), pal.acc, S.dirty, SH.ver].join("|"); if (k === key) return; key = k; } else key = "";
    S.dirty = false; ctx.clearRect(0, 0, W, H); ctx.font = fs + "px " + ff; ctx.textBaseline = "middle"; ctx.textAlign = "left";
    const ink = css("--ink"), mute = css("--mute"), acc = pal.acc, put = (c, r, s, col, a = 1) => { ctx.globalAlpha = a; ctx.fillStyle = col; ctx.fillText(s, ox + c * cw, oy + (r + .5) * lh); ctx.globalAlpha = 1; };
    if (booting) { BOOT.forEach((l, i) => { if (now > i * .16) put(0, i, l, l.startsWith("[ ok") ? ink : acc); }); if (Math.floor(now * 3) % 2) put(0, Math.min(rows - 1, BOOT.length), "█", acc); return; }
    let c = 0; WS.forEach((n, i) => { const lb = " " + (i + 1) + ":" + n + " ", w = lb.length * cw; if (i === ws) { ctx.fillStyle = acc; ctx.globalAlpha = .25; ctx.fillRect(ox + c * cw, oy, w, lh); ctx.globalAlpha = 1; }
      put(c, 0, lb, i === ws ? ink : mute); const cc = c; S.hit(ox + cc * cw, oy, w, lh, () => select(i)); c += lb.length + 1; });
    const R0 = 2, RB = Math.max(3, rows - R0); put(0, 1, "─".repeat(cols), mute, .5);
    if (ws === 0) {
      const room = Math.max(1, rows - R0 - 1), view = SH.lines.slice(-room); view.forEach((l, i) => put(0, R0 + i, l.slice(0, cols), l.startsWith("familiar@pc") ? mute : ink));
      const pr = "familiar@pc ~ $ ", ln = (pr + SH.input).slice(-(cols - 1)); put(0, R0 + view.length, ln + (Math.floor(t * 2) % 2 ? "█" : " "), acc);
    } else if (ws === 1) {
      const info = ["familiar@pc", "─".repeat(11), "OS       " + ((navigator.userAgentData && navigator.userAgentData.platform) || navigator.platform || "?"), "Thème    " + document.body.dataset.theme, "Écran    " + innerWidth + "×" + innerHeight,
        "CPU      " + (navigator.hardwareConcurrency || "?") + " cœurs", "Session  " + Math.floor(performance.now() / 60000) + " min", "Musique  " + (media.active ? media.title.slice(0, 22) : "—")];
      LOGO.forEach((l, i) => put(0, R0 + 1 + i, l, acc)); info.forEach((l, i) => put(17, R0 + i, l, i === 0 ? acc : ink));
      [acc, ...pal.w, ink, mute].forEach((col, i) => { ctx.fillStyle = col; ctx.fillRect(ox + (17 + i * 3) * cw, oy + (R0 + 9) * lh, cw * 2.6, lh * .9); });
    } else if (ws === 2) {
      const nb = Math.max(4, Math.floor(cols / 2)), bw = cw * 1.6; ctx.fillStyle = acc;
      for (let i = 0; i < nb; i++) { const v = clamp(level(i, nb, t), 0, 1), h = Math.max(.3, v * (RB - 1)) * lh; ctx.globalAlpha = .45 + .55 * v; ctx.fillRect(ox + i * cw * 2, oy + (R0 + RB) * lh - h, bw, h); }
      ctx.globalAlpha = 1; put(0, rows - 1, musicOn() ? "cava · signal en direct" : "cava · lancez de la musique", mute);
    } else if (ws === 3) {
      if (!life || lcols !== cols || lrows !== RB) { lcols = cols; lrows = RB; life = new Uint8Array(cols * RB).map(() => (Math.random() < .3 ? 1 : 0)); gen = 0; }
      if (t > lnext) { lnext = t + .11; const nx = new Uint8Array(life.length); let pop = 0;
        for (let y = 0; y < RB; y++) for (let x = 0; x < cols; x++) { let n = 0; for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) if (dx || dy) n += life[((y + dy + RB) % RB) * cols + ((x + dx + cols) % cols)];
          const a = life[y * cols + x]; const v = n === 3 || (a && n === 2) ? 1 : 0; nx[y * cols + x] = v; pop += v; }
        life = nx; if (++gen > 300 || pop < 6) life = null; }
      if (life) { ctx.fillStyle = acc; for (let y = 0; y < RB; y++) for (let x = 0; x < cols; x++) if (life[y * cols + x]) ctx.fillRect(ox + x * cw + 1, oy + (R0 + y) * lh + 1, cw - 2, lh - 2); }
    } else if (ws === 4) {
      const asp = lh / cw, b = (level(0, 32, t) + level(1, 32, t)) / 2, sc = 1 + .12 * b, a = t * .6, lx = Math.cos(a), lz = Math.sin(a) * .6 + .5, ly = -.4, L = " .:-=+*#%@";
      for (let r = 0; r < RB; r++) for (let q = 0; q < cols; q++) {
        const y = ((r + .5 - RB / 2) / (RB / 2)) / sc, x = ((q + .5 - cols / 2) / ((RB / 2) * asp)) / sc, d2 = x * x + y * y; if (d2 > 1) continue;
        const z = Math.sqrt(1 - d2), li = clamp((x * lx + y * ly + z * lz) * .6 + .4, 0, 1); put(q, R0 + r, L[Math.floor(li * 9.99)], acc, .25 + .75 * li);
      }
    } else {
      if (drops.length !== cols) drops = Array.from({ length: cols }, () => ({ y: -Math.random() * RB, v: .25 + Math.random() * .7, n: 5 + Math.floor(Math.random() * 10) }));
      const G = "01ｱｲｳｴｵｶｷｸｹｺ░▒";
      drops.forEach((d, q) => { d.y += d.v * dt * 14; if (d.y - d.n > RB) { d.y = -Math.random() * 6; d.v = .25 + Math.random() * .7; }
        for (let k = 0; k < d.n; k++) { const r = Math.floor(d.y) - k; if (r < 0 || r >= RB) continue; put(q, R0 + r, G[(q * 7 + r * 13 + Math.floor(t * 4 + k)) % G.length], k ? acc : ink, k ? Math.max(.08, 1 - k / d.n) : 1); } });
    }
  };
} };
window.FPX = { signal01: SIGNAL, calendar: CALENDAR, tty: TTY };
window.FPXH = { surface, CALM, dkey, calLocal, calFeeds }; // utilitaires partagés avec widgets2.js et features.js
})();
