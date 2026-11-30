#!/usr/bin/env python3
"""Author the save-free tea-banquet prototype's editable Godot scene.

Copies selected existing PNGs unchanged. All atlas windows, primitive props and
interaction areas are saved as real scene nodes; no raster editing or cleanup.
"""
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "godot/assets/sishui-prototype"
ART.mkdir(parents=True, exist_ok=True)
SOURCES = {
    "hall.png": "chapters/03-sishui-pass/backgrounds/confrontation.png",
    "table.png": "chapters/03-sishui-pass/props/banquet-table.png",
    "bian-xi.png": "chapters/03-sishui-pass/characters/bian-xi.png",
    "pu-jing.png": "chapters/03-sishui-pass/characters/pu-jing.png",
    "guard.png": "chapters/03-sishui-pass/characters/ambush-axe-guard.png",
    "guan-yu.png": "shared/characters/guan-yu-left-arm-wounded.png",
}
for name, source in SOURCES.items():
    shutil.copyfile(ROOT / "assets/art" / source, ART / name)

parts = ['[gd_scene format=3]\n']


def external(kind, path, name):
    parts.append(f'[ext_resource type="{kind}" path="res://{path}" id="{name}"]\n')


def resource(kind, name, properties):
    parts.append(f'[sub_resource type="{kind}" id="{name}"]\n{properties}\n')


def node(name, kind, parent=None, properties="", instance=None):
    header = f'[node name="{name}"'
    if kind:
        header += f' type="{kind}"'
    if parent is not None:
        header += f' parent="{parent}"'
    if instance:
        header += f' instance=ExtResource("{instance}")'
    parts.append(header + f']\n{properties}\n')


def polygon(name, parent, coordinates, color, extra=""):
    node(name, "Polygon2D", parent, f'polygon = PackedVector2Array({coordinates})\ncolor = Color({color})\n{extra}')


def control(name, kind, parent, rect, extra=""):
    x, y, w, h = rect
    node(name, kind, parent, f'layout_mode = 0\noffset_left = {x}.0\noffset_top = {y}.0\noffset_right = {x+w}.0\noffset_bottom = {y+h}.0\n{extra}')


def label(name, parent, rect, text, size=19, extra=""):
    control(name, "Label", parent, rect, f'mouse_filter = 2\ntext = "{text}"\ntheme_override_fonts/font = ExtResource("display_font")\ntheme_override_font_sizes/font_size = {size}\n{extra}')


external("Script", "scripts/sishui_prototype.gd", "controller")
external("PackedScene", "scenes/ui/chapter_header.tscn", "header")
external("Theme", "themes/wuxia-game.tres", "theme")
external("FontVariation", "themes/wuxia-display-font.tres", "display_font")
external("Texture2D", "assets/ui/combat-ink-wash.png", "ink")
external("Shader", "scripts/sprite_cutout.gdshader", "cutout")
for name in SOURCES:
    external("Texture2D", f"assets/sishui-prototype/{name}", name[:-4])
external("AudioStream", "assets/main-menu/confirm.wav", "confirm")
external("AudioStream", "assets/luoyang-audio/qubodup-whoosh.wav", "whoosh")

resource("ShaderMaterial", "solid", 'shader = ExtResource("cutout")')
resource("StyleBoxEmpty", "clear", "")
resource("StyleBoxFlat", "hot", 'bg_color = Color(0.8, 0.65, 0.3, 0.08)\nborder_width_left = 1\nborder_width_top = 1\nborder_width_right = 1\nborder_width_bottom = 1\nborder_color = Color(0.93, 0.8, 0.5, 0.65)\ncorner_radius_top_left = 8\ncorner_radius_top_right = 8\ncorner_radius_bottom_left = 8\ncorner_radius_bottom_right = 8')
for name, source, rect in [
    ("room", "hall", "90, 185, 1500, 530"),
    ("table_clip", "table", "68, 106, 1403, 837"),
    ("hero", "guan-yu", "316, 106, 611, 1043"),
    ("hero_body", "guan-yu", "500, 435, 427, 714"),
    ("villain", "bian-xi", "430, 259, 495, 886"),
    ("monk", "pu-jing", "463, 350, 378, 795"),
    ("ambush", "guard", "313, 274, 594, 839"),
]:
    resource("AtlasTexture", name, f'atlas = ExtResource("{source}")\nregion = Rect2({rect})\nfilter_clip = true')

