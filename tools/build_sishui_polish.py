#!/usr/bin/env python3
"""Author the refined tea scene from unchanged generated PNGs and real nodes.

Pillow reads alpha bounds only. AtlasTexture resources perform all slicing;
this tool never modifies any image pixels or deletes any source files.
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "godot/scenes/prototypes/sishui_prototype.tscn"
ART = ROOT / "godot/assets/sishui-polish"
parts = ['[gd_scene format=3]\n']
FRAME_META = {}


def ext(kind, path, name):
    parts.append(f'[ext_resource type="{kind}" path="res://{path}" id="{name}"]\n')


def sub(kind, name, body):
    parts.append(f'[sub_resource type="{kind}" id="{name}"]\n{body}\n')


def node(name, kind, parent=None, body="", instance=None):
    head = f'[node name="{name}"'
    if kind: head += f' type="{kind}"'
    if parent is not None: head += f' parent="{parent}"'
    if instance: head += f' instance=ExtResource("{instance}")'
    parts.append(head + ']\n' + body + '\n')


def control(name, kind, parent, box, body=""):
    x,y,w,h = box
    node(name,kind,parent,f'layout_mode = 0\noffset_left = {x}.0\noffset_top = {y}.0\noffset_right = {x+w}.0\noffset_bottom = {y+h}.0\n'+body)


def label(name,parent,box,text,size=19,body=""):
    control(name,"Label",parent,box,f'mouse_filter = 2\ntext = "{text}"\ntheme_override_fonts/font = ExtResource("font")\ntheme_override_font_sizes/font_size = {size}\n'+body)


def atlas(name, sheet, region, metadata=""):
    x,y,w,h = region
    sub("AtlasTexture",name,f'atlas = ExtResource("{sheet}")\nregion = Rect2({x}, {y}, {w}, {h})\nfilter_clip = true\n'+metadata)


def actor_frames(name, filename, feet, hands, tips=None):
    im=Image.open(ART/filename)
    w,h=im.size
    cw,ch=w/4,h/2
    for i in range(8):
        hand=hands[i]
        tip=tips[i] if tips else hand
        FRAME_META[(name,i)] = {"Hand":hand,"OffHand":(171,283),"Eye":(255,142),"BladeTip":tip}
        atlas(f'{name}{i}',name,((i%4)*cw,(i//4)*ch,cw,ch),f'metadata/pivot = Vector2({cw/2}, {feet[i]})\nmetadata/hand = Vector2({hand[0]}, {hand[1]})\nmetadata/off_hand = Vector2(171, 283)\nmetadata/eye = Vector2(255, 142)\nmetadata/blade_tip = Vector2({tip[0]}, {tip[1]})')


def actor(name, resource, home, scale, default, z, parent="World", initial_story=-1):
    refs=', '.join(f'SubResource("{resource}{i}")' for i in range(8))
    walk_resource = {"Hero":"hero_walk","BianXi":"bian_walk","Monk":"monk_walk","Server":"server_walk"}[name]
    walking = ", ".join(f'SubResource("{walk_resource}{i}")' for i in range(8))
    story_resource = "hero_story" if name == "Hero" else "hosts_story"
    story_refs = ', '.join(f'SubResource("{story_resource}{i}")' for i in range(8)) if name != "Server" else ""
    node(name,"Node2D",parent,f'position = Vector2({home[0]}, {home[1]})\nz_index = {z}\nscript = ExtResource("actor")\ninitial_pose = {default}\ninitial_story_pose = {initial_story}\nframes = Array[AtlasTexture]([{refs}])\nwalk_frames = Array[AtlasTexture]([{walking}])\nstory_frames = Array[AtlasTexture]([{story_refs}])')
    if name in ["Hero", "Monk"]:
        parts[-1] += 'walk_sequence = Array[int]([0, 1, 2, 4, 5, 6])\ntransition_seconds = 0.06\nplanted_stops = true\n'
    node("Previous","Sprite2D",f"{parent}/{name}",'visible = false\ncentered = false\nmaterial = SubResource("solid")')
    selected = f'{story_resource}{initial_story}' if initial_story >= 0 else f'{resource}{default}'
    feet = STORY_FEET[story_resource][initial_story] if initial_story >= 0 else FEET[resource][default]
    node("Sprite","Sprite2D",f"{parent}/{name}",f'material = SubResource("solid")\ntexture = SubResource("{selected}")\ncentered = false\noffset = Vector2(-221.75, -{feet})\nscale = Vector2({scale}, {scale})')
    for marker in ["Hand","OffHand","BladeTip","Eye"]:
        x,y=FRAME_META[(resource,default)][marker]
        node(marker,"Marker2D",f"{parent}/{name}",f'position = Vector2({(x-221.75)*scale}, {(y-FEET[resource][default])*scale})')


def sprite(name,parent,texture,position,scale,z=0,extra=""):
    sx,sy=scale if isinstance(scale,tuple) else (scale,scale)
    node(name,"Sprite2D",parent,f'material = SubResource("solid")\ntexture = SubResource("{texture}")\nposition = Vector2({position[0]}, {position[1]})\nscale = Vector2({sx}, {sy})\nz_index = {z}\n'+extra)


ext("Script","scripts/sishui_prototype.gd","controller")
ext("Script","scripts/sishui_stage.gd","stage")
ext("Script","scripts/sishui_actor.gd","actor")
ext("Script","scripts/sishui_heartbeat.gd","heartbeat")
ext("Script","scripts/sishui_story.gd","story")
ext("PackedScene","scenes/luoyang/carriage_walk.tscn","carriage")
ext("PackedScene","scenes/ui/chapter_header.tscn","header")
ext("Theme","themes/wuxia-game.tres","theme")
ext("FontVariation","themes/wuxia-display-font.tres","font")
ext("Shader","scripts/sprite_cutout.gdshader","cutout")
ext("Texture2D","assets/ui/combat-ink-wash.png","ink")
for key,filename in {"hero":"hero-actions-v2.png","bian":"bian-actions-v1.png","support":"support-actions-v1.png","props":"banquet-props-v1.png","room":"room-interior-v1.png"}.items():
    ext("Texture2D",f"assets/sishui-polish/{filename}",key)
for key,filename in {"hero_walk":"hero-walk-v1.png","monk_walk":"monk-walk-v1.png","server_walk":"server-walk-v2.png","bian_walk":"bian-backstep-v1.png"}.items():
    ext("Texture2D",f"assets/sishui-polish/{filename}",key)
for key,filename in {"courtyard":"courtyard-story-v1.png","hero_story":"hero-story-v2.png","hosts_story":"hosts-story-v1.png"}.items():
    ext("Texture2D",f"assets/sishui-polish/{filename}",key)
ext("Texture2D","assets/sishui-prototype/guard.png","guard")
ext("AudioStream","assets/sishui-audio/iron-chain.wav","chain_sound")
ext("AudioStream","assets/sishui-audio/blade-hammer-clang.wav","clang_sound")
ext("AudioStream","assets/sishui-audio/heartbeat.wav","heartbeat_sound")
ext("AudioStream","assets/main-menu/confirm.wav","confirm")
ext("AudioStream","assets/luoyang-audio/qubodup-whoosh.wav","whoosh")
ext("AudioStream","assets/luoyang-audio/harse-gallop-loop2.mp3","hooves")
ext("AudioStream","assets/sishui-audio/freesound_community-pasos-steps-40285.mp3","footsteps")
sub("ShaderMaterial","solid",'shader = ExtResource("cutout")')
sub("StyleBoxEmpty","clear","")
sub("StyleBoxFlat","clue_empty",'bg_color = Color(0.035, 0.08, 0.067, 0.94)\nborder_width_left = 1\nborder_width_top = 1\nborder_width_right = 1\nborder_width_bottom = 1\nborder_color = Color(0.68, 0.60, 0.40, 0.72)\ncorner_radius_top_left = 3\ncorner_radius_top_right = 3\ncorner_radius_bottom_left = 3\ncorner_radius_bottom_right = 3')
sub("StyleBoxFlat","clue_found",'bg_color = Color(0.045, 0.10, 0.078, 0.97)\nborder_width_left = 1\nborder_width_top = 1\nborder_width_right = 1\nborder_width_bottom = 1\nborder_color = Color(0.94, 0.78, 0.43, 1)\ncorner_radius_top_left = 3\ncorner_radius_top_right = 3\ncorner_radius_bottom_left = 3\ncorner_radius_bottom_right = 3')
sub("StyleBoxFlat","hot",'bg_color = Color(0.85, 0.7, 0.4, 0.035)\nborder_width_bottom = 1\nborder_color = Color(0.88, 0.73, 0.4, 0.55)')
FEET={"hero":[404,404,404,404,401,401,401,400],"bian":[408]*4+[411]*4,"support":[412]*8}
actor_frames("hero","hero-actions-v2.png",FEET['hero'],[(302,278),(306,278),(306,275),(338,225),(338,229),(276,272),(247,226),(310,265)],[(302,278)]*5+[(392,104),(365,116),(404,232)])
actor_frames("bian","bian-actions-v1.png",FEET['bian'],[(119,226),(108,265),(155,220),(101,254),(153,312),(70,185),(134,189),(113,389)])
actor_frames("support","support-actions-v1.png",FEET['support'],[(232,277)]*8)
STORY_FEET = {}
for key,filename in [("hero_story","hero-story-v2.png"),("hosts_story","hosts-story-v1.png")]:
    im = Image.open(ART/filename)
    cw,ch = im.width/4,im.height/2
    STORY_FEET[key] = []
    for i in range(8):
        box = im.getchannel('A').crop((round(i%4*cw),round(i//4*ch),round((i%4+1)*cw),round((i//4+1)*ch))).point(lambda a:255 if a>=192 else 0).getbbox()
        STORY_FEET[key].append(box[3])
        gain = (0.946 if i not in [1,2] else 1.0) if key == "hero_story" else (0.92 if i < 4 else 1.047)
        atlas(f'{key}{i}',key,((i%4)*cw,(i//4)*ch,cw,ch),f'metadata/pivot = Vector2({cw/2}, {box[3]})\nmetadata/pose_scale = {gain}\nmetadata/hand = Vector2(285, 285)\nmetadata/off_hand = Vector2(185, 285)\nmetadata/eye = Vector2(250, 140)\nmetadata/blade_tip = Vector2(285, 285)')
# Feet are read from alpha for grounding; source raster pixels remain unchanged.
for key,filename,hand,off in [("hero_walk","hero-walk-v1.png",(306,283),(217,290)),("monk_walk","monk-walk-v1.png",(238,244),(224,245)),("server_walk","server-walk-v2.png",(267,228),(246,237)),("bian_walk","bian-backstep-v1.png",(168,233),(266,279))]:
    im=Image.open(ART/filename)
    cw,ch=im.width/4,im.height/2
    for i in range(8):
        box=im.getchannel('A').crop((round(i%4*cw),round(i//4*ch),round((i%4+1)*cw),round((i//4+1)*ch))).point(lambda a:255 if a>=192 else 0).getbbox()
        # Stabilize the crown above the grounded sole, without modifying PNGs.
        gain = (331.0 if key == "hero_walk" else 373.0) / (box[3] - box[1]) if key in ["hero_walk", "monk_walk"] else 1.0
        face_x = {"hero_walk":[237.80,238.40,240.51,241.25,237.73,238.65,240.80,241.45],"monk_walk":[224.73,223.86,224.56,221.95,224.61,223.80,224.55,221.99]}
        drift = face_x[key][i] - face_x[key][0] if key in face_x else 0.0
        atlas(f'{key}{i}',key,((i%4)*cw,(i//4)*ch,cw,ch),f'metadata/pivot = Vector2({cw/2+drift}, {box[3]})\nmetadata/body_scale = Vector2(1, {gain})\nmetadata/crown = Vector2({cw/2+drift}, {box[1]})\nmetadata/hand = Vector2({hand[0]}, {hand[1]})\nmetadata/off_hand = Vector2({off[0]}, {off[1]})\nmetadata/eye = Vector2(255, 142)\nmetadata/blade_tip = Vector2({hand[0]}, {hand[1]})')
props=Image.open(ART/'banquet-props-v1.png')
cw,ch=props.width/4,props.height/2
prop_boxes=[]
for i in range(8):
    box=props.getchannel('A').crop((round((i%4)*cw),round((i//4)*ch),round((i%4+1)*cw),round((i//4+1)*ch))).point(lambda a:255 if a>=192 else 0).getbbox()
    x0,y0,x1,y1=box
    prop_boxes.append(box)
    atlas(f'prop{i}','props',((i%4)*cw+x0,(i//4)*ch+y0,x1-x0,y1-y0))
# Cup and coaster remain independent, including when the cup is raised.
atlas('cup','props',(127,ch+154,192,128))
atlas('coaster','props',(127,ch+282,192,42))
x0,y0,x1,y1=prop_boxes[3]
seam=cw/2
atlas('curtain_left','props',(3*cw+x0,y0,seam-x0,y1-y0))
atlas('curtain_right','props',(3*cw+seam,y0,x1-seam,y1-y0))
atlas('ambush','guard',(313,274,594,839))

node("SishuiPrototype","Node2D",body='texture_filter = 1\nscript = ExtResource("controller")')
node("Camera","Camera2D",".",'position = Vector2(480, 270)\nlimit_left = 0\nlimit_top = 0\nlimit_right = 960\nlimit_bottom = 540')
node("Courtyard","Node2D",".",'script = ExtResource("story")')
node("Backdrop","Sprite2D","Courtyard",'texture = ExtResource("courtyard")\nposition = Vector2(480, 270)\nscale = Vector2(0.57416, 0.57386)')
for name,pos in [("HeroStart",(-50,490)),("DoorApproach",(710,390)),("Door",(680,325)),("HostPlace",(770,338)),("MonkPlace",(845,346)),("CartStart",(-370,510)),("CartPark",(390,510)),("CartExit",(1390,510)),("EscortStart",(710,490)),("EscortExit",(1710,490))]:
    node(name,"Marker2D","Courtyard",f'position = Vector2({pos[0]}, {pos[1]})')
node("Carriage",None,"Courtyard",'position = Vector2(-370, 510)\nscale = Vector2(1.65, 1.65)\nz_index = 6',instance="carriage")
actor("Hero","hero",(-50,490),0.52,2,5,"Courtyard",0)
actor("BianXi","bian",(770,338),0.48,4,4,"Courtyard",0)
actor("Monk","support",(845,346),0.44,0,4,"Courtyard",4)
sprite("Blade","Courtyard","prop7",(-80,395),0.40,7,'centered = false\noffset = Vector2(-44, -290)')
node("Room","Sprite2D",".",'visible = false\ntexture = ExtResource("room")\nposition = Vector2(480, 270)\nscale = Vector2(0.57416, 0.57386)')
node("World","Node2D",".",'visible = false\nscript = ExtResource("stage")')
node("Curtain","Node2D","World",'position = Vector2(810, 154)')
# Dark back room is hidden behind real fabric until it opens.
node("DarkRoom","Polygon2D","World/Curtain",'polygon = PackedVector2Array(-132, 0, 132, 0, 132, 205, -132, 205)\ncolor = Color(0.045, 0.052, 0.042, 1)')
for i,x in enumerate([-49,48]):
    sprite(f'Guard{i+1}',"World/Curtain","ambush",(x,202),0.17,0,'visible = false\noffset = Vector2(0, -419.5)\nmodulate = Color(0.65, 0.61, 0.54, 1)')
left_width=(seam-x0)*0.65
right_width=(x1-seam)*0.65
node("Left","Node2D","World/Curtain",f'position = Vector2({-left_width}, 0)')
sprite("Cloth","World/Curtain/Left","curtain_left",(0,0),(0.65,0.65),0,'centered = false')
node("Right","Node2D","World/Curtain",f'position = Vector2({right_width}, 0)')
sprite("Cloth","World/Curtain/Right","curtain_right",(0,0),(0.65,0.65),0,f'centered = false\noffset = Vector2({-(x1-seam)}, 0)')
actor("Monk","support",(240,350),0.49,0,2)
actor("Server","support",(480,347),0.49,4,3)
actor("BianXi","bian",(760,375),0.54,0,4)
sprite("FarChair","World","prop2",(774,285),0.55,3)
sprite("Table","World","prop0",(480,409),(1.42,1.05),6)
sprite("NearChair","World","prop1",(192,405),0.60,7)
actor("Hero","hero",(205,500),0.68,0,8)
sprite("LeaningBlade","World","prop7",(124,407),0.52,7,'rotation = -0.12')
sprite("CarriedBlade","World","prop7",(124,407),0.52,7,'visible = false\ncentered = false\noffset = Vector2(-44, -290)')
sprite("Coaster","World","coaster",(698,310),0.15,10)
node("Cup","Node2D","World",'position = Vector2(698, 300)\nz_index = 11')
sprite("Sprite","World/Cup","cup",(0,0),0.15,0)
for name,pos in [("HeroControl",(616,409)),("HeroFight",(570,510)),("HeroPassage",(300,345)),("HeroExit",(800,448)),("BianFight",(850,450)),("MonkReveal",(620,356)),("MonkPassage",(430,329)),("ServerAway",(420,334)),("HammerFrom",(0,0)),("HammerContact",(0,0)),("HammerAway",(930,105)),("CupFocus",(590,310)),("ServerFocus",(475,285)),("MonkFocus",(480,270)),("CounterFocus",(540,300))]:
    node(name,"Marker2D","World",f'position = Vector2({pos[0]}, {pos[1]})')
for name,pos in [("BladeRest",(124,407)),("RoomEntrance",(-75,495)),("RoomExit",(-85,510)),("SeatApproach",(100,500)),("ServerServe",(630,355)),("HeroFarewell",(480,510)),("MonkFarewell",(690,510)),("FarewellBladeRest",(415,417))]:
    node(name,"Marker2D","World",f'position = Vector2({pos[0]}, {pos[1]})')
node("Hammer","Node2D","World",'visible = false\nz_index = 16')
sprite("Sprite","World/Hammer","prop5",(0,0),0.14)
node("Chain","Line2D","World",'visible = false\nz_index = 15\nwidth = 2.5\ndefault_color = Color(0.63, 0.59, 0.46, 1)\npoints = PackedVector2Array(0, 0, 0, 0)')
node("Spark","Node2D","World",'visible = false\nz_index = 18')
node("Flash","Polygon2D","World/Spark",'polygon = PackedVector2Array(0, -18, 3, -4, 18, -8, 7, 2, 14, 13, 2, 7, -2, 18, -5, 6, -17, 9, -7, 0, -14, -12, -3, -6)\ncolor = Color(1, 0.88, 0.55, 1)')
for name,parent,box,tip in [("CupTarget","World/Cup",(-33,-32,66,58),"茶盏"),("ServerTarget","World/Server",(-65,-192,130,196),"端茶人"),("MonkTarget","World/Monk",(-65,-192,130,196),"普净"),("CurtainTarget","World/Curtain",(-133,0,266,207),"帘幕")]:
    control(name,"Button",parent,box,f'z_index = 40\nfocus_mode = 2\nmouse_default_cursor_shape = 2\ntooltip_text = "{tip}"\ntheme_override_styles/normal = SubResource("clear")\ntheme_override_styles/pressed = SubResource("hot")\ntheme_override_styles/hover = SubResource("hot")\ntheme_override_styles/focus = SubResource("hot")')
node("UI","CanvasLayer",".",'layer = 10')
node("Root","Control","UI",'offset_right = 960.0\noffset_bottom = 540.0\nmouse_filter = 2\ntheme = ExtResource("theme")')
node("Header",None,"UI/Root",'chapter_title = "汜水关"\nhealth_capacity = 4\nshow_health_bar = false',instance="header")
control("StateBacking","TextureRect","UI/Root",(300,74,360,49),'texture = ExtResource("ink")\nexpand_mode = 1\nmouse_filter = 2')
label("State","UI/Root",(300,82,360,32),"赴宴",20,'horizontal_alignment = 1\nvertical_alignment = 1')
for i in range(3):
    control(f'Clue{i+1}',"Button","UI/Root",(345+i*92,116,86,30),'text = "？"\nfocus_mode = 0\ntheme_override_font_sizes/font_size = 18\ntheme_override_colors/font_color = Color(0.78, 0.73, 0.59, 1)\ntheme_override_colors/font_disabled_color = Color(0.78, 0.73, 0.59, 1)\ntheme_override_colors/font_shadow_color = Color(0.01, 0.025, 0.02, 1)\ntheme_override_constants/shadow_offset_y = 1\ntheme_override_styles/normal = SubResource("clue_empty")\ntheme_override_styles/disabled = SubResource("clue_empty")\nmetadata/empty_style = SubResource("clue_empty")\nmetadata/found_style = SubResource("clue_found")\nmetadata/empty_color = Color(0.78, 0.73, 0.59, 1)\nmetadata/found_color = Color(1, 0.86, 0.53, 1)')
label("Notice","UI/Root",(190,414,580,32),"",18,'horizontal_alignment = 1\ntheme_override_colors/font_shadow_color = Color(0, 0, 0, 1)\ntheme_override_constants/shadow_offset_y = 2')
control("Block","Button","UI/Root",(383,476,194,41),'visible = false\ntext = "格挡  Space / K"\nfocus_mode = 0\ntheme_type_variation = &"WuxiaPrimary"\ntheme_override_font_sizes/font_size = 20')
control("Transition","ColorRect","UI/Root",(0,0,960,540),'mouse_filter = 2\ncolor = Color(0.025, 0.035, 0.025, 0)')
control("Skip","Button","UI/Root",(800,485,130,34),'visible = false\nz_index = 100\ntext = "跳过  Enter"\nfocus_mode = 0\ntheme_type_variation = &"WuxiaHUDAction"\ntheme_override_font_sizes/font_size = 18')
control("Observation","Control","UI/Root",(65,438,830,83),'visible = false\nmouse_filter = 0')
control("Ink","TextureRect","UI/Root/Observation",(-24,-17,878,116),'texture = ExtResource("ink")\nexpand_mode = 1\nmouse_filter = 2')
label("Text","UI/Root/Observation",(64,10,570,60),"",22,'autowrap_mode = 2\nhorizontal_alignment = 1\nvertical_alignment = 1')
control("Close","Button","UI/Root/Observation",(670,20,130,42),'text = "收下线索"\nfocus_mode = 0\ntheme_type_variation = &"WuxiaPrimary"\ntheme_override_font_sizes/font_size = 19')
control("Shade","ColorRect","UI/Root",(0,0,960,540),'visible = false\ncolor = Color(0.02, 0.035, 0.03, 0.55)')
control("Card","Panel","UI/Root",(190,330,580,183),'visible = false\ntheme_type_variation = &"WuxiaHUD"')
label("Title","UI/Root/Card",(24,10,532,40),"卞喜的茶宴",28,'horizontal_alignment = 1\nvertical_alignment = 1')
label("Body","UI/Root/Card",(26,52,528,66),"",20,'autowrap_mode = 2\nhorizontal_alignment = 1\nvertical_alignment = 1')
control("Primary","Button","UI/Root/Card",(211,129,158,39),'text = "入席"\nfocus_mode = 0\ntheme_type_variation = &"WuxiaPrimary"\ntheme_override_font_sizes/font_size = 21')
control("Secondary","Button","UI/Root/Card",(390,132,160,33),'visible = false\ntext = "重新开始"\nfocus_mode = 0\ntheme_override_font_sizes/font_size = 18')
node("Confirm","AudioStreamPlayer",".",'stream = ExtResource("confirm")\nvolume_db = -18.0\nplayback_type = 1')
node("Whoosh","AudioStreamPlayer",".",'stream = ExtResource("whoosh")\nvolume_db = -12.0\nplayback_type = 1')
node("ChainSound","AudioStreamPlayer",".",'stream = ExtResource("chain_sound")\nvolume_db = -13.0\nplayback_type = 1')
node("ClangSound","AudioStreamPlayer",".",'stream = ExtResource("clang_sound")\nvolume_db = -10.0\nplayback_type = 1')
node("Heartbeat","AudioStreamPlayer",".",'script = ExtResource("heartbeat")\nstream = ExtResource("heartbeat_sound")\nvolume_db = -14.0\nplayback_type = 1')
node("Hooves","AudioStreamPlayer",".",'stream = ExtResource("hooves")\nvolume_db = -19.0\nplayback_type = 1')
node("Footsteps","AudioStreamPlayer",".",'stream = ExtResource("footsteps")\nvolume_db = -6.0\nplayback_type = 1')
DEST.write_text('\n'.join(parts))
print(f'Authored {DEST.relative_to(ROOT)} using twelve selected generated images, story actors, travel carriage and audio, unchanged PNG pixels.')
