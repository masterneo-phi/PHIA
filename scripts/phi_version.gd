class_name PhiVersion
extends RefCounted
## PHIA のバージョン番号。番号の定義はここだけ（main の VERSION は
## これを参照する）。メニューの項目とバージョン情報ダイアログは、
## ここを見て表示する。NeoPHI の phi_version.gd と同じ形。

const VERSION := "0.1.115"
## 作者名。バージョン情報ダイアログにだけ出す。
const AUTHOR := "Master NEO"


## バージョン情報ダイアログの本文。NeoPHI と同じ並び:
## 名前 / 副題 / バージョン / 作者 / Godot 版数。
static func about_text() -> String:
	return "PHIA\nPHI Advance (Phantasmal Island 3D Client)\nバージョン " + VERSION + "\n作者 " + AUTHOR + "\nGodot " + str(Engine.get_version_info()["string"])
