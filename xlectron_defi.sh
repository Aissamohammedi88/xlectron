#!/usr/bin/env bash
# xlectron_defi.sh — app « xlectron-defi » : 17 épreuves lourdes pour pousser Xlectron à bout
set -uo pipefail
cd ~/xlectron-1.0 || { echo "[XX] ~/xlectron-1.0 absent"; exit 1; }
APP=xlectron-defi; rm -rf "$APP"; mkdir -p "$APP"
cat > "$APP/xlectron.json" <<'J'
{ "name": "xlectron-defi", "title": "Xlectron Défi", "width": 1400, "height": 950, "version": "1.0", "entry": "index.html" }
J
cat > "$APP/index.html" <<'H'
<!doctype html>
<html lang="fr"><head><meta charset="utf-8"><title>Xlectron Défi</title><link rel="stylesheet" href="style.css"></head>
<body>
<header><h1>Xlectron Défi</h1><span id="score">0/17</span><button id="go">Relancer</button></header>
<p id="ua"></p>
<section class="vis">
  <figure><canvas id="rt" width="640" height="360"></canvas><figcaption>Path tracer (CPU, workers)</figcaption></figure>
  <figure><canvas id="gl" width="640" height="360"></canvas><figcaption>1 M particules (GPU)</figcaption></figure>
  <figure><canvas id="oc" width="640" height="200"></canvas><figcaption>OffscreenCanvas (worker)</figcaption></figure>
