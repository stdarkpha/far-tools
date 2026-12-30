#!/bin/sh
# Build target/FarTools-x86_64.AppImage from target/release/fartools.
# Needs a self-contained Qt (Qt installer, aqtinstall) whose bin is first on PATH.
set -eu
cd "$(dirname "$0")/.."
tools=target/appimage app=target/AppDir

# Pinned: these programs end up in, or produce, what people download.
fetch() {
    [ -f "$tools/$3" ] || curl -sSfL -o "$tools/$3" "https://github.com/$1/releases/download/$2/$3"
    echo "$4  $tools/$3" | sha256sum -c --quiet
    chmod +x "$tools/$3"
}
mkdir -p "$tools"
fetch linuxdeploy/linuxdeploy 1-alpha-20251107-1 linuxdeploy-x86_64.AppImage \
    c20cd71e3a4e3b80c3483cef793cda3f4e990aca14014d23c544ca3ce1270b4d
fetch linuxdeploy/linuxdeploy-plugin-qt 1-alpha-20250213-1 linuxdeploy-plugin-qt-x86_64.AppImage \
    15106be885c1c48a021198e7e1e9a48ce9d02a86dd0a1848f00bdbf3c1c92724
fetch AppImage/type2-runtime 20251108 runtime-x86_64 \
    2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d

rm -rf "$app"
mkdir -p "$app/usr/plugins"
cat > "$tools/fartools.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=FarTools
Comment=Many file tools, one shortcut
Exec=fartools
Icon=fartools
Categories=Utility;FileTools;
EOF
# linuxdeploy accepts icons up to 512 px.
"$(command -v magick || command -v convert)" src/qml/assets/icon.png -resize 512x512 "$tools/fartools.png"

# The scan of the QML imports misses plugins that Qt only loads at run time.
plugins=$(qmake -query QT_INSTALL_PLUGINS)
for dir in wayland-decoration-client wayland-graphics-integration-client wayland-shell-integration; do
    cp -r "$plugins/$dir" "$app/usr/plugins/"
done
mkdir -p "$app/usr/plugins/platformthemes"
cp "$plugins/platformthemes/libqxdgdesktopportal.so" "$app/usr/plugins/platformthemes/"

export APPIMAGE_EXTRACT_AND_RUN=1 NO_STRIP=1 QML_SOURCES_PATHS=src/qml
export EXTRA_PLATFORM_PLUGINS="libqwayland.so;libqoffscreen.so"
export LDAI_RUNTIME_FILE="$PWD/$tools/runtime-x86_64" LDAI_OUTPUT=target/FarTools-x86_64.AppImage
QMAKE=$(command -v qmake)
export QMAKE
"$tools/linuxdeploy-x86_64.AppImage" --appdir "$app" --executable target/release/fartools \
    --desktop-file "$tools/fartools.desktop" --icon-file "$tools/fartools.png" --plugin qt --output appimage
echo "Built $LDAI_OUTPUT"