node("SishuiPrototype", "Node2D", properties='texture_filter = 1\nscript = ExtResource("controller")')
node("Camera", "Camera2D", ".", 'position = Vector2(480, 270)')
node("Room", "Sprite2D", ".", 'position = Vector2(480, 270)\nscale = Vector2(0.64, 1.019)\ntexture = SubResource("room")\nmodulate = Color(0.72, 0.69, 0.65, 1)')
node("World", "Node2D", ".")

# Closed wall drapes and the hidden guards are separate editable nodes.
node("Curtain", "Node2D", "World", 'position = Vector2(815, 145)')
polygon("DarkRoom", "World/Curtain", "-115, 0, 115, 0, 115, 205, -115, 205", "0.055, 0.063, 0.053, 1")
for i, (x, scale) in enumerate([(-40, 0.14), (43, 0.13)]):
    node(f"Guard{i+1}", "Sprite2D", "World/Curtain", f'visible = false\nmaterial = SubResource("solid")\nposition = Vector2({x}, 201)\nscale = Vector2({scale}, {scale})\ntexture = SubResource("ambush")\noffset = Vector2(0, -419.5)\nmodulate = Color(0.58, 0.55, 0.49, 1)')
for side, x in [("Left", -115), ("Right", 0)]:
    node(side, "Node2D", "World/Curtain", f'position = Vector2({x}, 0)')
    polygon("Cloth", f"World/Curtain/{side}", "0, 0, 115, 0, 115, 202, 88, 207, 58, 201, 30, 206, 0, 201", "0.37, 0.095, 0.085, 1")
    for fold, fx in enumerate([9, 35, 63, 91]):
        polygon(f"Fold{fold}", f"World/Curtain/{side}", f"{fx}, 0, {fx+8}, 0, {fx+16}, 200, {fx+4}, 202", "0.49, 0.15, 0.12, 1")
    polygon("Hem", f"World/Curtain/{side}", "0, 193, 115, 193, 115, 199, 0, 199", "0.63, 0.43, 0.19, 1")
polygon("Lintel", "World/Curtain", "-125, -9, 125, -9, 125, 3, -125, 3", "0.25, 0.15, 0.08, 1")

node("Monk", "Node2D", "World", 'position = Vector2(244, 347)\nz_index = 2')
node("Sprite", "Sprite2D", "World/Monk", 'material = SubResource("solid")\nscale = Vector2(0.22, 0.22)\ntexture = SubResource("monk")\noffset = Vector2(0, -397.5)')
node("Knife", "Node2D", "World/Monk", 'visible = false\nposition = Vector2(29, -69)\nrotation = -0.25')
polygon("Sheath", "World/Monk/Knife", "-4, 2, 5, 2, 4, 38, -3, 38", "0.19, 0.16, 0.12, 1")
polygon("Hilt", "World/Monk/Knife", "-3, -16, 3, -16, 3, 2, -3, 2", "0.74, 0.55, 0.24, 1")