</section>
<table><thead><tr><th>#</th><th>Épreuve</th><th>État</th><th>Résultat</th></tr></thead><tbody id="res"></tbody></table>
<pre id="rapport"></pre>
<div id="dom"></div>
<script src="app.js"></script>
</body></html>
H
cat > "$APP/style.css" <<'C'
*{box-sizing:border-box}body{margin:0;font:14px system-ui,sans-serif;background:#0b0f17;color:#dde3ee;padding:16px}
header{display:flex;gap:16px;align-items:center}h1{margin:0;font-size:22px}
#score{padding:4px 12px;border:1px solid #2c7;border-radius:8px;color:#4e9}
button{background:#3b5bdb;color:#fff;border:0;border-radius:8px;padding:6px 14px;cursor:pointer}button:disabled{opacity:.5}
#ua{color:#7a8599;font-size:12px}
.vis{display:flex;flex-wrap:wrap;gap:12px}figure{margin:0;background:#121826;padding:8px;border-radius:10px}
canvas{display:block;max-width:100%;background:#000;border-radius:6px}figcaption{font-size:12px;color:#8a95aa;margin-top:4px}
table{width:100%;border-collapse:collapse;margin-top:14px}th,td{text-align:left;padding:6px 8px;border-bottom:1px solid #1e2636;vertical-align:top}
.st{font-weight:600;white-space:nowrap}.ok{color:#4e9}.ko{color:#f66}.ns{color:#fb3}.run{color:#6af}
.det{color:#aab4c6;font-family:ui-monospace,monospace;font-size:12px}
#rapport{white-space:pre-wrap;background:#121826;padding:10px;border-radius:8px;font-size:12px}
#dom{position:absolute;left:-9999px;width:300px}
C
cat > "$APP/app.js" <<'S'
"use strict";
const $ = (id) => document.getElementById(id);
const tests = [];
const T = (nom, fn, tmax = 45000) => tests.push({ nom, fn, tmax });
const ms = (t) => (performance.now() - t).toFixed(0) + " ms";
class NonSupporte extends Error {}
const ns = (m) => { throw new NonSupporte(m); };
const NC = Math.max(2, Math.min(navigator.hardwareConcurrency || 4, 16));

function worker(src) {
  const u = URL.createObjectURL(new Blob([src], { type: "text/javascript" }));
  const w = new Worker(u); URL.revokeObjectURL(u); return w;
}
function job(src, msg, tr) {
  return new Promise((ok, ko) => {
    const w = worker(src);
    w.onmessage = (e) => { w.terminate(); ok(e.data); };
    w.onerror = (e) => { w.terminate(); ko(new Error(e.message || "erreur worker")); };
    w.postMessage(msg, tr || []);
  });
}

/* 1. Path tracer multi-workers */
const PT = `onmessage=e=>{const{W,H,y0,y1,spp,seed}=e.data;let s=seed>>>0||1;
const rnd=()=>{s^=s<<13;s^=s>>>17;s^=s<<5;return(s>>>0)/4294967296};
const S=[[0,-1000,0,1000,.75,.75,.75,0],[0,1,0,1,.9,.3,.2,0],[-2.2,1,.4,1,.9,.9,.9,1],[2.2,1,-.3,1,.95,.8,.3,0],[.6,.4,2,.4,.3,.9,.4,0],[-1,.3,2.3,.3,.4,.4,.95,1]];
function hit(ox,oy,oz,dx,dy,dz){let tb=1e9,ib=-1;for(let i=0;i<S.length;i++){const c=S[i],px=ox-c[0],py=oy-c[1],pz=oz-c[2],b=px*dx+py*dy+pz*dz,h=b*b-(px*px+py*py+pz*pz-c[3]*c[3]);if(h<0)continue;const q=Math.sqrt(h);let t=-b-q;if(t<1e-3)t=-b+q;if(t>1e-3&&t<tb){tb=t;ib=i}}return[tb,ib]}
let rays=0;
function trace(ox,oy,oz,dx,dy,dz){let r=1,g=1,b=1;for(let d=0;d<6;d++){rays++;const[t,i]=hit(ox,oy,oz,dx,dy,dz);
if(i<0){const k=.5*(dy+1);return[r*(1-.5*k),g*(1-.3*k),b]}const c=S[i];ox+=dx*t;oy+=dy*t;oz+=dz*t;
const nx=(ox-c[0])/c[3],ny=(oy-c[1])/c[3],nz=(oz-c[2])/c[3];r*=c[4];g*=c[5];b*=c[6];
if(c[7]){const k=2*(dx*nx+dy*ny+dz*nz);dx-=k*nx;dy-=k*ny;dz-=k*nz}else{let x,y,z;do{x=rnd()*2-1;y=rnd()*2-1;z=rnd()*2-1}while(x*x+y*y+z*z>1);
dx=nx+x;dy=ny+y;dz=nz+z;const l=Math.hypot(dx,dy,dz);dx/=l;dy/=l;dz/=l}}return[0,0,0]}
const out=new Uint8ClampedArray(W*(y1-y0)*4);let p=0;
for(let y=y0;y<y1;y++)for(let x=0;x<W;x++){let R=0,G=0,B=0;for(let k=0;k<spp;k++){
let dx=((x+rnd())/W*2-1)*.6*W/H,dy=(1-(y+rnd())/H*2)*.6-.12,dz=-1;const l=Math.hypot(dx,dy,dz);
const c=trace(0,1.4,6,dx/l,dy/l,dz/l);R+=c[0];G+=c[1];B+=c[2]}
out[p++]=Math.sqrt(R/spp)*255;out[p++]=Math.sqrt(G/spp)*255;out[p++]=Math.sqrt(B/spp)*255;out[p++]=255}
postMessage({y0,y1,out,rays},[out.buffer])}`;
T("Path tracer 640×360, 32 rayons/pixel, " + NC + " workers", async () => {
  const cv = $("rt"), cx = cv.getContext("2d"), W = 640, H = 360, t = performance.now();
  const band = Math.ceil(H / NC); let rays = 0;
  const parts = await Promise.all([...Array(NC)].map((_, i) =>
    job(PT, { W, H, y0: i * band, y1: Math.min(H, (i + 1) * band), spp: 32, seed: 99991 * (i + 1) })));
  let lum = 0;
  for (const r of parts) { rays += r.rays; cx.putImageData(new ImageData(r.out, W, r.y1 - r.y0), 0, r.y0); for (let i = 0; i < r.out.length; i += 400) lum += r.out[i]; }
  if (lum === 0) throw new Error("image noire");
  const s = (performance.now() - t) / 1000;
  return `${(rays / 1e6).toFixed(1)} M rayons en ${s.toFixed(2)} s → ${(rays / 1e6 / s).toFixed(1)} M rayons/s`;
}, 120000);

/* 2. WebGL2 : 1 million de particules calculées sur le GPU (transform feedback) */
T("GPU : 1 000 000 de particules (WebGL2 transform feedback)", () => new Promise((ok, ko) => {
  const cv = $("gl"), gl = cv.getContext("webgl2", { antialias: false });
  if (!gl) return ko(new NonSupporte("WebGL2 indisponible"));
  const N = 1000000;
  const sh = (type, src) => { const s = gl.createShader(type); gl.shaderSource(s, src); gl.compileShader(s);
    if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s)); return s; };
  const pr = gl.createProgram();
  gl.attachShader(pr, sh(gl.VERTEX_SHADER, `#version 300 es
in vec2 p; in vec2 v; out vec2 op; out vec2 ov; uniform float t;
void main(){ vec2 a = -p*0.5/(dot(p,p)+0.03) + vec2(-p.y,p.x)*0.6*sin(t*0.7);
  vec2 nv=(v+a*0.004)*0.998; vec2 np=p+nv*0.01; if(abs(np.x)>1.5||abs(np.y)>1.5){np*=0.1;nv=vec2(0.);}
  op=np; ov=nv; gl_Position=vec4(np,0.,1.); gl_PointSize=1.0; }`));
  gl.attachShader(pr, sh(gl.FRAGMENT_SHADER, `#version 300 es
precision mediump float; out vec4 c; void main(){ c=vec4(0.25,0.5,1.0,0.12); }`));
  gl.transformFeedbackVaryings(pr, ["op", "ov"], gl.INTERLEAVED_ATTRIBS);
  gl.linkProgram(pr);
  if (!gl.getProgramParameter(pr, gl.LINK_STATUS)) return ko(new Error(gl.getProgramInfoLog(pr)));
  gl.useProgram(pr);
  const init = new Float32Array(N * 4);
  for (let i = 0; i < N; i++) { const a = Math.random() * 6.283, r = 0.2 + Math.random() * 0.7;
    init[i*4] = Math.cos(a) * r; init[i*4+1] = Math.sin(a) * r; init[i*4+2] = -Math.sin(a) * 0.5; init[i*4+3] = Math.cos(a) * 0.5; }
  const lp = gl.getAttribLocation(pr, "p"), lv = gl.getAttribLocation(pr, "v"), lt = gl.getUniformLocation(pr, "t");
  const buf = [], vao = [], tf = [];
  for (let i = 0; i < 2; i++) {
    buf[i] = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, buf[i]); gl.bufferData(gl.ARRAY_BUFFER, init, gl.DYNAMIC_COPY);
    vao[i] = gl.createVertexArray(); gl.bindVertexArray(vao[i]);
    gl.enableVertexAttribArray(lp); gl.vertexAttribPointer(lp, 2, gl.FLOAT, false, 16, 0);
    gl.enableVertexAttribArray(lv); gl.vertexAttribPointer(lv, 2, gl.FLOAT, false, 16, 8);
    tf[i] = gl.createTransformFeedback();
  }
  gl.bindVertexArray(null); gl.bindBuffer(gl.ARRAY_BUFFER, null);
  for (let i = 0; i < 2; i++) { gl.bindTransformFeedback(gl.TRANSFORM_FEEDBACK, tf[i]); gl.bindBufferBase(gl.TRANSFORM_FEEDBACK_BUFFER, 0, buf[i]); }
  gl.bindTransformFeedback(gl.TRANSFORM_FEEDBACK, null);
  gl.enable(gl.BLEND); gl.blendFunc(gl.SRC_ALPHA, gl.ONE);
  let src = 0, frames = 0; const t0 = performance.now();
  const step = () => {
    const dt = performance.now() - t0;
    gl.viewport(0, 0, cv.width, cv.height); gl.clearColor(0, 0, 0.02, 1); gl.clear(gl.COLOR_BUFFER_BIT);
    gl.uniform1f(lt, dt / 1000);
    gl.bindVertexArray(vao[src]);
    gl.bindTransformFeedback(gl.TRANSFORM_FEEDBACK, tf[1 - src]);
    gl.beginTransformFeedback(gl.POINTS); gl.drawArrays(gl.POINTS, 0, N); gl.endTransformFeedback();
    gl.bindTransformFeedback(gl.TRANSFORM_FEEDBACK, null); gl.bindVertexArray(null);
    src = 1 - src; frames++;
    if (dt < 5000) return requestAnimationFrame(step);
    const err = gl.getError(); if (err) return ko(new Error("erreur GL " + err));
    const fps = frames / (dt / 1000);
    ok(`${fps.toFixed(1)} im/s → ${(fps * N / 1e6).toFixed(0)} M particules/s · ${gl.getParameter(gl.VERSION)}`);
  };
  requestAnimationFrame(step);
}), 20000);

/* 3. Mémoire partagée + Atomics */
T("SharedArrayBuffer + Atomics (" + NC + " workers × 1 M incréments)", async () => {
  if (typeof SharedArrayBuffer === "undefined") ns("SharedArrayBuffer absent (isolation cross-origin non activée)");
  const sab = new SharedArrayBuffer(4), t = performance.now();
  const src = `onmessage=e=>{const a=new Int32Array(e.data);for(let i=0;i<1e6;i++)Atomics.add(a,0,1);postMessage(1)}`;
  await Promise.all([...Array(NC)].map(() => job(src, sab)));
  const v = new Int32Array(sab)[0];
  if (v !== NC * 1e6) throw new Error(`course de données : ${v}`);
  return `${v.toLocaleString("fr-FR")} incréments exacts en ${ms(t)}`;
});

/* 4. WebAssembly écrit à la main (octet par octet) */
T("WebAssembly assemblé à la main vs JS (200 M itérations)", async () => {
  if (typeof WebAssembly === "undefined") ns("WebAssembly absent");
  const bytes = new Uint8Array([0,97,115,109,1,0,0,0, 1,6,1,96,1,127,1,127, 3,2,1,0, 7,5,1,1,102,0,0,
    10,40,1,38,1,2,127, 2,64,3,64, 32,1,32,0,79,13,1, 32,2,32,1,32,1,108,106,33,2, 32,1,65,1,106,33,1, 12,0,11,11, 32,2,11]);
  const { instance } = await WebAssembly.instantiate(bytes);
  const n = 200e6;
  let t = performance.now(); const rw = instance.exports.f(n) | 0; const tw = performance.now() - t;
  t = performance.now(); let s = 0; for (let i = 0; i < n; i++) s = (s + Math.imul(i, i)) | 0; const tj = performance.now() - t;
  if (rw !== s) throw new Error(`résultats différents ${rw} ≠ ${s}`);
  return `wasm ${tw.toFixed(0)} ms · JS ${tj.toFixed(0)} ms · résultat ${rw}`;
});

/* 5. Gravitation N corps */
T("N corps : 4 000 astres × 10 pas (64 M interactions) en worker", async () => {
  const src = `onmessage=e=>{const n=e.data,x=new Float64Array(n),y=new Float64Array(n),z=new Float64Array(n),vx=new Float64Array(n),vy=new Float64Array(n),vz=new Float64Array(n);
  let s=7;const r=()=>{s=(s*16807)%2147483647;return s/2147483647-.5};for(let i=0;i<n;i++){x[i]=r();y[i]=r();z[i]=r()}
  const e0=en();for(let k=0;k<10;k++){for(let i=0;i<n;i++){let ax=0,ay=0,az=0;const xi=x[i],yi=y[i],zi=z[i];
  for(let j=0;j<n;j++){const dx=x[j]-xi,dy=y[j]-yi,dz=z[j]-zi,d2=dx*dx+dy*dy+dz*dz+1e-3,inv=1/(d2*Math.sqrt(d2));ax+=dx*inv;ay+=dy*inv;az+=dz*inv}
  vx[i]+=ax*1e-7;vy[i]+=ay*1e-7;vz[i]+=az*1e-7}for(let i=0;i<n;i++){x[i]+=vx[i];y[i]+=vy[i];z[i]+=vz[i]}}
  function en(){let e=0;for(let i=0;i<n;i++)e+=vx[i]*vx[i]+vy[i]*vy[i]+vz[i]*vz[i];return e}
  postMessage({e0,e1:en(),cx:x.reduce((a,b)=>a+b,0)/n})}`;
  const t = performance.now(); const r = await job(src, 4000);
  if (!isFinite(r.e1) || r.e1 <= 0) throw new Error("simulation instable");
  return `${ms(t)} · ${(64e6 / ((performance.now() - t) / 1000) / 1e6).toFixed(0)} M interactions/s`;
}, 90000);

/* 6. Tri de 10 millions de nombres */
T("Tri de 10 000 000 de flottants (Float64Array)", async () => {
  const n = 1e7, a = new Float64Array(n);
  for (let i = 0; i < n; i++) a[i] = Math.random();
  const t = performance.now(); a.sort();
  for (let i = 1; i < n; i += 997) if (a[i] < a[i - 1]) throw new Error("tri faux");
  return ms(t);
});

/* 7. BigInt */
T("BigInt : 3000! et Fibonacci(50 000) exacts", async () => {
  if (typeof BigInt === "undefined") ns("BigInt absent");
  const t = performance.now();
  let f = 1n; for (let i = 2n; i <= 3000n; i++) f *= i;
  let a = 0n, b = 1n; for (let i = 0; i < 50000; i++) [a, b] = [b, a + b];
  const df = f.toString().length, dfib = a.toString().length;
  if (df !== 9131 || dfib !== 10450) throw new Error(`chiffres ${df}/${dfib}`);
  return `3000! = ${df} chiffres, F(50000) = ${dfib} chiffres en ${ms(t)}`;
});

/* 8. WebCrypto */
T("WebCrypto : SHA-256 128 Mo, AES-GCM 64 Mo aller-retour, PBKDF2 300 000 tours", async () => {
  const C = crypto.subtle; if (!C) ns("crypto.subtle absent");
  const big = new Uint8Array(128 << 20); for (let i = 0; i < big.length; i += 65536) crypto.getRandomValues(big.subarray(i, i + 65536));
  let t = performance.now(); await C.digest("SHA-256", big); const th = performance.now() - t;
  const k = await C.generateKey({ name: "AES-GCM", length: 256 }, false, ["encrypt", "decrypt"]);
  const iv = crypto.getRandomValues(new Uint8Array(12)), part = big.subarray(0, 64 << 20);
  t = performance.now(); const enc = await C.encrypt({ name: "AES-GCM", iv }, k, part);
  const dec = new Uint8Array(await C.decrypt({ name: "AES-GCM", iv }, k, enc)); const ta = performance.now() - t;
  for (let i = 0; i < dec.length; i += 4099) if (dec[i] !== part[i]) throw new Error("AES corrompu");
  t = performance.now();
  const km = await C.importKey("raw", new TextEncoder().encode("xlectron"), "PBKDF2", false, ["deriveBits"]);
  await C.deriveBits({ name: "PBKDF2", hash: "SHA-256", salt: new Uint8Array(16), iterations: 300000 }, km, 256);
  return `SHA ${(128 / (th / 1000)).toFixed(0)} Mo/s · AES ${ta.toFixed(0)} ms · PBKDF2 ${ms(t)}`;
});

/* 9. Compression native */
T("CompressionStream gzip 32 Mo aller-retour", async () => {
  if (typeof CompressionStream === "undefined") ns("CompressionStream absent");
  const txt = new TextEncoder().encode(("Xlectron défie Electron 0123456789 ").repeat(1 << 20)).slice(0, 32 << 20);
  const t = performance.now();
  const gz = await new Response(new Blob([txt]).stream().pipeThrough(new CompressionStream("gzip"))).arrayBuffer();
  const back = new Uint8Array(await new Response(new Blob([gz]).stream().pipeThrough(new DecompressionStream("gzip"))).arrayBuffer());
  if (back.length !== txt.length || back[12345] !== txt[12345]) throw new Error("données différentes");
  return `${(txt.length / 1048576).toFixed(0)} Mo → ${(gz.byteLength / 1024).toFixed(0)} Ko en ${ms(t)}`;
});

/* 10. Synthèse audio hors-ligne */
T("Audio : 30 s stéréo, 128 oscillateurs + filtres (OfflineAudioContext)", async () => {
  const OAC = window.OfflineAudioContext || window.webkitOfflineAudioContext; if (!OAC) ns("OfflineAudioContext absent");
  const sr = 44100, ctx = new OAC(2, sr * 30, sr), t = performance.now();
  for (let i = 0; i < 128; i++) {
    const o = ctx.createOscillator(), g = ctx.createGain(), f = ctx.createBiquadFilter();
    o.type = ["sine", "square", "sawtooth", "triangle"][i % 4]; o.frequency.value = 55 * Math.pow(2, (i % 48) / 12);
    f.frequency.value = 400 + i * 30; g.gain.value = 0.004;
    o.connect(f).connect(g).connect(ctx.destination); o.start(i * 0.1);
  }
  const buf = await ctx.startRendering(), d = buf.getChannelData(0);
  let pk = 0; for (let i = 0; i < d.length; i += 7) pk = Math.max(pk, Math.abs(d[i]));
  if (pk === 0) throw new Error("silence");
  const s = (performance.now() - t) / 1000;
  return `rendu en ${s.toFixed(2)} s (${(30 / s).toFixed(0)}× temps réel)`;
});

/* 11. OffscreenCanvas dans un worker */
T("OffscreenCanvas : dessin 50 000 formes dans un worker", async () => {
  const src = `onmessage=()=>{if(typeof OffscreenCanvas==="undefined")return postMessage({ns:1});
  const c=new OffscreenCanvas(640,200),x=c.getContext("2d");let s=1;const r=()=>(s=(s*48271)%2147483647)/2147483647;
  for(let i=0;i<50000;i++){x.fillStyle="hsla("+(i%360)+",80%,60%,.3)";x.beginPath();x.arc(r()*640,r()*200,1+r()*4,0,6.283);x.fill()}
  const b=c.transferToImageBitmap();postMessage({b},[b])}`;
  const t = performance.now(), r = await job(src, 0);
  if (r.ns) ns("OffscreenCanvas absent dans les workers");
  $("oc").getContext("2d").drawImage(r.b, 0, 0);
  return ms(t);
});

/* 12. Transfert zéro-copie */
T("Transfert zéro-copie de 512 Mo aller-retour vers un worker", async () => {
  const src = `onmessage=e=>{const a=new Uint8Array(e.data);a[0]=42;a[a.length-1]=24;postMessage(e.data,[e.data])}`;
  const b = new ArrayBuffer(512 << 20), t = performance.now();
  const r = await job(src, b, [b]);
  if (b.byteLength !== 0) throw new Error("copie au lieu de transfert");
  const a = new Uint8Array(r); if (a[0] !== 42 || a[a.length - 1] !== 24) throw new Error("contenu faux");
  return ms(t);
});

/* 13. Mémoire */
T("Mémoire : allocation progressive jusqu'à 2 Go", async () => {
  const hold = []; let mo = 0;
  try { while (mo < 2048) { const a = new Uint8Array(128 << 20); for (let i = 0; i < a.length; i += 4096) a[i] = 1; hold.push(a); mo += 128; } }
  catch (e) { hold.length = 0; return `LIMITE atteinte à ${mo} Mo`; }
  hold.length = 0; return `2048 Mo alloués et touchés`;
});

/* 14. JSON géant */
T("JSON : objet de 1 000 000 d'entrées, stringify + parse", async () => {
  const o = []; for (let i = 0; i < 1e6; i++) o.push({ id: i, nom: "client-" + i, solde: i * 1.5, tags: ["a", "b"] });
  const t = performance.now(), s = JSON.stringify(o), p = JSON.parse(s);
  if (p.length !== 1e6 || p[999999].nom !== "client-999999") throw new Error("JSON faux");
  return `${(s.length / 1048576).toFixed(0)} Mo en ${ms(t)}`;
});

/* 15. IndexedDB */
T("IndexedDB : 200 000 écritures + index + requête", () => new Promise((ok, ko) => {
  if (!window.indexedDB) return ko(new NonSupporte("IndexedDB absent"));
  indexedDB.deleteDatabase("xl-defi");
  const rq = indexedDB.open("xl-defi", 1), t = performance.now();
  rq.onupgradeneeded = () => rq.result.createObjectStore("d", { keyPath: "id" }).createIndex("cat", "cat");
  rq.onerror = () => ko(rq.error);
  rq.onsuccess = () => {
    const db = rq.result, tx = db.transaction("d", "readwrite"), st = tx.objectStore("d");
    for (let i = 0; i < 200000; i++) st.put({ id: i, cat: i % 50, v: "x".repeat(20) });
    tx.onerror = () => ko(tx.error);
    tx.oncomplete = () => {
      const c = db.transaction("d").objectStore("d").index("cat").count(IDBKeyRange.only(7));
      c.onsuccess = () => { db.close(); indexedDB.deleteDatabase("xl-defi");
        c.result === 4000 ? ok(`${ms(t)} · index ok`) : ko(new Error("compte " + c.result)); };
    };
  };
}), 90000);

/* 16. DOM massif */
T("DOM : 50 000 lignes + mise en page forcée + tri en direct", async () => {
  const box = $("dom"), t = performance.now(), fr = document.createDocumentFragment();
  for (let i = 0; i < 50000; i++) { const d = document.createElement("div"); d.textContent = `ligne ${i} · ${(i * 7919) % 10007}`; d.dataset.k = (i * 7919) % 10007; fr.appendChild(d); }
  box.appendChild(fr); const h = box.scrollHeight;
  [...box.children].sort((a, b) => a.dataset.k - b.dataset.k).forEach((n) => box.appendChild(n));
  const h2 = box.scrollHeight, n = box.children.length; box.textContent = "";
  if (n !== 50000 || h === 0 || h !== h2) throw new Error("DOM incohérent");
  return ms(t);
});

/* 17. Regex + Intl */
T("Regex Unicode + Intl (100 000 formats de dates/monnaies)", async () => {
  const t = performance.now(), re = /\p{L}+/gu, txt = "Électron vs Xlectron — café naïve über 東京 ".repeat(20000);
  const mots = txt.match(re).length;
  const nf = new Intl.NumberFormat("fr-FR", { style: "currency", currency: "EUR" }), df = new Intl.DateTimeFormat("fr-FR", { dateStyle: "full" });
  let l = 0; for (let i = 0; i < 100000; i++) l += nf.format(i * 1.37).length + df.format(new Date(1e12 + i * 864e5)).length;
  if (mots !== 140000) throw new Error("regex : " + mots);
  return `${mots} mots, ${ms(t)}`;
});

/* moteur de course */
function ligne(i, nom) { const tr = document.createElement("tr"); tr.innerHTML = `<td>${i + 1}</td><td>${nom}</td><td class="st">…</td><td class="det"></td>`; $("res").appendChild(tr); return tr; }
async function lancer() {
  $("go").disabled = true; $("res").textContent = ""; let ok = 0, nsup = 0, ko = 0; const t0 = performance.now(), rapport = [];
  for (let i = 0; i < tests.length; i++) {
    const { nom, fn, tmax } = tests[i], tr = ligne(i, nom), st = tr.querySelector(".st"), det = tr.querySelector(".det");
    st.textContent = "en cours"; st.className = "st run";
    await new Promise((r) => setTimeout(r, 30));
    let etat, msg;
    try {
      msg = await Promise.race([fn(), new Promise((_, k) => setTimeout(() => k(new Error("délai dépassé " + tmax / 1000 + " s")), tmax))]);
      etat = "OK"; ok++;
    } catch (e) {
      if (e instanceof NonSupporte) { etat = "NON SUPPORTÉ"; nsup++; } else { etat = "ÉCHEC"; ko++; }
      msg = e.message || String(e);
    }
    st.textContent = etat; st.className = "st " + (etat === "OK" ? "ok" : etat === "ÉCHEC" ? "ko" : "ns"); det.textContent = msg;
    rapport.push(`${String(i + 1).padStart(2)}. [${etat}] ${nom} — ${msg}`);
    $("score").textContent = `${ok}/${tests.length}`;
  }
  const tot = ((performance.now() - t0) / 1000).toFixed(1);
  const txt = `XLECTRON DÉFI — ${ok} OK, ${nsup} non supportés, ${ko} échecs, ${tot} s\nMoteur : ${navigator.userAgent}\nCœurs : ${navigator.hardwareConcurrency}\n\n` + rapport.join("\n");
  $("rapport").textContent = txt; console.log(txt);
  $("go").disabled = false;
}
$("go").addEventListener("click", lancer);
$("ua").textContent = navigator.userAgent;
setTimeout(lancer, 500);
S
echo "=== Compilation ==="
node xlectron.mjs build "$APP" --platform all || { echo "[XX] build échoué"; exit 1; }
BIN="dist/$APP-linux-x64"
[ -x "$BIN" ] || { echo "[XX] binaire absent : $BIN"; ls dist; exit 1; }
node xlectron.mjs info "$BIN"
echo "=== Lancement ==="
nohup "./$BIN" > /tmp/xl-defi.log 2>&1 &
echo "[OK] lancé — les 17 épreuves démarrent seules (1 à 3 min). Journal : /tmp/xl-defi.log"
