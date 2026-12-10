cat > ~/bench_xlectron_vs_electron.sh <<'XEOF'
#!/usr/bin/env bash
# bench_xlectron_vs_electron.sh — même app, mêmes fichiers, deux moteurs, mesures répétées
set -uo pipefail
N=${N:-5}; WAIT=${WAIT:-10}
XL=~/xlectron-1.0; APPSRC=$XL/xlectron-labo; XBIN=$XL/dist/xlectron-labo-linux-x64
B=~/bench-electron; OUT=~/bench-$(date +%Y%m%d-%H%M%S); mkdir -p "$OUT"; CSV=$OUT/mesures.csv
exec > >(tee "$OUT/rapport.txt") 2>&1
[ -x "$XBIN" ] || { echo "[XX] lance d'abord ~/xlectron_labo.sh"; exit 1; }
sudo -v || exit 1
command -v xdotool >/dev/null || sudo apt install -y xdotool || exit 1

echo "=== Machine ==="
lscpu | grep -m1 'Model name'; LC_ALL=C free -h | sed -n 2p; uname -r; echo "node $(node -v)"

echo "=== Préparation Electron : mêmes index.html, style.css, app.js ==="
mkdir -p "$B/app"; cp "$APPSRC"/index.html "$APPSRC"/style.css "$APPSRC"/app.js "$B/app/"
echo '{ "name":"electron-labo","version":"1.0.0","main":"main.js","private":true }' > "$B/package.json"
cat > "$B/main.js" <<'J'
const { app, BrowserWindow } = require("electron");
app.whenReady().then(() => {
  const w = new BrowserWindow({ width: 1200, height: 820, title: "Electron Labo", autoHideMenuBar: true });
  w.on("page-title-updated", (e) => e.preventDefault());
  w.loadFile(require("path").join(__dirname, "app", "index.html"));
});
app.on("window-all-closed", () => app.quit());
J
EBIN=$B/node_modules/electron/dist/electron
[ -x "$EBIN" ] || (cd "$B" && npm install --no-audit --no-fund electron@latest) || { echo "[XX] npm install electron"; exit 1; }
echo "Electron $("$EBIN" --version 2>/dev/null)"

desc(){ local c; echo "$1"; for c in $(pgrep -P "$1"); do desc "$c"; done; }
pss(){ local s=0 p v; for p in "$@"; do v=$(sudo awk '/^Pss:/{print $2}' /proc/$p/smaps_rollup 2>/dev/null); s=$((s+${v:-0})); done; echo $((s/1024)); }
rss(){ local s=0 p v; for p in "$@"; do v=$(ps -o rss= -p "$p" 2>/dev/null | tr -d ' '); s=$((s+${v:-0})); done; echo $((s/1024)); }
ticks(){ local s=0 p u st; for p in "$@"; do read -r u st < <(sed 's/.*) //' /proc/$p/stat 2>/dev/null | awk '{print $12, $13}'); s=$((s+${u:-0}+${st:-0})); done; echo $s; }
tuer(){ local t; t=$(desc "$1"); kill $t 2>/dev/null; sleep 2; kill -9 $t 2>/dev/null; }

mesure(){ # nom titre enregistrer(0/1) commande...
  local nom=$1 titre=$2 rec=$3; shift 3
  local t0 t1 pid wid pids c0 c1 cpu p r n ms
  t0=$(date +%s%N); "$@" >/dev/null 2>&1 & pid=$!
  wid=$(timeout 30 xdotool search --sync --onlyvisible --name "^${titre}\$" 2>/dev/null | head -1); t1=$(date +%s%N)
  [ -z "$wid" ] && { echo "  [XX] $nom : aucune fenêtre en 30 s"; tuer $pid; return; }
  ms=$(( (t1-t0)/1000000 )); sleep "$WAIT"
  pids=$(desc $pid); c0=$(ticks $pids); sleep 5; c1=$(ticks $pids)
  cpu=$(awk -v d=$((c1-c0)) -v hz="$(getconf CLK_TCK)" 'BEGIN{printf "%.1f", d/hz/5*100}')
  p=$(pss $pids); r=$(rss $pids); n=$(echo $pids | wc -w)
  [ "$rec" = 1 ] && echo "$nom,$ms,$p,$r,$cpu,$n" >> "$CSV"
  printf "  %-9s %s démarrage %5d ms | PSS %4d Mo | RSS %4d Mo | CPU au repos %5s %% | %2d processus\n" \
    "$nom" "$([ "$rec" = 1 ] || echo '(chauffe)')" "$ms" "$p" "$r" "$cpu" "$n"
  tuer $pid
}

pkill -f xlectron-labo-linux-x64; pkill -f "$B/node_modules/electron"; sleep 1
echo "moteur,demarrage_ms,pss_mo,rss_mo,cpu_pct,processus" > "$CSV"
echo "=== Chauffe (non comptée) ==="
mesure xlectron "Xlectron Labo" 0 "$XBIN"
mesure electron "Electron Labo" 0 "$EBIN" --no-sandbox "$B"
echo "=== $N essais, ordre alterné ==="
for i in $(seq 1 "$N"); do
  echo "Essai $i"
  if [ $((i%2)) -eq 1 ]; then
    mesure xlectron "Xlectron Labo" 1 "$XBIN"; mesure electron "Electron Labo" 1 "$EBIN" --no-sandbox "$B"
  else
    mesure electron "Electron Labo" 1 "$EBIN" --no-sandbox "$B"; mesure xlectron "Xlectron Labo" 1 "$XBIN"
  fi
done

echo; echo "=== Taille sur disque (ce qu'on livre) ==="
XS=$(stat -c %s "$XBIN"); ES=$(du -sb "$B/node_modules/electron/dist" | cut -f1)
printf "  Xlectron : %8d Ko (un fichier)\n  Electron : %8d Ko (dossier dist)\n  ratio    : %.0f×\n" $((XS/1024)) $((ES/1024)) "$(awk -v a=$ES -v b=$XS 'BEGIN{print a/b}')"

echo; echo "=== Résultat : moyenne ± écart-type sur $N essais ==="
awk -F, 'NR>1{n[$1]++; for(i=2;i<=6;i++){s[$1,i]+=$i; q[$1,i]+=$i*$i}}
END{ split("démarrage (ms)|mémoire PSS (Mo)|mémoire RSS (Mo)|CPU au repos (%)|processus",L,"|")
  printf "  %-18s %-20s %-20s %s\n","mesure","Xlectron","Electron","Electron / Xlectron"
  if(!n["xlectron"]||!n["electron"]){print "  [XX] données incomplètes"; exit}
  for(i=2;i<=6;i++){ mx=s["xlectron",i]/n["xlectron"]; me=s["electron",i]/n["electron"]
    vx=q["xlectron",i]/n["xlectron"]-mx*mx; ve=q["electron",i]/n["electron"]-me*me
    printf "  %-18s %8.1f ± %-9.1f %8.1f ± %-9.1f %s\n",L[i-1],mx,(vx>0?sqrt(vx):0),me,(ve>0?sqrt(ve):0),(mx>0?sprintf("%.1f×",me/mx):"–") } }' "$CSV"
echo; echo "Données brutes : $CSV | Rapport : $OUT/rapport.txt"
XEOF
chmod +x ~/bench_xlectron_vs_electron.sh && ~/bench_xlectron_vs_electron.sh