# Intentionally simple cloth-clad server, not the library's openly armed guard.
node("Server", "Node2D", "World", 'position = Vector2(473, 344)\nz_index = 3')
polygon("BackLeg", "World/Server", "-14, -45, -1, -45, -4, -3, -24, -3, -23, -10", "0.16, 0.15, 0.14, 1")
polygon("FrontLeg", "World/Server", "1, -45, 15, -43, 22, 0, 1, 0", "0.22, 0.19, 0.16, 1")
polygon("Robe", "World/Server", "-22, -120, 15, -120, 25, -52, 4, -40, -26, -48", "0.25, 0.31, 0.35, 1")
polygon("LightFold", "World/Server", "-12, -116, -4, -116, 0, -48, -12, -46", "0.37, 0.42, 0.43, 1")
polygon("Head", "World/Server", "-15, -156, 14, -156, 19, -136, 11, -123, -11, -127", "0.76, 0.54, 0.34, 1")
polygon("Headwrap", "World/Server", "-18, -159, 13, -162, 20, -151, 17, -145, -18, -145", "0.36, 0.40, 0.4, 1")
polygon("Eye", "World/Server", "9, -141, 14, -141, 14, -138, 9, -138", "0.09, 0.08, 0.07, 1")
polygon("Arm", "World/Server", "4, -112, 15, -115, 27, -91, 44, -94, 47, -85, 18, -79", "0.73, 0.53, 0.34, 1")
polygon("Tray", "World/Server", "15, -101, 69, -101, 74, -95, 17, -95", "0.47, 0.28, 0.12, 1")
polygon("Pot", "World/Server", "34, -119, 55, -119, 61, -106, 51, -102, 33, -105", "0.66, 0.49, 0.21, 1")
node("AxeHandle", "Node2D", "World/Server", 'visible = false\nposition = Vector2(-21, -62)\nrotation = -0.55')
polygon("Wood", "World/Server/AxeHandle", "-4, -26, 4, -26, 4, 18, -4, 18", "0.66, 0.4, 0.18, 1")
polygon("Binding", "World/Server/AxeHandle", "-5, -16, 5, -16, 5, -10, -5, -10", "0.22, 0.17, 0.12, 1")

node("BianXi", "Node2D", "World", 'position = Vector2(748, 438)\nz_index = 4')
node("Sprite", "Sprite2D", "World/BianXi", 'material = SubResource("solid")\nscale = Vector2(0.25, 0.25)\ntexture = SubResource("villain")\noffset = Vector2(0, -443)\nflip_h = true')
node("Hero", "Node2D", "World", 'position = Vector2(204, 486)\nz_index = 8')
node("Sprite", "Sprite2D", "World/Hero", 'material = SubResource("solid")\nscale = Vector2(0.25, 0.25)\ntexture = SubResource("hero")\noffset = Vector2(0, -521.5)\nmetadata/action_texture = SubResource("hero_body")\nmetadata/action_offset = Vector2(92, -357)')
node("Table", "Sprite2D", "World", 'material = SubResource("solid")\nposition = Vector2(478, 412)\nscale = Vector2(0.34, 0.26)\ntexture = SubResource("table_clip")\nz_index = 6')
node("Cup", "Node2D", "World", 'position = Vector2(682, 354)\nz_index = 10')
polygon("Coaster", "World/Cup", "-19, 7, -9, 3, 12, 3, 21, 8, 12, 13, -10, 13", "0.49, 0.31, 0.13, 1")
polygon("Body", "World/Cup", "-15, -10, 16, -10, 12, 7, 5, 10, -7, 9, -12, 4", "0.65, 0.73, 0.6, 1")
polygon("Rim", "World/Cup", "-15, -10, -7, -14, 8, -14, 16, -10, 8, -5, -7, -5", "0.89, 0.85, 0.67, 1")
polygon("Tea", "World/Cup", "-10, -10, -5, -12, 6, -12, 11, -10, 5, -7, -5, -7", "0.35, 0.25, 0.09, 1")
node("RestrainingHand", "Node2D", "World", 'visible = false\nposition = Vector2(683, 347)\nz_index = 11')
polygon("Sleeve", "World/RestrainingHand", "-62, 2, -12, -3, -9, 10, -63, 14", "0.17, 0.32, 0.19, 1")
polygon("Hand", "World/RestrainingHand", "-13, -4, 5, -3, 14, 4, 9, 12, -10, 12", "0.73, 0.2, 0.12, 1")

