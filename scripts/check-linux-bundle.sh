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

uv run pyi-archive_viewer -b -r "$BINARY" > "$LIST"

status=0

REQUIRED=(
    PySide6/Qt/plugins/platforms/libqwayland.so
    PySide6/Qt/plugins/platforms/libqxcb.so
    libLayerShellQtInterface.so.6
    layershell/plugins/wayland-shell-integration/liblayer-shell.so
    layershell/qml/org/kde/layershell/qmldir
)
for file in "${REQUIRED[@]}"; do
    if ! grep -qxF " $file" "$LIST"; then
        echo "missing: $file"
        status=1
    fi
done

# Qt のライブラリは PySide6/Qt/lib 以下にだけあるべき。バンドル直下にあると
# wheel の Qt より先に読み込まれ、バージョンやビルドの違う Qt が混ざってしまう。
if grep -qE '^ libQt6[^/]*\.so' "$LIST"; then
    echo "unexpected Qt libraries at the top level of the bundle:"
    grep -E '^ libQt6[^/]*\.so' "$LIST"
    status=1
fi

if [ "$status" -eq 0 ]; then
    echo "bundle check passed: $BINARY"
fi
exit "$status"
