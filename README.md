# FlsunSlicer for Debian — unofficial build

Debian 13 (trixie) package of [FlsunSlicer](https://github.com/Flsun3d/FlsunSlicer) 2.0.6,
the FLSUN fork of PrusaSlicer, built from the upstream sources against the
system libraries shipped by Debian 13.

> **This is a community build.** It is not affiliated with, endorsed by or
> supported by FLSUN. Bug reports about this package belong here, not to FLSUN.

| | |
|---|---|
| Upstream version | FlsunSlicer 2.0.6 (tag `2.0.6`) |
| Fork version | 2.1.0 (this package: 2.1.0-1) |
| Package version | `2.1.0-1` |
| Target | Debian 13 "trixie", amd64 |
| License | AGPL-3.0 (see `LICENSE`) |

## Installation

```bash
sudo apt install ./flsunslicer_2.1.0-1_amd64.deb
```

Then launch **FlsunSlicer** from the application menu, or run `FlsunSlicer`.

Uninstall:

```bash
sudo apt remove flsunslicer        # keeps user configuration
sudo apt purge flsunslicer         # removes everything
```

## Companion content: FLSUN T1 Max profiles and Klipper config

This repository also hosts the former `zfonzy/FLSun-T1-Max-Slicer` project,
merged here with its full history in [`printer-t1-max/`](printer-t1-max/).
**Since 2.1.0-1 the single `flsunslicer` package installs that material**, so
there is no separate `flsun-t1-max-slicer` package any more.

| Path in the package | Content |
|---|---|
| `/usr/share/flsun-t1-max-slicer/profils/impression/FLSUN T1 Max.ini` | print profile (speeds, accelerations, corner velocity 5) |
| `/usr/share/flsun-t1-max-slicer/profils/machine/FLSUN T1 Max.ini` | printer profile (bed, nozzle, start/end G-code, `M600` → `PAUSE`) |
| `/usr/share/flsun-t1-max-slicer/klipper/printer.cfg` | Klipper configuration with the resume flag and position cleanup |
| `/usr/share/flsun-t1-max-slicer/README.md` | upstream notes (speed table, corner velocity, emergency stop vs pause) |

They are reference files: the slicer does not import them automatically.
In FlsunSlicer use *Fichier > Importer > Importer une configuration* and pick the
`.ini` you need; `printer.cfg` is meant to be copied to the printer.

## Command line

```bash
FlsunSlicer --help                       # list actions and options
FlsunSlicer model.stl                    # open the GUI with a model
FlsunSlicer --export-gcode model.stl     # slice without GUI
FlsunSlicer --gcodeviewer model.gcode    # G-code preview
```

## Building from source

### 1. Dependencies

```bash
sudo apt-get install --no-install-recommends \
    $(grep -v '^#' packaging/debian-deps.txt | tr '\n' ' ')
```

The list is pinned in [`packaging/debian-deps.txt`](packaging/debian-deps.txt).
Tested toolchain: gcc 14.2, cmake 3.31.6, ninja, CGAL 6.0.1, wxWidgets 3.2.8,
TBB 2022.1, Boost 1.83, OpenVDB 10.0.1, OpenCASCADE 7.8.1, libbgcode
0.0~git20250220, NanoSVG 0.0~git20241219.

### 2. Build and package

```bash
./build-debian.sh                     # cmake configure + build + .deb
SKIP_BUILD=1 ./build-debian.sh        # re-package an existing build tree
JOBS=8 ./build-debian.sh              # limit parallelism
```

Output: `dist/flsunslicer_2.1.0-1_amd64.deb` plus its `.sha256`.

To produce the full set that is published (binary + source archive), also run:

```bash
git archive --format=tar.gz --prefix=flsun-slicer-debian-2.1.0-1/ HEAD \
    -o dist/flsunslicer_2.1.0-1_source.tar.gz
(cd dist && sha256sum flsunslicer_2.1.0-1_source.tar.gz \
    > flsunslicer_2.1.0-1_source.tar.gz.sha256)
```

A ready-to-use cover letter for a USB key (or any offline medium) is in
[`packaging/usb/LISEZ-MOI.txt`](packaging/usb/LISEZ-MOI.txt).

The script configures CMake with `-DSLIC3R_FHS=ON -DSLIC3R_GTK=3
-DSLIC3R_STATIC=OFF -DSLIC3R_ENABLE_FORMAT_STEP=ON`, installs into a staging
directory, strips the binaries, generates the `Depends` field with
`dpkg-shlibdeps`, then builds the archive with `dpkg-deb`.

## Changes compared to upstream 2.0.6

Upstream only publishes Windows and macOS builds and keeps no Linux packaging,
so the following changes were needed (see `patches/`):

1. **CGAL 6.0 compatibility** — `property_map()` now returns
   `std::optional<Property_map>`, so `.first` no longer compiles.
   Adapted in `src/libslic3r/CutSurface.cpp` and
   `tests/libslic3r/test_emboss.cpp`; added `<CGAL/AABB_traits.h>`.
   (Approach derived from the Debian patch by Laurent Rineau for
   prusa-slicer 2.9.2.)
2. **OpenCASCADE 7.8** — dropped the pinned `find_package(OpenCASCADE 7.6.2)`
   and use the 7.8 toolkit names (`TKDESTEP` instead of `TKSTEP`/`TKXDESTEP`).
3. **OpenVDB discovery** — use the Debian find modules via
   `-DOPENVDB_FIND_MODULE_PATH=/usr/lib/x86_64-linux-gnu/cmake/OpenVDB`
   (the bundled module requires `IlmBase::Half`, absent from Imath 3).
4. **expat** — do not re-create the `libexpat` interface target when the
   project's `FindEXPAT.cmake` already created it.
5. **Link against GLU** — `gluOrtho2D` was unresolved on Linux.
6. **wxWidgets 3.2.8** — two brace-initializer calls became ambiguous with
   `wxArrayString`; disambiguated in `PhysicalPrinterDialog.cpp` and
   `Plater.cpp`.
7. **FHS install rules** — install `FlsunSlicer.desktop` /
   `FlsunGcodeviewer.desktop` (instead of the PrusaSlicer ones), install the
   icons that actually exist (128/192 px), drop the duplicated install rule.
8. **`resources/data/userconfig.ini`** — upstream ships this file as a 4 KiB
   binary blob, which makes `GUI_App::load_language()` throw
   `'=' character not found in line` and abort at first start. Restored as a
   valid INI file (empty language → system language is used).
9. **Version** — `version.inc` set to 2.0.6 (upstream leaves 1.1.2 in the
   repository; their build scripts rewrite it).
10. **Path consistency (2.0.6-2)** — `WebPanel::installWebViewWidget()` built
    its installer path with a Windows separator and no separator on Linux
    (`resources_dir() + "\\MicrosoftEdgeWebview2Setup.exe"`). It is now
    Windows-only and composed with `boost::filesystem`; the Windows-only
    `resources/MicrosoftEdgeWebview2Setup.exe` (1.6 MB) is no longer shipped.
    `OCCTWrapper.so` moved from `/usr/bin` to
    `/usr/lib/<multiarch>/FlsunSlicer` (`SLIC3R_OCCT_WRAPPER_DIR`), so no
    shared object is installed in `PATH` any more.
11. **Relocatable paths (2.1.0-1)** — no install location is trusted blindly:
    the resources directory and the `OCCTWrapper.so` plugin are resolved by
    trying, in order, the build-time location, paths relative to the
    executable, and the dynamic loader search path (see below).

No behaviour change was made to slicing: the same sources produce the same
G-code as the upstream Windows build.

## Relocatable install (paths resolved at runtime)

The binary adapts to the layout it is started from instead of assuming
`/usr/share` and `/usr/lib`:

| What | Search order |
|---|---|
| Resources | `SLIC3R_FHS_RESOURCES` (build prefix, e.g. `/usr/share/FlsunSlicer`) → `<exe>/resources` → `<exe>/../share/FlsunSlicer` → `<exe>/../resources` (first directory containing `profiles/` wins) |
| `OCCTWrapper.so` | `$FLSUNSLICER_OCCT_WRAPPER_DIR` → `<exe>/OCCTWrapper.so` → `<exe>/../lib/FlsunSlicer/OCCTWrapper.so` → build-time `<libdir>/FlsunSlicer` → `OCCTWrapper.so` via the dynamic loader (`LD_LIBRARY_PATH`, `ldconfig`) |

Consequence: the same build works from `/usr`, `/usr/local`, `/opt/flsun`,
`~/apps/flsun` or an unpacked tarball — `bin/`, `share/FlsunSlicer/` and
`lib/FlsunSlicer/` simply have to stay side by side. When the plugin cannot be
loaded, the error message lists every path that was tried.

## Verification performed

| Check | Result |
|---|---|
| `cmake` configure (shared deps, FHS, GTK3, STEP) | OK |
| Full build, gcc 14.2, 12 jobs | OK |
| `FlsunSlicer --help` | OK, reports 2.0.6 |
| GUI start (Xvfb) | OK, reaches the configuration wizard, no exception |
| Headless slice (`--export-gcode` on a 20×20×10 mm cube) | OK, valid G-code |
| `sudo apt install ./flsunslicer_2.1.0-1_amd64.deb` | OK |
| `sudo apt purge flsunslicer` | OK, no leftovers |
| STEP import (`--export-stl` on a bogus .step) | OK, OpenCASCADE error proves `OCCTWrapper.so` loads from `/usr/lib/<multiarch>/FlsunSlicer` |
| Relocation: same binary copied to `/tmp/reloc/{bin,share,lib}` with `/usr/share/FlsunSlicer` and `/usr/lib/.../FlsunSlicer` hidden | OK — GUI starts from `../share/FlsunSlicer`, plugin loaded from `../lib/FlsunSlicer` |
| Negative control: relocation tree without its `share/` directory | OK — the GUI exits immediately instead of pretending to work |
| `lintian` | 0 error, 2 warnings |

## Known limitations

- **amd64 only** in the published release; other architectures build the same
  way (`ARCH` is taken from `dpkg --print-architecture`).
- **Wayland**: the GUI runs through GTK3/XWayland. Under a pure Wayland session
  `GDK_BACKEND=x11` may be needed.
- **STEP import** is enabled and requires the OpenCASCADE runtime packages
  listed in `Depends`.
- **Network discovery** (Bonjour/zeroconf) is untested; FLSUN printers can
  always be added by IP.
- **Webview** (`wxWebView`) is used by the FLSUN account/update panel and needs
  `libwebkit2gtk-4.1-0` (a `Recommends`, not a hard dependency).
- Lintian warnings left: a font duplicate with `fonts-noto-core` and the udev
  rules file shipped by upstream.
- Upstream profile bundle logs
  `flatten_configbundle_hierarchy: The preset *S1* inherits an unknown preset "*common*"`
  at startup; this comes from the FLSUN profiles and does not block slicing.

## License and attribution

FlsunSlicer is licensed under the **AGPL-3.0**; it is based on PrusaSlicer by
Prusa Research, which is itself derived from Slic3r by Alessandro Ranellucci
and the RepRap community. The full license text is in [`LICENSE`](LICENSE), the
copyright attributions in [`packaging/debian/copyright`](packaging/debian/copyright).
The original upstream README is kept as [`README.upstream.md`](README.upstream.md).

As required by the AGPL, the complete corresponding source code of this build
is this repository, including every patch applied on top of upstream 2.0.6.

---

# FlsunSlicer pour Debian — build non officiel

Paquet Debian 13 (trixie) de FlsunSlicer 2.0.6, le fork PrusaSlicer de FLSUN,
compilé depuis les sources amont contre les bibliothèques système de Debian 13.

> **Build communautaire.** Ce paquet n'est ni affilié, ni approuvé, ni supporté
> par FLSUN.

### Installation

```bash
sudo apt install ./flsunslicer_2.1.0-1_amd64.deb
FlsunSlicer          # ou via le menu Applications > Graphisme
```

### Compilation

```bash
sudo apt-get install --no-install-recommends \
    $(grep -v '^#' packaging/debian-deps.txt | tr '\n' ' ')
./build-debian.sh
```

Le paquet est produit dans `dist/` avec son empreinte SHA256.

### Corrections apportées à l'amont

Compatibilité CGAL 6 (`property_map` → `std::optional`), OpenCASCADE 7.8,
découverte d'OpenVDB via les modules Debian, cible `libexpat` dupliquée,
édition de liens GLU, ambiguïtés wxWidgets 3.2.8, règles d'installation FHS
(entrées de menu et icônes), et restauration de
`resources/data/userconfig.ini` livré corrompu en amont (plantage au premier
démarrage). Détail complet dans la section anglaise ci-dessus et dans `patches/`.

Aucune modification n'a été faite sur la chaîne de tranchage : les mêmes
sources produisent le même G-code que la version Windows amont.

### Connexion à l'imprimante, 22 décembre 2026

Le panneau Appareil charge l'interface web de l'imprimante. Au démarrage,
`WebPanel.cpp` lançait cette page trop tôt. WebKit affichait alors
`Could not connect to 192.168.1.19: No route to host`, et cette page d'erreur
restait affichée même quand l'imprimante répondait. Le gestionnaire d'erreur
était commenté, et `reLoad()` n'était jamais appelé.

Corrections :

- La page est chargée après la création du panneau, plus dans le constructeur.
- `OnWebViewError`, `OnWebViewLoaded` et `OnRetryTimer` sont branchés.
- Si l'imprimante ne répond pas, le panneau réessaie toutes les 5 minutes
  (`kRetryDelayMs = 5 * 60 * 1000`), sans abandonner après quelques essais.
- Un clic sur l'imprimante recharge la page si le dernier chargement a échoué.
- `WebPanel.cpp` et `PrintHostDialogs.cpp` lisent `ipconfig.ini` via
  `Slic3r::data_dir()`, c'est-à-dire le dossier XDG
  `~/.config/FlsunSlicer/ipconfig.ini`. L'ancien chemin
  `wxStandardPaths::GetUserDataDir()` pointait vers `~/.FlsunSlicer`, où
  l'adresse `FLSUN T1 Max=192.168.1.19` était encore enregistrée. Sans le
  fichier dans le dossier XDG, la liste Appareil restait vide.

### Limites connues

amd64 uniquement dans la release publiée, Wayland via XWayland, découverte
réseau (Bonjour) non testée, webview nécessitant `libwebkit2gtk-4.1-0`
(`Recommends`).

### Licence

AGPL-3.0 — voir `LICENSE`. Les sources complètes correspondant à ce binaire
sont ce dépôt, patchs inclus.
