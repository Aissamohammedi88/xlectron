cat > ~/xlectron_labo.sh <<'XEOF'
#!/usr/bin/env bash
# xlectron_labo.sh — crée l'app de test « Xlectron Labo », la compile et la lance
set -uo pipefail
cd ~/xlectron-1.0 || { echo "[XX] ~/xlectron-1.0 absent"; exit 1; }
APP=xlectron-labo; rm -rf "$APP"; mkdir -p "$APP"

cat > "$APP/xlectron.json" <<'J'
{ "name": "xlectron-labo", "title": "Xlectron Labo", "width": 1200, "height": 820, "version": "1.0", "entry": "index.html" }
J

cat > "$APP/index.html" <<'H'
<!doctype html>
<html lang="fr"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Xlectron Labo</title><link rel="stylesheet" href="style.css"></head>
<body>
<header><div><h1>Xlectron Labo</h1><p>Banc d'essai de la webview du système</p></div>
<div id="score" class="score">…</div></header>
<main>
 <section class="card"><h2>Tests automatiques</h2><ul id="tests"></ul></section>
 <section class="card"><h2>Animation Canvas</h2><canvas id="cv" width="460" height="230"></canvas>
  <p>Images/s : <b id="fps">–</b></p></section>
 <section class="card"><h2>Performance</h2><p>Nombres premiers jusqu'à 5 000 000.</p>
  <button id="bench">Lancer le calcul</button><p id="benchOut" class="mono">–</p></section>
 <section class="card"><h2>Notes enregistrées</h2>
  <form id="f"><input id="in" placeholder="Écris une note puis Entrée" autocomplete="off"></form>
  <ul id="notes"></ul><p class="muted">Ferme puis relance l'app : les notes restent.</p></section>
</main>
<footer id="info" class="mono"></footer>
<script src="app.js"></script>
</body></html>
H

