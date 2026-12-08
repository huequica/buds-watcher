#!/usr/bin/env bash
# Linux 版バイナリ(PyInstaller)に同梱する layer-shell-qt をビルドする。
#
# layer-shell-qt は Qt の private API (QtWaylandClient の内部クラス) を使うため、
# 実行時に読み込まれる Qt と完全に同じバージョンでビルドしないと読み込みに失敗する。
# システムの layer-shell-qt はディストリの Qt 向けにビルドされていて PySide6 の wheel が
# 同梱する Qt とはバージョンが一致しないので、wheel と同じバージョンの公式 Qt SDK を
# 使って自前でビルドし、バイナリに同梱する(#23)。
#
# 必要なもの:
#   - 環境変数 QT_ROOT_DIR: PySide6 と同じバージョンの Qt SDK (gcc_64) のパス
#     (CI では jurplel/install-qt-action が設定する)
#   - cmake, ninja, pkg-config, wayland-scanner, wayland-protocols, libxkbcommon, OpenGL のヘッダ
#
# 成果物は build/layer-shell-qt/install 以下に出力する:
#   lib/libLayerShellQtInterface.so.6
#   plugins/wayland-shell-integration/liblayer-shell.so
#   qml/org/kde/layershell/
set -euo pipefail

: "${QT_ROOT_DIR:?QT_ROOT_DIR に PySide6 と同じバージョンの Qt SDK のパスを指定してください}"

# layer-shell-qt 6.8.3 は Qt 6.11.0 以上 / ECM 6.30.0 以上が必要
ECM_VERSION=6.32.0
ECM_SHA256=305f4e2b82eb073be6ac3e50ace85578b3c0c409be262ccc51d445449e3d9312
LAYER_SHELL_QT_VERSION=6.8.3
LAYER_SHELL_QT_SHA256=af3e56be10eb95a5993600449d6c811a08d491f7905c40a1203040b5baf98f9e

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
WORK="$REPO_ROOT/build/layer-shell-qt"
PREFIX="$WORK/install"
ECM_PREFIX="$WORK/ecm"

rm -rf "$WORK"
mkdir -p "$WORK"

fetch() {
    local url=$1 sha256=$2 dest=$3
    curl -fsSL -o "$dest" "$url"
    echo "$sha256  $dest" | sha256sum -c -
    tar xf "$dest" -C "$WORK"
}

ECM_MINOR=${ECM_VERSION%.*}
fetch "https://download.kde.org/stable/frameworks/$ECM_MINOR/extra-cmake-modules-$ECM_VERSION.tar.xz" \
    "$ECM_SHA256" "$WORK/ecm.tar.xz"
fetch "https://download.kde.org/stable/plasma/$LAYER_SHELL_QT_VERSION/layer-shell-qt-$LAYER_SHELL_QT_VERSION.tar.xz" \
    "$LAYER_SHELL_QT_SHA256" "$WORK/layer-shell-qt.tar.xz"

cmake -S "$WORK/extra-cmake-modules-$ECM_VERSION" -B "$WORK/ecm-build" -G Ninja \
    -DCMAKE_INSTALL_PREFIX="$ECM_PREFIX" \
    -DBUILD_TESTING=OFF \
    -DBUILD_HTML_DOCS=OFF -DBUILD_MAN_DOCS=OFF -DBUILD_QTHELP_DOCS=OFF
cmake --install "$WORK/ecm-build"

cmake -S "$WORK/layer-shell-qt-$LAYER_SHELL_QT_VERSION" -B "$WORK/lsq-build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_PREFIX_PATH="$QT_ROOT_DIR;$ECM_PREFIX" \
    -DCMAKE_INSTALL_PREFIX="$PREFIX" \
    -DCMAKE_INSTALL_LIBDIR=lib \
    -DKDE_INSTALL_QTPLUGINDIR=plugins \
    -DKDE_INSTALL_QMLDIR=qml \
    -DCMAKE_SKIP_INSTALL_RPATH=ON \
    -DBUILD_TESTING=OFF
cmake --build "$WORK/lsq-build"
cmake --install "$WORK/lsq-build"

echo "layer-shell-qt installed to $PREFIX"
