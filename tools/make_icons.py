#!/usr/bin/env python3
"""Generate PHIA's own Command Pallet / menu icons (assets/icons/*.png).

These are original fallback icons with the same order and meaning as
NeoPHI's toolbar.  At runtime a user's Philly/NeoPHI skin
(Skins/<skin>/Buttons/Index.txt + BMPs) takes priority and is read,
never bundled or modified; these generated icons are only used when
no skin button image is found.
"""
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "assets", "icons")
FONT = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
if not os.path.exists(FONT):
    FONT = "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"

# action -> (glyph, plate colour).  One readable glyph per command,
# coloured by family, in NeoPHI toolbar/menu order and meaning.
ICONS = {
    "Open": ("開", "#2e6b46"), "Close": ("閉", "#7a3030"),
    "ForceClose": ("強", "#7a3030"), "OpenAll": ("全", "#2e6b46"),
    "CloseAll": ("終", "#7a3030"), "ForceCloseAll": ("断", "#7a3030"),
    "ReadConfigFile": ("読", "#3a4a6b"), "SaveConfigFile": ("保", "#3a4a6b"),
    "NeoPHISettings": ("設", "#3a4a6b"), "LoadCharacterFile": ("人", "#3a4a6b"),
    "SaveCharacterFile": ("記", "#3a4a6b"), "GraphicsDir": ("画", "#3a4a6b"),
    "InitializeConfig": ("初", "#3a4a6b"), "InitializeGraCache": ("掃", "#3a4a6b"),
    "Exit": ("了", "#555555"),
    "Equip": ("装", "#6b4a2e"), "Unequip": ("外", "#6b4a2e"),
    "Read": ("看", "#6b4a2e"), "Write": ("書", "#6b4a2e"),
    "Erase": ("消", "#6b4a2e"), "Board": ("注", "#6b4a2e"),
    "Get": ("拾", "#6b4a2e"), "Put": ("置", "#6b4a2e"),
    "Use": ("使", "#6b4a2e"), "Sort": ("整", "#6b4a2e"),
    "FloorItem": ("品", "#6b4a2e"), "Spells": ("魔", "#4a2e6b"),
    "Pay": ("金", "#6b5a1e"), "Hit": ("攻", "#7a3030"),
    "Talk": ("話", "#2e5a6b"), "Check": ("見", "#2e5a6b"),
    "Skills": ("技", "#2e5a6b"), "Level": ("級", "#2e5a6b"),
    "SetCG": ("姿", "#2e5a6b"), "SendMail": ("送", "#3a4a6b"),
    "ReadMail": ("受", "#3a4a6b"), "DelMail": ("棄", "#3a4a6b"),
    "ServerVersion": ("版", "#3a4a6b"), "ActionSay": ("演", "#2e5a6b"),
    "FakeAction": ("偽", "#2e5a6b"), "WizList": ("覧", "#4a2e6b"),
    "WizEye": ("眼", "#4a2e6b"), "ChatMode": ("談", "#2e5a6b"),
    "Address": ("住", "#3a4a6b"), "WizardEye": ("瞳", "#4a2e6b"),
    "PartyEye": ("仲", "#4a2e6b"), "EagleEye": ("鷹", "#4a2e6b"),
    "EagleEyeText": ("文", "#4a2e6b"), "Identify": ("鑑", "#4a2e6b"),
    "Search": ("探", "#4a2e6b"), "WizardLock": ("鍵", "#4a2e6b"),
    "Unlock": ("解", "#4a2e6b"), "Detect": ("感", "#4a2e6b"),
    "Create": ("創", "#4a2e6b"), "Analyze": ("析", "#4a2e6b"),
    "Forget": ("忘", "#4a2e6b"), "Call": ("呼", "#4a2e6b"),
    "Return": ("帰", "#4a2e6b"), "WizardLight": ("光", "#6b5a1e"),
    "List": ("表", "#4a2e6b"), "Destroy": ("破", "#7a3030"),
    "ChargeSpell": ("充", "#4a2e6b"), "Appear": ("現", "#4a2e6b"),
    "Disappear": ("隠", "#4a2e6b"), "Cast": ("唱", "#4a2e6b"),
    "NewPrivWindow": ("窓", "#2e5a6b"), "Loud": ("声", "#7a3030"),
    "TalkAdd": ("加", "#2e5a6b"), "SayAllTabs": ("皆", "#2e5a6b"),
    "M21x15": ("広", "#2e6b46"), "M11x11": ("狭", "#2e6b46"),
    "CameraReset": ("北", "#2e6b46"), "CameraFix": ("固", "#2e6b46"),
    "Roof": ("屋", "#6b4a2e"), "Shadow": ("影", "#555555"),
    "Fast": ("速", "#6b5a1e"), "Tod": ("時", "#6b5a1e"),
    "HD2D": ("景", "#2e6b46"), "Quality": ("質", "#6b5a1e"),
    "SSMap": ("撮", "#3a4a6b"), "LogScrollStop": ("止", "#3a4a6b"),
    "AutoMap": ("図", "#2e6b46"), "AutoMapSize": ("拡", "#2e6b46"),
    "AutoMapList": ("地", "#2e6b46"), "DispMagic": ("軌", "#4a2e6b"),
    "LayoutToAllTabs": ("配", "#3a4a6b"), "LogImage": ("像", "#3a4a6b"),
    "PlayBGM": ("音", "#6b5a1e"), "PlaySE": ("響", "#6b5a1e"),
    "MasterMagic": ("超", "#7a3030"), "MasterMagicAlways": ("常", "#7a3030"),
    "LogAutoSave": ("録", "#3a4a6b"), "LogSave": ("存", "#3a4a6b"),
    "LogSaveDir": ("場", "#3a4a6b"), "LogSaveHtml": ("頁", "#3a4a6b"),
    "LogDeleteFilter": ("除", "#3a4a6b"), "ImageWindow": ("絵", "#3a4a6b"),
    "UnewPanel": ("新", "#2e6b46"), "SoundTest": ("試", "#6b5a1e"),
    "CharaViewer": ("顔", "#2e5a6b"), "DetectList": ("物", "#4a2e6b"),
    "AnalyzeList": ("術", "#4a2e6b"), "ShortcutConfig": ("鍵", "#3a4a6b"),
    "Paths": ("路", "#3a4a6b"), "OpenConfigFolder": ("庫", "#3a4a6b"),
    "PaletteSearch": ("索", "#3a4a6b"), "CheckUpdate": ("更", "#2e6b46"),
    "VersionInfo": ("情", "#3a4a6b"),
    "MapSizeSetting": ("寸", "#2e6b46"), "DisplaySizeSetting": ("字", "#3a4a6b"),
    "ChipViewer": ("片", "#2e5a6b"), "M7x7": ("小", "#2e6b46"),
    "MTurn": ("回", "#2e6b46"), "MSolid": ("固", "#2e6b46"),
    "SmoothScroll": ("滑", "#2e6b46"), "UiStyleFloat": ("浮", "#3a4a6b"),
    "MapAlignCenter": ("中", "#2e6b46"), "MapAlignLeft": ("左", "#2e6b46"),
    "MapAlignRight": ("右", "#2e6b46"),
    "CreateCharacter": ("新", "#2e6b46"), "ImportCharacter": ("入", "#3a4a6b"),
    "CharaEntry": ("人", "#2e5a6b"), "NextTab": ("次", "#3a4a6b"),
    "PrevTab": ("前", "#3a4a6b"),
    "MMMove": ("移", "#7a3030"), "MMWorldStop": ("停", "#7a3030"),
    "MMCreate": ("創", "#7a3030"), "MMOperate": ("操", "#7a3030"),
    "MMNormal": ("普", "#7a3030"),
    "LogCopy": ("写", "#3a4a6b"), "TagInsert": ("札", "#3a4a6b"),
    "EditCut": ("切", "#555555"), "EditCopy": ("写", "#555555"),
    "EditPaste": ("貼", "#555555"), "EditSelectAll": ("選", "#555555"),
    "EditClearHistory": ("掃", "#555555"),
}
for i in range(1, 8):
    ICONS["Cast%d" % i] = (str(i), "#4a2e6b")


def main():
    os.makedirs(OUT, exist_ok=True)
    font = ImageFont.truetype(FONT, 34)
    # Hand-drawn icons: the generator must not overwrite them
    # (2026-12-27: regeneration clobbered these five).
    hand_drawn = {"CameraFix", "CameraReset", "Fast", "Roof", "Shadow"}
    for action, (glyph, colour) in sorted(ICONS.items()):
        if action in hand_drawn:
            continue
        img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rounded_rectangle([2, 2, 61, 61], radius=10, fill=colour,
                            outline="#d4af37", width=3)
        box = d.textbbox((0, 0), glyph, font=font)
        d.text(((64 - (box[2] - box[0])) / 2 - box[0],
                (64 - (box[3] - box[1])) / 2 - box[1]),
               glyph, font=font, fill="#ffffff",
               stroke_width=2, stroke_fill="#1a1a2e")
        img.save(os.path.join(OUT, action + ".png"))
    print("icons:", len(ICONS), "->", OUT)


if __name__ == "__main__":
    main()