cat > "$APP/style.css" <<'C'
:root{--css-ok:1;--bg:#0f1115;--card:rgba(255,255,255,.06);--line:rgba(255,255,255,.1);
 --txt:#e8eaf0;--muted:#8a90a0;--ok:#3ecf8e;--ko:#ff5c5c;--acc:#5b8cff}
*{box-sizing:border-box}
body{margin:0;font:15px/1.5 system-ui,-apple-system,"Segoe UI",Ubuntu,sans-serif;color:var(--txt);
 background:radial-gradient(1200px 600px at 10% -10%,#1d2a55 0,transparent 60%),var(--bg);min-height:100vh}
header{display:flex;justify-content:space-between;align-items:center;padding:24px 32px;
 border-bottom:1px solid var(--line);backdrop-filter:blur(12px);position:sticky;top:0;background:rgba(15,17,21,.7)}
h1{margin:0;font-size:24px}h2{margin:0 0 12px;font-size:16px}header p{margin:2px 0 0;color:var(--muted)}
.score{font-size:22px;font-weight:700;padding:8px 16px;border-radius:12px;background:var(--card);border:1px solid var(--line)}
main{display:grid;grid-template-columns:repeat(auto-fit,minmax(460px,1fr));gap:20px;padding:24px 32px}
.card{background:var(--card);border:1px solid var(--line);border-radius:16px;padding:20px;animation:in .4s ease both}
@keyframes in{from{opacity:0;transform:translateY(8px)}to{opacity:1;transform:none}}
ul{list-style:none;margin:0;padding:0}
#tests li{display:flex;justify-content:space-between;gap:12px;padding:6px 0;border-bottom:1px solid var(--line)}
#tests li span:last-child{color:var(--muted);font-size:13px;text-align:right}
.ok::before{content:"● ";color:var(--ok)}.ko::before{content:"● ";color:var(--ko)}
canvas{width:100%;border-radius:12px;background:#0a0c10;border:1px solid var(--line)}
button{background:var(--acc);color:#fff;border:0;border-radius:10px;padding:10px 18px;font:inherit;cursor:pointer}
button:disabled{opacity:.5}
input{width:100%;padding:10px 12px;border-radius:10px;border:1px solid var(--line);background:#0a0c10;color:var(--txt);font:inherit}
#notes li{display:flex;justify-content:space-between;padding:8px 0;border-bottom:1px solid var(--line)}
#notes button{padding:2px 10px;background:transparent;color:var(--ko)}
.muted{color:var(--muted);font-size:13px}.mono{font-family:ui-monospace,monospace;font-size:13px}
footer{padding:16px 32px 32px;color:var(--muted)}
C

cat > "$APP/app.js" <<'S'
"use strict";
const $ = (id) => document.getElementById(id);
const tests = [];
const test = (nom, fn) => tests.push({ nom, fn });

test("Fichier style.css chargé", () =>
  getComputedStyle(document.documentElement).getPropertyValue("--css-ok").trim() === "1" || "variable CSS absente");
test("JavaScript moderne (ES2022)", () =>
  new Function("class A{#x=1;get x(){return this.#x}};return (new A()).x ?? 0")() === 1 || "syntaxe refusée");
test("localStorage", () => {
  const n = (+localStorage.getItem("lancements") || 0) + 1;
  localStorage.setItem("lancements", n); return `lancement n° ${n}`;
});
test("IndexedDB", () => new Promise((res) => {
  try { const r = indexedDB.open("labo", 1);
    r.onsuccess = () => res("base ouverte"); r.onerror = () => res(false);
  } catch (e) { res(false); }
}));
test("Canvas 2D", () => !!document.createElement("canvas").getContext("2d"));
test("WebGL", () => {
  const c = document.createElement("canvas");
  const gl = c.getContext("webgl2") || c.getContext("webgl");
  if (!gl) return false;
  const d = gl.getExtension("WEBGL_debug_renderer_info");
  return d ? gl.getParameter(d.UNMASKED_RENDERER_WEBGL) : "actif";
});
test("Web Worker", () => new Promise((res) => {
  try {
    const w = new Worker(URL.createObjectURL(new Blob(["onmessage=e=>postMessage(e.data*2)"])));
    w.onmessage = (e) => res(e.data === 42 ? "réponse 42" : false);
    w.onerror = () => res(false); w.postMessage(21); setTimeout(() => res(false), 2000);
  } catch (e) { res(false); }
}));
test("Chiffrement SHA-256", async () => {
  if (!crypto.subtle) return false;
  const h = await crypto.subtle.digest("SHA-256", new TextEncoder().encode("Xlectron"));
  return [...new Uint8Array(h)].slice(0, 4).map((b) => b.toString(16).padStart(2, "0")).join("") + "…";
});
test("Dates en français", () => new Intl.DateTimeFormat("fr-CA", { dateStyle: "full" }).format(new Date()));
test("CSS Grid", () => CSS.supports("display", "grid"));
test("Flou d'arrière-plan", () =>
  CSS.supports("backdrop-filter", "blur(4px)") || CSS.supports("-webkit-backdrop-filter", "blur(4px)"));
test("0 requête réseau", () => {
  const ext = performance.getEntriesByType("resource").filter((r) => /^https?:/.test(r.name));
  return ext.length === 0 ? "tout est local" : false;
});

async function lancerTests() {
  const ul = $("tests"); let ok = 0;
  for (const t of tests) {
    let r; try { r = await t.fn(); } catch (e) { r = false; }
    const passe = r !== false && r !== undefined && r !== null;
    if (passe) ok++;
    const li = document.createElement("li");
    li.innerHTML = `<span class="${passe ? "ok" : "ko"}">${t.nom}</span><span>${passe ? (r === true ? "oui" : r) : "non"}</span>`;
    ul.appendChild(li);
  }
  $("score").textContent = `${ok} / ${tests.length}`;
  $("score").style.color = ok === tests.length ? "var(--ok)" : "var(--txt)";
}

// Animation : particules + compteur d'images/s
(function anim() {
  const cv = $("cv"), g = cv.getContext("2d");
  const P = Array.from({ length: 60 }, () => ({
    x: Math.random() * cv.width, y: Math.random() * cv.height,
    vx: (Math.random() - .5) * 3, vy: (Math.random() - .5) * 3, h: Math.random() * 360 }));
  let n = 0, t0 = performance.now();
  (function frame(t) {
    g.fillStyle = "rgba(10,12,16,.25)"; g.fillRect(0, 0, cv.width, cv.height);
    for (const p of P) {
      p.x += p.vx; p.y += p.vy;
      if (p.x < 0 || p.x > cv.width) p.vx *= -1;
      if (p.y < 0 || p.y > cv.height) p.vy *= -1;
      g.beginPath(); g.arc(p.x, p.y, 4, 0, 7); g.fillStyle = `hsl(${p.h},80%,60%)`; g.fill();
    }
    n++; if (t - t0 > 1000) { $("fps").textContent = n; n = 0; t0 = t; }
    requestAnimationFrame(frame);
  })(t0);
})();

// Performance : crible d'Ératosthène
$("bench").onclick = () => {
  $("bench").disabled = true; $("benchOut").textContent = "calcul…";
  setTimeout(() => {
    const N = 5e6, t = performance.now(), s = new Uint8Array(N + 1); let c = 0;
    for (let i = 2; i <= N; i++) { if (!s[i]) { c++; for (let j = i * i; j <= N; j += i) s[j] = 1; } }
    $("benchOut").textContent = `${c.toLocaleString("fr-CA")} nombres premiers en ${Math.round(performance.now() - t)} ms`;
    $("bench").disabled = false;
  }, 30);
};

// Notes enregistrées
const notes = JSON.parse(localStorage.getItem("notes") || "[]");
function afficherNotes() {
  $("notes").innerHTML = "";
  notes.forEach((txt, i) => {
    const li = document.createElement("li"); li.textContent = txt;
    const b = document.createElement("button"); b.textContent = "×";
    b.onclick = () => { notes.splice(i, 1); sauver(); };
    li.appendChild(b); $("notes").appendChild(li);
  });
}
function sauver() { localStorage.setItem("notes", JSON.stringify(notes)); afficherNotes(); }
$("f").onsubmit = (e) => { e.preventDefault(); const v = $("in").value.trim(); if (v) { notes.unshift(v); $("in").value = ""; sauver(); } };
afficherNotes();

$("info").textContent = `${navigator.userAgent} | écran ${screen.width}×${screen.height} @${devicePixelRatio}x | origine ${location.protocol}`;
lancerTests();
S

echo "=== Compilation ==="
node xlectron.mjs build "$APP" --platform all || { echo "[XX] build échoue"; exit 1; }
BIN=dist/$APP-linux-x64
[ -x "$BIN" ] || { echo "[XX] binaire absent"; ls -la dist; exit 1; }
echo "Taille du binaire : $(( $(stat -c %s "$BIN") / 1024 )) Ko"
node xlectron.mjs info "$BIN"
echo "=== Lancement ==="
"$BIN" > /tmp/xl-labo.log 2>&1 &
echo "[OK] Xlectron Labo lancé (journal : /tmp/xl-labo.log)"
XEOF
chmod +x ~/xlectron_labo.sh && ~/xlectron_labo.sh
