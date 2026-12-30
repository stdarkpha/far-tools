#!/bin/sh
# Share the optional local LayerShellQt runtime between development and Lumen.
set -eu
lib="$(dirname "$0")/../target/layer/usr/lib"
if [ -d "$lib/qt6/qml/org/kde/layershell" ]; then
    lib="$(cd "$lib" && pwd)"
    export LD_LIBRARY_PATH="$lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    export QT_PLUGIN_PATH="$lib/qt6/plugins${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"
    export QML_IMPORT_PATH="$lib/qt6/qml${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"
fi
exec "$@"
