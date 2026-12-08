"""
PyInstaller 標準の hook-PySide6.QtQml を上書きする。
pyinstaller の --additional-hooks-dir hooks で指定して使う。

標準の hook は PySide6 に含まれる全 QML モジュール(QtWebEngine、QtQuick3D など)を同梱するため、
バイナリが 200MB 超まで膨らむ。この app の QML は通知オーバーレイ(src/qml/overlay_notification.qml)
だけで、QtQml と QtQuick(Window を含む)しか使わないので、それらに限定して同梱する。
"""

from pathlib import Path, PurePath

from PyInstaller.utils.hooks.qt import add_qt6_dependencies, pyside6_library_info

# QtQml の qmldir は QtQml.Models と QtQml.WorkerScript を暗黙に import する
_QML_MODULE_DIRS = [
    "QtQml",
    "QtQml/Models",
    "QtQml/WorkerScript",
    "QtQuick",
    "QtQuick/Window",
]

hiddenimports, binaries, datas = add_qt6_dependencies(__file__)

_location = pyside6_library_info.location
_qml_src = Path(_location.get("QmlImportsPath") or _location["Qml2ImportsPath"]).resolve()
_qml_dest = PurePath(pyside6_library_info.qt_rel_dir) / "qml"

for _module_dir in _QML_MODULE_DIRS:
    _src_dir = _qml_src / _module_dir
    _dest_dir = str(_qml_dest / _module_dir)
    for _file in sorted(_src_dir.iterdir()):
        if not _file.is_file():
            continue
        if _file.suffix == ".so":
            binaries.append((str(_file), _dest_dir))
        else:
            datas.append((str(_file), _dest_dir))
