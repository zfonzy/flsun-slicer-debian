#!/usr/bin/env bash
#
# Build an unofficial Debian package of FlsunSlicer for Debian 13 (trixie).
#
# Usage:
#   ./build-debian.sh            # configure + build + package
#   JOBS=8 ./build-debian.sh     # limit parallelism
#   SKIP_BUILD=1 ./build-debian.sh  # only re-package an existing build tree
#
set -euo pipefail

umask 022

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

PKG_NAME="flsunslicer"
VERSION="${VERSION:-2.0.6}"
REVISION="${REVISION:-4}"
ARCH="$(dpkg --print-architecture)"
JOBS="${JOBS:-$(nproc)}"
BUILD_DIR="${BUILD_DIR:-$ROOT/build}"
STAGE_DIR="${STAGE_DIR:-$BUILD_DIR/deb-stage}"
OUT_DIR="${OUT_DIR:-$ROOT/dist}"

MAINTAINER="${MAINTAINER:-zfonzy <174057958+zfonzy@users.noreply.github.com>}"
HOMEPAGE="https://github.com/zfonzy/flsun-slicer-debian"

MULTIARCH="$(dpkg-architecture -qDEB_HOST_MULTIARCH)"
OPENVDB_MODULES="/usr/lib/${MULTIARCH}/cmake/OpenVDB"

log() { printf '\n==> %s\n' "$*"; }

if [[ "${SKIP_BUILD:-0}" != "1" ]]; then
    log "Configuring CMake"
    cmake -S "$ROOT" -B "$BUILD_DIR" -G Ninja \
        -DCMAKE_BUILD_TYPE=Release \
        -DSLIC3R_STATIC=OFF \
        -DSLIC3R_FHS=ON \
        -DSLIC3R_GTK=3 \
        -DSLIC3R_PCH=ON \
        -DSLIC3R_BUILD_TESTS=OFF \
        -DSLIC3R_ENABLE_FORMAT_STEP=ON \
        -DOPENVDB_FIND_MODULE_PATH="$OPENVDB_MODULES" \
        -DCMAKE_INSTALL_PREFIX=/usr

    log "Building FlsunSlicer (${JOBS} jobs)"
    cmake --build "$BUILD_DIR" --target FlsunSlicer -- -j "$JOBS"
fi

log "Installing into staging directory"
rm -rf "$STAGE_DIR"
DESTDIR="$STAGE_DIR" cmake --install "$BUILD_DIR"

log "Installing FLSUN T1 Max profiles and Klipper configuration"
T1MAX_DIR="$STAGE_DIR/usr/share/flsun-t1-max-slicer"
mkdir -p "$T1MAX_DIR"
cp -r "$ROOT/printer-t1-max/profils" "$ROOT/printer-t1-max/klipper" "$T1MAX_DIR/"
chmod -R a+rX "$T1MAX_DIR"
install -m 644 "$ROOT/printer-t1-max/README.md" "$T1MAX_DIR/README.md"

log "Stripping binaries"
OCCT_SO_PATH="$(find "$STAGE_DIR" -name 'OCCTWrapper.so' -print -quit)"
strip --strip-unneeded "$STAGE_DIR/usr/bin/FlsunSlicer" ${OCCT_SO_PATH:+"$OCCT_SO_PATH"}

log "Installing documentation, man pages and package metadata"
DOC_DIR="$STAGE_DIR/usr/share/doc/$PKG_NAME"
MAN_DIR="$STAGE_DIR/usr/share/man/man1"
mkdir -p "$DOC_DIR" "$MAN_DIR" "$STAGE_DIR/DEBIAN"
chmod 0755 "$STAGE_DIR/DEBIAN"
install -m 644 "$ROOT/packaging/debian/copyright" "$DOC_DIR/copyright"
gzip -9n -c "$ROOT/packaging/debian/changelog" > "$DOC_DIR/changelog.Debian.gz"
chmod 644 "$DOC_DIR/changelog.Debian.gz"
install -m 644 "$ROOT/packaging/debian/FlsunSlicer.1" "$DOC_DIR/FlsunSlicer.1"
gzip -9n -c "$ROOT/packaging/debian/FlsunSlicer.1" > "$MAN_DIR/FlsunSlicer.1.gz"
gzip -9n -c "$ROOT/packaging/debian/FlsunSlicer.1" > "$MAN_DIR/flsun-gcodeviewer.1.gz"
chmod 644 "$MAN_DIR/FlsunSlicer.1.gz" "$MAN_DIR/flsun-gcodeviewer.1.gz"

log "Resolving shared library dependencies"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT
mkdir -p "$WORK_DIR/debian"
cat > "$WORK_DIR/debian/control" <<EOF
Source: ${PKG_NAME}
Section: misc
Priority: optional
Maintainer: ${MAINTAINER}
Build-Depends: debhelper-compat (= 13)
Standards-Version: 4.7.0

Package: ${PKG_NAME}
Architecture: any
EOF
OCCT_SO="$(find "$STAGE_DIR" -name 'OCCTWrapper.so' -print -quit)"
DEPENDS="$(
    cd "$WORK_DIR" &&
    dpkg-shlibdeps -O "$STAGE_DIR/usr/bin/FlsunSlicer" ${OCCT_SO:+"$OCCT_SO"} \
        | sed -n 's/^shlibs:Depends=//p'
)"
INSTALLED_SIZE="$(du -sk --exclude=DEBIAN "$STAGE_DIR" | cut -f1)"

log "Writing package metadata"
mkdir -p "$STAGE_DIR/DEBIAN"
chmod 0755 "$STAGE_DIR/DEBIAN"
PKG_VERSION="${VERSION}-${REVISION}" \
DEPENDS="$DEPENDS" \
INSTALLED_SIZE="$INSTALLED_SIZE" \
MAINTAINER="$MAINTAINER" \
HOMEPAGE="$HOMEPAGE" \
ARCH="$ARCH" \
python3 - "$ROOT/packaging/debian/control" "$STAGE_DIR/DEBIAN/control" <<'PYEOF'
import os
import sys

template = open(sys.argv[1], encoding='utf-8').read()
values = {
    'VERSION': os.environ['PKG_VERSION'],
    'ARCH': os.environ['ARCH'],
    'MAINTAINER': os.environ['MAINTAINER'],
    'HOMEPAGE': os.environ['HOMEPAGE'],
    'INSTALLED_SIZE': os.environ['INSTALLED_SIZE'],
    'DEPENDS': os.environ['DEPENDS'],
}
for key, value in values.items():
    template = template.replace('@%s@' % key, value)
open(sys.argv[2], 'w', encoding='utf-8').write(template)
PYEOF
install -m 755 "$ROOT/packaging/debian/postinst" "$STAGE_DIR/DEBIAN/postinst"
install -m 755 "$ROOT/packaging/debian/postrm" "$STAGE_DIR/DEBIAN/postrm"

mkdir -p "$OUT_DIR"
DEB_FILE="$OUT_DIR/${PKG_NAME}_${VERSION}-${REVISION}_${ARCH}.deb"

log "Building $DEB_FILE"
dpkg-deb --root-owner-group -Zxz --build "$STAGE_DIR" "$DEB_FILE"

log "Checksum"
(cd "$OUT_DIR" && sha256sum "$(basename "$DEB_FILE")" | tee "$(basename "$DEB_FILE").sha256")

log "Done: $DEB_FILE"
