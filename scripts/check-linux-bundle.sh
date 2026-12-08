#!/usr/bin/env bash
# PyInstaller で作った Linux 版バイナリに、起動と Wayland での通知表示に必要な Qt の
# ファイルが入っているかを確認する。
#
# CI で Qt SDK の Qt が PySide6 の wheel の Qt より先に見つかる状態で PyInstaller を
# 実行すると、ビルド自体は成功するのにプラットフォームプラグインが同梱されず
# 起動できないバイナリができてしまうため、ビルド後にこのスクリプトで検出する。
#
# 使い方: scripts/check-linux-bundle.sh [バイナリのパス(既定: dist/buds-watcher)]
set -euo pipefail

BINARY=${1:-dist/buds-watcher}
LIST=$(mktemp)
trap 'rm -f "$LIST"' EXIT

# 一覧は「位置, 長さ, 展開後の長さ, 圧縮の有無, 'typecode', 'パス'」の形式。
# typecode は 'b' が実体のバイナリ、'n' がシンボリックリンク。
uv run pyi-archive_viewer -r "$BINARY" > "$LIST"

status=0

REQUIRED=(
    PySide6/Qt/plugins/platforms/libqwayland.so
    PySide6/Qt/plugins/platforms/libqxcb.so
    libLayerShellQtInterface.so.6
    layershell/plugins/wayland-shell-integration/liblayer-shell.so
    layershell/qml/org/kde/layershell/qmldir
)
for file in "${REQUIRED[@]}"; do
    if ! grep -qF ", '$file'" "$LIST"; then
        echo "missing: $file"
        status=1
    fi
done

# Qt のライブラリの実体は PySide6/Qt/lib 以下にだけあるべき(PyInstaller は直下に
# そこへのシンボリックリンクを置くので、それは問題ない)。実体が直下にあると wheel の
# Qt より先に読み込まれ、バージョンやビルドの違う Qt が混ざってしまう。
TOP_LEVEL_QT="'b', 'libQt6[^/']*\.so"
if grep -qE "$TOP_LEVEL_QT" "$LIST"; then
    echo "unexpected Qt libraries at the top level of the bundle:"
    grep -E "$TOP_LEVEL_QT" "$LIST"
    status=1
fi

if [ "$status" -eq 0 ]; then
    echo "bundle check passed: $BINARY"
fi
exit "$status"