node("HammerFrom", "Marker2D", "World", 'position = Vector2(800, 248)')
node("HammerContact", "Marker2D", "World", 'position = Vector2(574, 288)')
node("HammerAway", "Marker2D", "World", 'position = Vector2(930, 100)')
node("HeroControl", "Marker2D", "World", 'position = Vector2(604, 455)')
node("MonkReveal", "Marker2D", "World", 'position = Vector2(714, 351)')
node("Hammer", "Node2D", "World", 'visible = false\nz_index = 16')
polygon("Head", "World/Hammer", "-15, -7, -8, -16, 8, -16, 16, -7, 16, 8, 8, 15, -8, 15, -15, 7", "0.28, 0.29, 0.28, 1")
polygon("Face", "World/Hammer", "-7, -11, 6, -11, 10, -5, 4, 2, -8, 0", "0.61, 0.61, 0.53, 1")
node("Chain", "Line2D", "World", 'visible = false\nz_index = 15\nwidth = 3.0\ndefault_color = Color(0.66, 0.63, 0.5, 1)\npoints = PackedVector2Array(800, 248, 800, 248)')
node("Blade", "Node2D", "World", 'visible = false\nposition = Vector2(574, 288)\nz_index = 17\nrotation = -0.55')
polygon("Pole", "World/Blade", "-3, -30, 3, -30, 3, 92, -3, 92", "0.24, 0.37, 0.24, 1")
polygon("Edge", "World/Blade", "-3, -32, 3, -67, 19, -89, 18, -57, 7, -29", "0.85, 0.86, 0.7, 1")
node("Spark", "Node2D", "World", 'visible = false\nposition = Vector2(574, 288)\nz_index = 18')
polygon("Flash", "World/Spark", "0, -26, 6, -5, 27, -11, 11, 3, 23, 18, 4, 10, -3, 28, -7, 9, -25, 15, -11, 0, -22, -17, -5, -9", "1, 0.84, 0.4, 1")

# Target controls inherit moving actor transforms; focus/hover never reveals a solution.
for name, parent, rect, tip in [
    ("CupTarget", "World/Cup", (-34, -38, 68, 65), "茶盏"),
    ("ServerTarget", "World/Server", (-35, -169, 108, 177), "端茶人"),
    ("MonkTarget", "World/Monk", (-48, -184, 96, 188), "普净"),
    ("CurtainTarget", "World/Curtain", (-117, 0, 234, 208), "帘幕"),
]:
    control(name, "Button", parent, rect, f'z_index = 40\nmouse_default_cursor_shape = 2\nfocus_mode = 2\ntooltip_text = "{tip}"\ntheme_override_styles/normal = SubResource("clear")\ntheme_override_styles/pressed = SubResource("hot")\ntheme_override_styles/hover = SubResource("hot")\ntheme_override_styles/focus = SubResource("hot")')

node("UI", "CanvasLayer", ".", 'layer = 10')
node("Root", "Control", "UI", 'layout_mode = 0\noffset_right = 960.0\noffset_bottom = 540.0\nmouse_filter = 2\ntheme = ExtResource("theme")')
node("Header", None, "UI/Root", 'chapter_title = "汜水关"\nhealth_capacity = 4', instance="header")
control("StateBacking", "TextureRect", "UI/Root", (300, 74, 360, 49), 'texture = ExtResource("ink")\nexpand_mode = 1\nmouse_filter = 2')
label("State", "UI/Root", (335, 82, 290, 32), "赴宴", 20, 'horizontal_alignment = 1\nvertical_alignment = 1')
for i in range(3):
    control(f"Clue{i+1}", "Button", "UI/Root", (345+i*92, 119, 86, 29), 'text = "·"\ntheme_override_font_sizes/font_size = 17\nfocus_mode = 0')
