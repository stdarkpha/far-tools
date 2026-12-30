#!/bin/sh
# Cross-build target/windows-dist (portable) and target/FarTools-setup.exe.
# Needs: cargo-xwin, clang-cl, llvm-rc, lld-link, wine, and Windows Qt (same version as the
# host's) extracted into target/qt-windows.
set -eu
cd "$(dirname "$0")/.."
dist=target/windows-dist

QMAKE="$PWD/scripts/qmake-windows" XWIN_ARCH=x86_64 \
    cargo xwin build --release --locked --target x86_64-pc-windows-msvc

mkdir -p "$dist"
cp target/x86_64-pc-windows-msvc/release/fartools.exe "$dist/"
WINEDEBUG=-all wine target/qt-windows/bin/windeployqt.exe --release \
    --qmldir src/qml "$dist/fartools.exe"
# Qt's DLLs need the MSVC runtime.
[ -f "$dist/vc_redist.x64.exe" ] ||
    curl -sSfL -o "$dist/vc_redist.x64.exe" https://aka.ms/vs/17/release/vc_redist.x64.exe

nsis=target/nsis-3.11
if [ ! -f "$nsis/makensis.exe" ]; then
    curl -sSfL -o target/nsis.zip https://downloads.sourceforge.net/project/nsis/NSIS%203/3.11/nsis-3.11.zip
    python3 -m zipfile -e target/nsis.zip target
fi
version=$(sed -n 's/^version = "\(.*\)"/\1/p' Cargo.toml)
WINEDEBUG=-all wine "$nsis/makensis.exe" /V2 "/DVERSION=$version" scripts/installer.nsi
echo "Built $dist and target/FarTools-setup.exe"
