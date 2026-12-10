# Xlectron

**Un site HTML/CSS/JS devient une vraie app desktop — Windows, macOS, Linux —
sans Chromium embarqué, sans Node embarqué, en dizaines de kilo-octets.**

Xlectron est un bâtisseur inspiré d'Electron, à son poids de plume : là où une
application Electron minimale pèse dans les ~100 Mo une fois installée (un
navigateur complet et un runtime dans chaque app), Xlectron rend l'interface
avec la webview **déjà présente** sur la machine et embarque uniquement vos
fichiers.

Mesure réelle (binaire Linux de la démo, interface et app incluses) :

| | Xlectron | App Electron minimale |
|---|---|---|
| poids | ~20 Ko | ~100 000 Ko |
| moteur | webview du système | Chromium embarqué |
| runtime | aucun | Node.js embarqué |
| requêtes réseau | 0 | 0 |

Ratio : environ **5 100 fois plus léger** — l'objectif « 88 fois moins lourd »
est dépassé d'un facteur ~58.

---

## Installation

Aucune dépendance npm. Il faut :

- **Linux** : `gcc`, `zlib` (paquets `build-essential`, `zlib1g-dev`) et pour
  l'exécution `libgtk-3-0` + `libwebkit2gtk-4.1-0` (présents sur les distros
  desktop, aucune en-tête de dev requise : le lanceur charge tout
  dynamiquement).
- **Windows** : rien pour lancer (`run.cmd`) ; MinGW ou MSVC seulement pour
  fabriquer un `.exe` autonome.
- **macOS** : les outils en ligne de commande Apple gratuits (`xcode-select
  --install`).

## Utilisation

```sh
# créer une app de départ
node xlectron.mjs init "Mon App"

# compiler + empaqueter (Linux par défaut)
node xlectron.mjs build mon-app

# toutes les cibles
node xlectron.mjs build mon-app --platform all

# options
node xlectron.mjs build mon-app --width 1400 --height 900 --title "Mon App"

# diagnostiquer les webviews du système
node xlectron.mjs doctor

# inspecter un binaire packé
node xlectron.mjs info dist/mon-app-linux-x64
```

Configuration par `xlectron.json` dans le dossier de l'app :

```json
{
  "name": "mon-app",
  "title": "Mon App",
  "width": 1200,
  "height": 800,
  "version": "1.0",
  "entry": "index.html"
}
```

## Ce que produit chaque cible

- **Linux** — `dist/<app>-linux-x64` : un seul fichier, auto-suffisant.
  Le lanceur C charge GTK et WebKitGTK *dynamiquement* (`dlopen`) : le binaire
  compile même sans paquets de dev, et reste minuscule. Vos fichiers sont
  compressés dans un conteneur solidaire du binaire (format XLP, deflate),
  extraits au lancement vers `~/.cache/xlectron/<app>`.
  Options du binaire : `--xlectron-info`, `--xlectron-extract`,
  `--xlectron-doctor`.

- **Windows** — `dist/<app>-windows/` :
  - `run.cmd` : lancement immédiat, aucune compilation — ouvre l'app dans une
    fenêtre Edge/Chrome en mode app (sans barre de navigateur) ;
  - `xlectron_win.c` + `build.cmd` : fabrique un vrai `.exe` autonome si un
    compilateur C est disponible (l'exécutable lit `app.xlp` à côté de lui).

- **macOS** — `dist/<app>-macos/` : `launcher.swift` (AppKit + WKWebView,
  auto-extracteur du même conteneur) et `build.sh` qui assemble le `.app`
  complet en une commande.

## Le conteneur XLP

Format interne, documenté dans les sources :

```
[ ELF/EXE ][ conteneur XLP : « XLPK », u16 nb, { u16 lenNom, nom, u64 taille,
u32 crc32, u8 méthode (0 brut / 1 deflate), u64 taille compressée, données } ]
[ pied 16 octets : « XLPACK01 » + u64 taille du conteneur ]
```

## Limites honnêtes (v1)

- Le rendu dépend de la webview du système : sur Linux il faut WebKitGTK
  installé (le cas sur quasiment toute distro desktop), sur Windows le mode
  instantané utilise Edge/Chrome, sur macOS WKWebView est toujours là.
- Pas (encore) d'API natives côté JS (fs, menus…), pas d'icône de fenêtre
  personnalisée, pas de signateur de paquets `.exe`/`.app`.
- Le lanceur Windows et le lanceur macOS ne sont pas compilés ici (pas de
  mingw ni de swiftc dans l'atelier) : leurs sources sont fournies et
  s'assemblent en une commande sur la machine cible.

## Licence

MIT, comme l'inspiration. Fait d'un seul tenant, sans dépendance.
