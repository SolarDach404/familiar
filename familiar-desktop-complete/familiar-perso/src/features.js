/* Familiar v0.7 — Palette Ctrl+K, Focus/Pomodoro, thème et profils automatiques, verrouillage, voix, personnalités et pouvoirs de l'IA, mimiques contextuelles. Chargé après extras.js. */
(() => {
"use strict";
const { surface, CALM, dkey, calLocal, calFeeds } = window.FPXH;
const $$ = (id) => document.getElementById(id), norm = (s) => String(s).toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
const mk = (t, c, x) => { const e = document.createElement(t); if (c) e.className = c; if (x != null) e.textContent = x; return e; };
const today = () => dkey(new Date()), hhmm = () => { const d = new Date(); return pad(d.getHours()) + ":" + pad(d.getMinutes()); };
const setTimer = (min) => { tm.len = min * 60; tm.rem = tm.len; tm.run = true; tm.end = Date.now() + tm.rem * 1000; paintIsland(); };

/* ---------- Focus / Pomodoro : 25 min + pause 5 (15 après 4 séances), séances comptées par jour ---------- */
const FOC = { on: false, phase: "work", n: 0 }; window.focusState = () => FOC;
const fstats = () => rawGet("focusStats", {});
function fphase(p) { FOC.phase = p; const m = p === "work" ? 25 : FOC.n % 4 === 0 ? 15 : 5; setTimer(m); document.body.classList.toggle("focus", p === "work"); toast((p === "work" ? "Focus : " : "Pause : ") + m + " min", 2500); paintFocusBtn(); }
function focusToggle() { if (FOC.on) { FOC.on = false; tm.run = false; document.body.classList.remove("focus"); paintIsland(); toast("Focus terminé · " + (fstats()[today()] || 0) + " séance(s) aujourd'hui", 3000); } else { FOC.on = true; FOC.n = 0; fphase("work"); } paintFocusBtn(); }
const fb = mk("button", "", "Focus"); fb.id = "islFocus"; fb.setAttribute("aria-label", "Mode Focus (Pomodoro)"); fb.onclick = (e) => { e.stopPropagation(); focusToggle(); };
const paintFocusBtn = () => { fb.textContent = FOC.on ? (FOC.phase === "work" ? "■ Focus" : "■ Pause") : "Focus" + ((fstats()[today()] || 0) ? " · " + fstats()[today()] : ""); };
$$("islAi").after(fb); fb.style.marginLeft = "6px"; paintFocusBtn();
setInterval(() => { if (!FOC.on) return; if (FOC.phase === "work" && window.faceMood) window.faceMood("focus", 2500);
  if (!tm.run && tm.rem === 0) { if (FOC.phase === "work") { FOC.n++; const s = fstats(); s[today()] = (s[today()] || 0) + 1; rawSet("focusStats", s); fphase("break"); } else fphase("work"); } }, 1000);

/* ---------- Verrouillage décoratif (horloge, date, météo) : ce n'est pas un verrou de sécurité ---------- */
const lock = mk("div"); lock.id = "lock"; lock.hidden = true; const lk = [mk("b"), mk("span"), mk("em")]; lock.append(...lk); lock.setAttribute("aria-label", "Écran de veille"); document.body.append(lock);
const lockPaint = () => { const d = new Date(); lk[0].textContent = hhmm(); lk[1].textContent = d.toLocaleDateString(undefined, { weekday: "long", day: "numeric", month: "long" }); lk[2].textContent = ($$("wx").textContent || "") + (media && media.playing ? "  ·  ♪ " + ($$("islTime").textContent || "").replace(/^♪\s*/, "") : ""); };
const lockOpen = () => { lockPaint(); lock.hidden = false; };
const lockClose = () => { lock.hidden = true; };
lock.onclick = lockClose; addEventListener("keydown", (e) => { if (!lock.hidden) { e.preventDefault(); lockClose(); } else if (e.ctrlKey && !e.altKey && e.code === "KeyL") { e.preventDefault(); lockOpen(); } }, true);
setInterval(() => { if (!lock.hidden) { lockPaint(); window.faceMood && window.faceMood("sleep", 3000); } }, 2000);

/* ---------- Palette de commandes Ctrl + K ---------- */
const kp = mk("div"); kp.id = "kp"; kp.hidden = true; const kpb = mk("div", "kp-box"), kin = mk("input"), kul = mk("ul"); kin.id = "kpIn"; kin.placeholder = "Appli, thème, commande, calcul… ou posez une question"; kin.setAttribute("aria-label", "Palette de commandes"); kul.setAttribute("role", "listbox");
kpb.append(kin, kul); kp.append(kpb); document.body.append(kp); let kitems = [], ksel = 0;
const click = (id) => () => $$(id).click();
function commands(q) {
  const L = [], add = (l, k, f, dyn) => L.push({ l, k, f, dyn });
  (typeof apps !== "undefined" ? apps : []).forEach((a) => add(a.name, "appli", () => launch(a)));
  [...THEMES].forEach((t) => add("Thème " + t, "thème", () => setTheme(t))); profiles.filter((p) => p.id !== curId).forEach((p) => add("Profil " + p.name, "profil", () => { rawSet("profile", p.id); location.reload(); }));
  add("Assistant IA", "Alt+Espace", () => openAI()); add(FOC.on ? "Arrêter le Focus" : "Démarrer le Focus (Pomodoro)", "focus", focusToggle); add("Verrouiller l'écran (veille)", "Ctrl+L", lockOpen);
  [5, 15, 25, 45].forEach((m) => add("Minuteur " + m + " min", "minuteur", () => setTimer(m))); add("Menu Démarrer", "Ctrl+Espace", () => openStart()); add("Style : thèmes et fonds", "réglages", click("styBtn")); add("Centre de contrôle", "réglages", click("ccBtn")); add("Modifier le bureau (widgets)", "édition", click("editBtn"));
  const t = /^(?:t[âa]che|todo)\s+(.+)/i.exec(q), n = /^note\s+(.+)/i.exec(q);
  if (t) add("Ajouter la tâche : " + t[1], "tâche", () => { rawSet("todos", [...(rawGet("todos", []) || []), { id: "t" + Date.now(), t: t[1].slice(0, 120), d: "", done: false }]); CALM.ver++; toast("Tâche ajoutée", 1500); }, 1);
  if (n) add("Ajouter à la note : " + n[1], "note", () => { store.set("notes", (store.get("notes", "") + "\n" + n[1]).trim()); const ta = document.querySelector("textarea.note"); if (ta) ta.value = store.get("notes", ""); toast("Note ajoutée", 1500); }, 1);
  if (/^[\d\s+\-*/().,%]+$/.test(q) && /\d/.test(q) && /[+\-*/%]/.test(q)) { try { const r = window.safeCalc(q); if (isFinite(r)) add("= " + +r.toFixed(10), "calcul · Entrée = copier", () => navigator.clipboard.writeText(String(+r.toFixed(10))).then(() => toast("Résultat copié", 1500)).catch(() => {}), 1); } catch {} }
  (window.kpExtra || []).forEach((fn) => { try { fn(q, add); } catch {} });
  const w = norm(q).split(/\s+/).filter(Boolean), out = L.filter((c) => c.dyn || w.every((x) => norm(c.l + " " + c.k).includes(x))); out.sort((a, b) => !!b.dyn - !!a.dyn || (!w.length && (a.k === "appli") - (b.k === "appli"))); if (!w.length) { const rec = rawGet("kpRecent", []) || [], rk = (c) => { const i = rec.indexOf(c.l); return i < 0 ? 99 : i; }; out.sort((a, b) => rk(a) - rk(b)); }
  if (q.trim()) out.push({ l: "Demander à l'IA : " + q.trim(), k: "IA", f: () => { openAI(); aiSend(q.trim()); } }); return out.slice(0, 9);
}
function kpPaint() { kitems = commands(kin.value); ksel = Math.min(ksel, Math.max(0, kitems.length - 1)); kul.replaceChildren(); kitems.forEach((c, i) => { const li = mk("li", i === ksel ? "on" : ""); li.setAttribute("role", "option"); li.append(mk("span", "", c.l), mk("em", "", c.k)); li.onclick = () => kpRun(i); kul.append(li); }); }
function kpRun(i) { const c = kitems[i]; kpClose(); if (c) c.f(); }
function kpClose() { kp.hidden = true; }
function kpOpen() { kp.hidden = false; kin.value = ""; ksel = 0; kpPaint(); kin.focus(); }
kin.oninput = () => { ksel = 0; kpPaint(); };
kin.onkeydown = (e) => { if (e.key === "ArrowDown") { ksel = (ksel + 1) % Math.max(1, kitems.length); kpPaint(); e.preventDefault(); } else if (e.key === "ArrowUp") { ksel = (ksel + kitems.length - 1) % Math.max(1, kitems.length); kpPaint(); e.preventDefault(); } else if (e.key === "Enter") kpRun(ksel); else if (e.key === "Escape") kpClose(); };
kp.onpointerdown = (e) => { if (e.target === kp) kpClose(); };
addEventListener("keydown", (e) => { if (e.ctrlKey && !e.altKey && e.code === "KeyK") { e.preventDefault(); e.stopPropagation(); kp.hidden ? kpOpen() : kpClose(); } }, true);

/* ---------- Réglages automatiques : thème selon l'heure et profil selon l'heure (plages modifiables, fondu réglable) ---------- */
function slotNow(cfg) { const s = [...cfg.slots].filter((x) => /^\d\d:\d\d$/.test(x.from)).sort((a, b) => a.from.localeCompare(b.from)); if (!s.length) return null; const n = hhmm(); return [...s].reverse().find((x) => x.from <= n) || s[s.length - 1]; }
function fadeTo(fn, sec) { const o = mk("div"); o.style.cssText = "position:fixed;inset:0;z-index:80;pointer-events:none;background:" + getComputedStyle(document.body).getPropertyValue("--bg") + ";opacity:1;transition:opacity " + sec + "s ease"; document.body.append(o); fn(); requestAnimationFrame(() => requestAnimationFrame(() => (o.style.opacity = "0"))); setTimeout(() => o.remove(), sec * 1000 + 200); }
function editor(title, key, def, opts, hint) {
  const d = mk("details", "auto"), s = mk("summary", "", title), cfg = { ...def, ...(rawGet(key, {}) || {}) }; if (!Array.isArray(cfg.slots)) cfg.slots = def.slots; d.append(s);
  const save = () => rawSet(key, cfg), body = mk("div", "auto-b"); d.append(body);
  const paint = () => { body.replaceChildren(); const on = mk("input"); on.type = "checkbox"; on.checked = !!cfg.on; on.onchange = () => { cfg.on = on.checked; save(); run(true); }; const lab = mk("label", "", " Activer"); lab.prepend(on); body.append(lab, mk("p", "hint", hint));
    cfg.slots.forEach((x, i) => { const r = mk("div", "cal-f"), t = mk("input"), sel = mk("select"); t.type = "time"; t.value = x.from; t.onchange = () => { x.from = t.value || x.from; save(); }; sel.setAttribute("aria-label", "Choix");
      opts().forEach(([v, l]) => { const o = mk("option", "", l); o.value = v; sel.append(o); }); sel.value = x.v; sel.onchange = () => { x.v = sel.value; save(); }; const del = mk("button", "", "✕"); del.type = "button"; del.setAttribute("aria-label", "Supprimer la plage"); del.onclick = () => { cfg.slots.splice(i, 1); save(); paint(); }; r.append(t, sel, del); body.append(r); });
    const r2 = mk("div", "cal-f"), add = mk("button", "", "+ plage"); add.type = "button"; add.onclick = () => { if (cfg.slots.length < 8) { cfg.slots.push({ from: "12:00", v: opts()[0][0] }); save(); paint(); } }; r2.append(add);
    if (cfg.fade != null) { const f = mk("input"); f.type = "number"; f.min = 0; f.max = 10; f.step = .5; f.value = cfg.fade; f.style.maxWidth = "70px"; f.onchange = () => { cfg.fade = Math.min(10, Math.max(0, +f.value || 0)); save(); }; const fl = mk("label", "", " Fondu (s) "); fl.append(f); r2.append(fl); }
    const now = mk("button", "", "Appliquer maintenant"); now.type = "button"; now.onclick = () => run(true); r2.append(now); body.append(r2); };
  let last = ""; const run = (force) => { if (!cfg.on) return; const s = slotNow(cfg); if (!s) return; const k = s.from + s.v; if (!force && k === last) return; last = k; apply(s.v, cfg); }; let apply = () => {}; paint(); return { el: d, cfg, run, set(f) { apply = f; } };
}
const themeOpts = () => [...THEMES, ...(rawGet("custom", null) ? ["perso"] : [])].map((t) => [t, t]);
const aT = editor("Thème automatique selon l'heure", "autoTheme", { on: false, fade: 1.5, slots: [{ from: "07:00", v: "papier" }, { from: "18:00", v: "braise" }, { from: "22:00", v: "tty" }] }, themeOpts, "À chaque heure de début, le thème choisi s'applique. Votre choix manuel reste valable jusqu'à la plage suivante.");
aT.set((v, cfg) => { if (document.body.dataset.theme !== v) cfg.fade > 0 ? fadeTo(() => setTheme(v), cfg.fade) : setTheme(v); });
const aP = editor("Profil automatique selon l'heure", "autoProf", { on: false, slots: [{ from: "08:00", v: "p1" }] }, () => profiles.map((p) => [p.id, p.name]), "Change de profil à l'heure choisie (la page se recharge, jamais pendant une réponse de l'IA).");
aP.set((v) => { if (v === curId || (typeof aiBusy !== "undefined" && aiBusy) || rawGet("autoProfLast", "") === v + today() + slotNow(aP.cfg).from) return; rawSet("autoProfLast", v + today() + slotNow(aP.cfg).from); rawSet("profile", v); location.reload(); });
$$("sty").append(aT.el, aP.el); const autoRun = () => { aT.run(); aP.run(); }; setInterval(autoRun, 30000); setTimeout(autoRun, 1500);

/* ---------- Voix : dictée qui « réécrit » dans la zone de texte. 1) moteur vocal de la fenêtre s'il marche ; 2) sinon enregistrement + transcription Whisper (clé OpenAI ou serveur local) ; 3) sinon Win + H (dictée de Windows) ---------- */
const SR = window.SpeechRecognition || window.webkitSpeechRecognition; let rec = null, rw = null, micBusy = false, stopMic = () => {};
const vcfg = () => ({ auto: true, wake: false, stt: "", model: "whisper-1", ...(rawGet("aiVoice", {}) || {}) }), vset = (k, v) => rawSet("aiVoice", { ...vcfg(), [k]: v });
const srOk = () => !!SR && !rawGet("srBad", false);
const mic = mk("button", "", "🎤"); mic.id = "aiMic"; mic.setAttribute("aria-label", "Parler à Familiar"); mic.title = "Parler (Maj + clic : envoyer ensuite)"; $$("aiSend").before(mic);
const micState = (s) => { micBusy = s === "rec"; mic.classList.toggle("on", s === "rec"); mic.classList.toggle("wait", s === "wait"); };
const putText = (txt, send) => { const ta = $$("aiText"); ta.value = txt; aiGrow(); ta.focus(); if (txt.trim() && (send || vcfg().auto)) aiSend(); };
async function transcribe(blob) { const v = vcfg(), base = (v.stt || "").trim().replace(/\/+$/, ""), key = ai.cfg.openai.key.trim(), fd = new FormData(); fd.append("file", blob, "voix.webm"); fd.append("model", v.model || "whisper-1"); fd.append("language", "fr");
  const r = await fetch((base || "https://api.openai.com/v1") + "/audio/transcriptions", { method: "POST", headers: key ? { Authorization: "Bearer " + key } : {}, body: fd }); if (!r.ok) throw new Error("Transcription refusée (" + r.status + ")."); return String((await r.json()).text || "").trim(); }
async function recDictate(send) {
  const v = vcfg(); if (!(v.stt || "").trim() && !ai.cfg.openai.key.trim()) { $$("aiText").focus(); toast("Dictée Windows : appuyez sur Win + H. Pour un micro intégré, ajoutez une clé OpenAI ou un serveur Whisper (⚙).", 6000); return; }
  let stream; try { stream = await navigator.mediaDevices.getUserMedia({ audio: true }); } catch { toast("Micro refusé ou introuvable (réglages de confidentialité de Windows).", 4000, "warn"); return; }
  const mr = new MediaRecorder(stream), chunks = [], ac = new AudioContext(), an = ac.createAnalyser(), buf = new Uint8Array(1024); an.fftSize = 1024; ac.createMediaStreamSource(stream).connect(an); let heard = false, quiet = 0; const t0 = Date.now();
  micState("rec"); window.faceMood && window.faceMood("focus", 3000);
  const iv = setInterval(() => { an.getByteTimeDomainData(buf); let m = 0; for (const x of buf) m = Math.max(m, Math.abs(x - 128)); if (m > 14) { heard = true; quiet = 0; } else quiet += 100; if ((heard && quiet > 1600) || Date.now() - t0 > 60000 || (!heard && Date.now() - t0 > 8000)) stopMic(); }, 100);
  stopMic = () => { clearInterval(iv); if (mr.state !== "inactive") mr.stop(); };
  mr.ondataavailable = (e) => chunks.push(e.data);
  mr.onstop = async () => { stream.getTracks().forEach((t) => t.stop()); ac.close(); if (!heard) { micState(""); toast("Je n'ai rien entendu.", 2000); wakeStart(); return; } micState("wait");
    try { const t = await transcribe(new Blob(chunks, { type: mr.mimeType || "audio/webm" })); micState(""); if (t) putText(($$("aiText").value + " " + t).trim(), send); else toast("Rien compris, réessayez.", 2000); } catch (e) { micState(""); toast(String(e.message || e).slice(0, 140), 3500, "warn"); } wakeStart(); };
  mr.start(250);
}
function srDictate(send) {
  try { rec = new SR(); } catch { rawSet("srBad", true); return recDictate(send); } rec.lang = "fr-FR"; rec.interimResults = true; rec.continuous = false; let txt = "", failed = false; const base = $$("aiText").value; micState("rec"); stopMic = () => rec && rec.stop(); window.faceMood && window.faceMood("focus", 3000);
  rec.onresult = (e) => { txt = [...e.results].map((r) => r[0].transcript).join(" "); $$("aiText").value = (base + " " + txt).trim(); aiGrow(); };
  rec.onerror = (e) => { if (["network", "service-not-allowed", "language-not-supported", "audio-capture"].includes(e.error)) { failed = true; rawSet("srBad", true); } else if (e.error === "not-allowed") { failed = true; toast("Micro refusé : autorisez-le dans les réglages de confidentialité de Windows.", 4000, "warn"); } };
  rec.onend = () => { micState(""); if (failed && srOk() === false) { toast("Moteur vocal indisponible dans cette fenêtre : passage à l'enregistrement.", 3000); recDictate(send); return; } if (txt.trim() && (send || vcfg().auto)) aiSend(); wakeStart(); };
  try { rec.start(); } catch { micState(""); rawSet("srBad", true); recDictate(send); }
}
mic.onclick = (e) => { if (micBusy) { stopMic(); return; } srOk() ? srDictate(e.shiftKey) : recDictate(e.shiftKey); };
function wakeStart() { if (!SR || !srOk() || !vcfg().wake || rw || micBusy) return; try { rw = new SR(); } catch { return; } rw.lang = "fr-FR"; rw.continuous = true; rw.interimResults = true;
  rw.onresult = (e) => { const t = [...e.results].slice(-1)[0][0].transcript; if (/famili(a|e)r/i.test(t)) { try { rw.stop(); } catch {} openAI(); setTimeout(() => srDictate(true), 400); } };
  rw.onend = () => { rw = null; if (vcfg().wake && !micBusy && srOk()) setTimeout(wakeStart, 800); }; rw.onerror = () => {}; try { rw.start(); } catch { rw = null; } }
const vrow = mk("div", "ai-voice"), vck = (txt, k) => { const l = mk("label", "", " " + txt), c = mk("input"); c.type = "checkbox"; c.checked = !!vcfg()[k]; c.onchange = () => { vset(k, c.checked); if (k === "wake") { if (c.checked) wakeStart(); else if (rw) { const r = rw; rw = null; r.stop(); } } }; l.prepend(c); return l; };
const vstt = mk("input"); vstt.placeholder = "Serveur Whisper local (facultatif) : http://localhost:8080/v1"; vstt.value = vcfg().stt; vstt.autocomplete = "off"; vstt.setAttribute("aria-label", "Serveur de transcription"); vstt.onchange = () => vset("stt", vstt.value.trim());
vrow.append(vck("Envoyer dès que j'ai fini de parler", "auto"), vck("Écoute « Hé Familiar » (micro toujours actif ; ne marche que si le moteur vocal de la fenêtre fonctionne)", "wake"), vstt, mk("small", "", "Sans moteur vocal : l'enregistrement est transcrit par OpenAI Whisper (votre clé OpenAI) ou par votre serveur ; sinon, Win + H."));
$$("aiDetect").parentNode.before(vrow); setTimeout(wakeStart, 2000);

/* ---------- Personnalités et pouvoirs de l'IA ---------- */
const PERS = { equilibre: ["Équilibré", "", ""], concis: ["Concis", "Réponds en 3 phrases maximum, sans introduction.", "focus"], code: ["Prof de code", "Tu es un professeur de programmation patient : explique pas à pas, donne de courts exemples commentés.", "focus"], relecteur: ["Relecteur", "Tu relis et améliores les textes : propose une version corrigée puis liste brièvement tes changements.", "amused"], coach: ["Coach focus", "Tu es un coach de concentration bienveillant : aide à découper une tâche en étapes de 25 minutes.", "amused"] };
const pers = () => (PERS[rawGet("aiPersona", "equilibre")] ? rawGet("aiPersona", "equilibre") : "equilibre");
const ps = mk("select"); ps.id = "aiPersona"; ps.setAttribute("aria-label", "Personnalité"); Object.entries(PERS).forEach(([k, v]) => { const o = mk("option", "", v[0]); o.value = k; ps.append(o); }); ps.value = pers(); ps.onchange = () => rawSet("aiPersona", ps.value);
const pl = mk("label", "", "Personnalité"); pl.htmlFor = "aiPersona"; $$("aiProv").before(pl, ps);
const PW = {
  theme: ["theme | nom (" + THEMES.join(", ") + ")", (a) => { const t = norm(a).trim(); if (!THEMES.includes(t)) throw "thème inconnu"; setTheme(t); }, (a) => "Thème « " + a.trim() + " »"],
  minuteur: ["minuteur | minutes (1 à 180)", (a) => { const m = Math.min(180, Math.max(1, parseInt(a, 10))); if (!m) throw "durée"; setTimer(m); }, (a) => "Minuteur " + parseInt(a, 10) + " min"],
  evenement: ["evenement | AAAA-MM-JJ HH:MM | titre", (a) => { const [dt, ti] = a.split("|").map((s) => s.trim()), m = /^(\d{4}-\d\d-\d\d)(?:\s+(\d\d:\d\d))?$/.exec(dt || ""); if (!m || !ti) throw "format"; rawSet("calEvents", [...calLocal(), { id: "e" + Date.now(), d: m[1], t: m[2] || "", title: ti.slice(0, 120) }]); CALM.ver++; }, (a) => "Événement : " + a],
  tache: ["tache | texte | AAAA-MM-JJ (facultatif)", (a) => { const [t, d] = a.split("|").map((s) => s.trim()); if (!t) throw "texte"; rawSet("todos", [...(rawGet("todos", []) || []), { id: "t" + Date.now(), t: t.slice(0, 120), d: /^\d{4}-\d\d-\d\d$/.test(d || "") ? d : "", done: false }]); CALM.ver++; }, (a) => "Tâche : " + a.split("|")[0]],
  note: ["note | texte", (a) => { store.set("notes", (store.get("notes", "") + "\n" + a.trim()).trim()); const ta = document.querySelector("textarea.note"); if (ta) ta.value = store.get("notes", ""); }, (a) => "Note : " + a.slice(0, 40)],
  focus: ["focus | start ou stop", (a) => { if ((/stop/i.test(a)) === FOC.on) focusToggle(); }, (a) => "Focus " + a.trim()],
};
window.aiExtra = () => (PERS[pers()][1] ? "\n" + PERS[pers()][1] : "") + "\nTu peux proposer des actions sur le bureau en ajoutant à la FIN de ta réponse, une par ligne : [[action: nom | arguments]]. Actions possibles : " + Object.values(PW).map((x) => x[0]).join(" ; ") + ". N'en invente pas d'autres ; l'utilisateur devra confirmer chaque action.";
window.aiPowers = {
  split(t) { const acts = []; const text = t.replace(/\[\[\s*action\s*:\s*([a-z]+)\s*\|?\s*([^\]]*)\]\]/gi, (m, n, a) => { n = n.toLowerCase(); if (PW[n] && acts.length < 4) acts.push([n, a.trim()]); return ""; }).trim(); return { text, acts }; },
  render(bot, acts) { for (const [n, a] of acts) { const b = mk("button", "cp", "▶ " + PW[n][2](a)); b.type = "button"; b.onclick = () => { try { PW[n][1](a); b.textContent = "✓ " + PW[n][2](a); b.disabled = true; } catch (e) { toast("Action impossible : " + e, 2500, "warn"); } }; bot.append(b); } const m = PERS[pers()][2]; if (m && window.faceMood) window.faceMood(m, 1500); },
};

/* ---------- Le visage réagit au contexte : batterie faible, Marché en hausse ---------- */
let batt = null; navigator.getBattery && navigator.getBattery().then((b) => (batt = b)).catch(() => {});
setInterval(() => { if (!window.faceMood) return; if (batt && !batt.charging && batt.level < .15) window.faceMood("sad", 6000);
  else if (typeof MK !== "undefined") for (const k in MK.d) { const c = MK.d[k]; if (c && c.length > 3 && (c[c.length - 1].c / c[0].o - 1) > .015) { window.faceMood("amused", 3000); break; } } }, 45000);

/* ---------- Dock : fenêtres ouvertes de l'application au survol (titres ; pas de miniatures) ---------- */
const dk = $$("dock"); dk.addEventListener("pointerover", (e) => { const b = e.target.closest && e.target.closest("button"); if (!b || b.title) return; const a = (typeof apps !== "undefined" ? apps : []).find((x) => x.name === b.getAttribute("aria-label")); if (!a || typeof winsOf !== "function") return; const w = winsOf(a); if (w.length) b.title = a.name + " — " + w.map((x) => x.title || x.exe).join(" · "); });
})();
