"""
Wayland の wlr-layer-shell プロトコルで画面端に固定表示するオーバーレイ通知。

QtWidgetsの通常ウィンドウはWaylandではクライアント側から絶対位置を指定できず
コンポジタ任せの位置(だいたい中央)に出てしまう(notify.py参照)。KDEの
layer-shell-qt が提供する公式QMLモジュール `org.kde.layershell` を使うと、
layer-shellサーフェスとして画面端にアンカーできる。

`org.kde.layershell` は Nix flakes 版では flake.nix が、 PyInstaller 版では同梱分
(scripts/build-layer-shell-qt.sh)が提供する(Linux固有・Wayland+wlr-layer-shell対応
コンポジタ限定)。無い/読み込めない環境ではインポートまたはQMLロードが失敗するので、
呼び出し側でフォールバックすること。
"""

from __future__ import annotations

import sys
from pathlib import Path

from PySide6.QtCore import QCoreApplication
from PySide6.QtGui import QColor, QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow, QSGRendererInterface

_QML_PATH = Path(__file__).resolve().parent / "qml" / "overlay_notification.qml"


def _add_bundled_layershell_paths(engine: QQmlApplicationEngine) -> None:
    """PyInstaller 版では同梱した layer-shell-qt (scripts/build-layer-shell-qt.sh) を参照させる。

    システムの layer-shell-qt は同梱の Qt とバージョンが合わず読み込めないため、
    同梱分をシステムのものより優先して探させる。
    """
    if not getattr(sys, "frozen", False):
        return
    base = Path(getattr(sys, "_MEIPASS", Path(sys.executable).resolve().parent)) / "layershell"
    QCoreApplication.addLibraryPath(str(base / "plugins"))
    engine.addImportPath(str(base / "qml"))


class LayerShellOverlayNotification:
    """notify.OverlayNotification と同じインターフェースを持つlayer-shell版。"""

    def __init__(self) -> None:
        # 角丸矩形とテキストだけの通知なので、softwareレンダラーにしてGLへの依存自体をなくす
        # NixOS でシステムの Mesa と flake.lock の glibc のバージョン食い違いで qFatal が起きる対処
        QQuickWindow.setGraphicsApi(QSGRendererInterface.GraphicsApi.Software)
        self._engine = QQmlApplicationEngine()
        _add_bundled_layershell_paths(self._engine)
        self._engine.load(str(_QML_PATH))
        if not self._engine.rootObjects():
            raise RuntimeError(f"failed to load {_QML_PATH}")
        self._window = self._engine.rootObjects()[0]
        self._seq = 0

    def set_monitor(self, name: str | None) -> None:
        screen = None
        if name:
            screen = next((s for s in QGuiApplication.screens() if s.name() == name), None)
        self._window.setProperty("targetScreen", screen)
        self._window.setProperty("useTargetScreen", screen is not None)

    def show_message(self, title: str, message: str, accent: QColor) -> None:
        self._seq += 1
        self._window.setProperty("titleText", title)
        self._window.setProperty("messageText", message)
        self._window.setProperty("accentColor", accent)
        self._window.setProperty("messageSeq", self._seq)