label("Notice", "UI/Root", (170, 433, 620, 34), "", 19, 'horizontal_alignment = 1\nvertical_alignment = 1\ntheme_override_colors/font_shadow_color = Color(0, 0, 0, 1)\ntheme_override_constants/shadow_offset_x = 1\ntheme_override_constants/shadow_offset_y = 2')
control("Block", "Button", "UI/Root", (365, 479, 230, 43), 'visible = false\ntext = "格挡  Space / K"\ntheme_type_variation = &"WuxiaPrimary"\nfocus_mode = 0')
control("Shade", "ColorRect", "UI/Root", (0, 0, 960, 540), 'visible = false\ncolor = Color(0.02, 0.035, 0.03, 0.65)')
control("Card", "Panel", "UI/Root", (140, 172, 680, 316), 'visible = false\ntheme_type_variation = &"WuxiaHUD"')
label("Title", "UI/Root/Card", (30, 16, 620, 45), "卞喜的茶宴", 30, 'horizontal_alignment = 1\nvertical_alignment = 1')
label("Body", "UI/Root/Card", (40, 86, 600, 124), "", 20, 'autowrap_mode = 2\nhorizontal_alignment = 1\nvertical_alignment = 1')
control("Primary", "Button", "UI/Root/Card", (240, 242, 200, 44), 'text = "入席"\ntheme_type_variation = &"WuxiaPrimary"\nfocus_mode = 0')
control("Secondary", "Button", "UI/Root/Card", (465, 247, 175, 35), 'visible = false\ntext = "重新开始"\ntheme_override_font_sizes/font_size = 18\nfocus_mode = 0')
node("ClueArt", "Node2D", "UI/Root/Card", 'visible = false\nposition = Vector2(105, 150)')
node("Cup", "Node2D", "UI/Root/Card/ClueArt", 'scale = Vector2(2.5, 2.5)')
polygon("Body", "UI/Root/Card/ClueArt/Cup", "-15, -10, 16, -10, 12, 7, 5, 10, -7, 9, -12, 4", "0.65, 0.73, 0.6, 1")
polygon("Rim", "UI/Root/Card/ClueArt/Cup", "-15, -10, -7, -14, 8, -14, 16, -10, 8, -5, -7, -5", "0.9, 0.85, 0.67, 1")
node("Axe", "Node2D", "UI/Root/Card/ClueArt", 'rotation = -0.45\nscale = Vector2(2, 2)')
polygon("Handle", "UI/Root/Card/ClueArt/Axe", "-4, -27, 4, -27, 4, 28, -4, 28", "0.66, 0.4, 0.18, 1")
polygon("Cloth", "UI/Root/Card/ClueArt/Axe", "-25, 0, 18, -2, 25, 33, -28, 33", "0.25, 0.31, 0.35, 1")
node("Knife", "Node2D", "UI/Root/Card/ClueArt", 'rotation = 0.3\nscale = Vector2(2, 2)')
polygon("Hilt", "UI/Root/Card/ClueArt/Knife", "-4, -33, 4, -33, 4, -9, -4, -9", "0.74, 0.55, 0.24, 1")
polygon("Guard", "UI/Root/Card/ClueArt/Knife", "-10, -12, 10, -12, 10, -7, -10, -7", "0.64, 0.61, 0.47, 1")
polygon("Sheath", "UI/Root/Card/ClueArt/Knife", "-5, -7, 5, -7, 4, 33, -4, 36", "0.28, 0.23, 0.18, 1")

node("Confirm", "AudioStreamPlayer", ".", 'stream = ExtResource("confirm")\nvolume_db = -14.0\nplayback_type = 1')
node("Whoosh", "AudioStreamPlayer", ".", 'stream = ExtResource("whoosh")\nvolume_db = -12.0\nplayback_type = 1')

target = ROOT / "godot/scenes/prototypes/sishui_blockout.tscn"
target.write_text("\n".join(parts))
print(f"Authored {target.relative_to(ROOT)}; copied {len(SOURCES)} unchanged PNGs")
