# 汜水关简单可玩原型素材

2026-11-29。以下六张PNG均从仓库现有素材原样复制，未生成新图、修改像素、覆盖或删除源文件；沿用课程项目素材的使用范围，不声称为历史复原。原始素材索引与来源见[素材库说明](../../../assets/art/README.md)和[索引](../../../assets/art/catalog.json)。

| 运行副本 | 素材库来源（相对仓库根目录） |
|---|---|
| hall.png | assets/art/chapters/03-sishui-pass/backgrounds/confrontation.png |
| table.png | assets/art/chapters/03-sishui-pass/props/banquet-table.png |
| guan-yu.png | assets/art/shared/characters/guan-yu-left-arm-wounded.png |
| bian-xi.png | assets/art/chapters/03-sishui-pass/characters/bian-xi.png |
| pu-jing.png | assets/art/chapters/03-sishui-pass/characters/pu-jing.png |
| guard.png | assets/art/chapters/03-sishui-pass/characters/ambush-axe-guard.png |

场景中的AtlasTexture只改变取景与显示区域，不改PNG：背景裁取室内区域；卞喜裁去左侧显眼锤头；关羽制杯后切换为不含原长刀的身体区域，配独立刀节点避免重复武器。角色仍为单张静态立绘，移动、举杯、压腕、揭幕、飞锤与退场由真实节点的位移／缩放／可见性编排；没有新增坐姿、走路、手腕接触、眼神或完整攻击／倒地图集，不把这些占位表现称为精细动画。

端茶人、杯盏、帘幕、戒刀／斧柄提示、飞锤和亮锋以本项目编写的Polygon2D／Line2D等真实节点构成；端茶人尤其为粗略布衣占位造型。概念图未用作一张烘焙全场人物的运行背景。最近邻及原透明边缘材质沿用前两关。

共用Header、头像、墨雾与按钮沿用现有资源。原型新增中文Label明确使用现有`wuxia-display-font.tres`及完整FandolKai字库，新增运行汉字已检查无缺字；没有更改默认Noto子集或前两关字体。字体原件与GPL字体嵌入例外、OFL许可保持，独立包包含`FONT-LICENSE-KAI.txt`、`FANDOL-README.txt`及`FONT-LICENSE-READING.txt`，见[UI素材说明](../ui/SOURCES.md)。

确认声复用项目原创`assets/main-menu/confirm.wav`；飞锤破风暂用既有`assets/luoyang-audio/qubodup-whoosh.wav`（Whoosh，qubodup／Iwan Gabovitch，CC0），完整来源与原件／WAV转换记录见[洛阳录音说明](../luoyang-audio/SOURCES.md#挥剑录音2026-11-28)。两轨明确Stream播放，暂停／静音同步；未新增配音、外部下载或专用链条／金属撞击录音。
