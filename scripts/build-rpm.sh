#!/usr/bin/env bash
# Build Sailfish OS aarch64 RPM for MeFish (harbour-mefish).
# Runs inside saildroid-dev:ubuntu24-arm64 with /work (mefish) and /qt56 (Sailfish Qt 5.6 sysroot).
set -euo pipefail

REPO="${1:-/work}"
OUT_DIR="$REPO/dist"
TOP="/tmp/mefish-rpmbuild"
STAGE="$TOP/STAGE"
APP_ROOT="$STAGE/usr/share/harbour-mefish"

echo "[1/4] Compiling MeFish native Qt 5.6.3 C++ plugin & standalone binary..."
make -C "$REPO" clean
make -C "$REPO" -j"$(nproc)"
strip --strip-unneeded "$REPO/build/harbour-mefish" "$REPO/build/libmefishplugin.so"

echo "[2/4] Generating Sailfish hicolor icons & staging RPM tree..."
rm -rf "$TOP"
mkdir -p \
    "$TOP"/{BUILD,RPMS,SOURCES,SPECS,SRPMS} \
    "$STAGE/usr/bin" \
    "$STAGE/usr/lib64/qt5/qml/MeFish" \
    "$STAGE/usr/share/applications" \
    "$APP_ROOT"/{qml,assets,lipstick}

install -m 0755 "$REPO/build/harbour-mefish" "$STAGE/usr/bin/harbour-mefish"
install -m 0755 "$REPO/scripts/mefish-ctl" "$STAGE/usr/bin/mefish-ctl"
install -m 0755 "$REPO/build/libmefishplugin.so" "$STAGE/usr/lib64/qt5/qml/MeFish/libmefishplugin.so"
install -m 0644 "$REPO/src/plugin/qmldir" "$STAGE/usr/lib64/qt5/qml/MeFish/qmldir"
install -m 0644 "$REPO/packaging/harbour-mefish.desktop" "$STAGE/usr/share/applications/harbour-mefish.desktop"

cp -a "$REPO/qml/." "$APP_ROOT/qml/"
cp -a "$REPO/assets/." "$APP_ROOT/assets/"
cp -a "$REPO/lipstick/." "$APP_ROOT/lipstick/"
find "$APP_ROOT" -type f -exec chmod 0644 {} +

for sz in 86 108 128 172; do
    mkdir -p "$STAGE/usr/share/icons/hicolor/${sz}x${sz}/apps"
    install -m 0644 "$REPO/packaging/icons/${sz}x${sz}/apps/harbour-mefish.png" \
        "$STAGE/usr/share/icons/hicolor/${sz}x${sz}/apps/harbour-mefish.png"
done

echo "[3/4] Checking ELF dependencies..."
readelf -d "$STAGE/usr/bin/harbour-mefish" "$STAGE/usr/lib64/qt5/qml/MeFish/libmefishplugin.so" | grep -E "File:|NEEDED"

echo "[4/4] Building RPM..."
rpmbuild -bb \
    --define "_topdir $TOP" \
    --define "stage_dir $STAGE" \
    "$REPO/packaging/harbour-mefish.spec"

mkdir -p "$OUT_DIR"
rm -f "$OUT_DIR"/harbour-mefish-*.rpm "$OUT_DIR"/harbour-mefish-*.sha256
RPM_FILE=$(ls "$TOP/RPMS/aarch64/"harbour-mefish-*.rpm | head -n 1)
cp -f "$RPM_FILE" "$OUT_DIR/"
BASE=$(basename "$RPM_FILE")
(cd "$OUT_DIR" && sha256sum "$BASE" > "${BASE}.sha256")
ls -lh "$OUT_DIR/$BASE"
cat "$OUT_DIR/${BASE}.sha256"
rm -rf "$TOP" "$REPO/build"
