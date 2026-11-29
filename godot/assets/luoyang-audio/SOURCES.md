# 洛阳录音来源

## 马蹄循环

- 文件：`harse-gallop-loop2.mp3`，由用户提供的 `freesound_community-harse-gallop-loop2-103633.mp3` 原样复制；97,802字节，MP3、44.1kHz、单声道、约3.056秒。Downloads原件保留，无转码、裁切、降噪或重采样。
- 作品：[Harse Gallop Loop2](https://pixabay.com/sound-effects/film-special-effects-harse-gallop-loop2-103633/)，页面署名DeadxCreed (Freesound)，Pixabay账户freesound_community；用户指定该作品。许可依据：[Pixabay Content License](https://pixabay.com/service/license-summary/)及其链接的完整条款，2026-11-27查阅；本项目作为游戏音效整合，不作为独立音效产品出售。
- 原件SHA256：`619bcb197f0f6c5f51d5023a4b23b16042c0ba90dd478103c71fd74b78683920`，项目副本逐字节一致。此前工具下载未成功，工程内没有另一个下载版可删除，未删除用户文件或其他素材。
- Godot MP3导入`loop=true`、`loop_offset=0`，Hooves真实AudioStreamPlayer引用此资源；正常奔跑原速、−12dB，受击恢复0.8倍速／−15dB，收尾缓行0.65倍速／−16dB。每段移动只启动一次，停车／失败／静音／切段停止，暂停后继续同一播放实例。保留风、弦箭、受击等程序音效；挥刀按下节使用用户录音，旧几何练习不接入此录音。
- 解码幅度检查：原音峰值约−0.4dBFS、均方音量约−21.8dB；首末样本幅度差约1.58e−8，边缘安静。此检查不等于人工混音听感审定。

2026-11-28网页兼容修正：Hooves明确使用`playback_type=1`（Stream），避免Web默认采样路径出现逻辑播放但无马蹄输出；源MP3、循环、原速及音量保持。实际网页输出与暂停／静音恢复验证见美术QA。

## 挥剑录音（2026-11-28）

- 用户提供`60013__qubodup__whoosh.flac`；项目原件保存在`assets/audio/luoyang/60013__qubodup__whoosh.flac`，72,542字节、44.1kHz、24位立体声、18,794帧（0.426168秒）。与Downloads原件逐字节相同，SHA256：`7159ba26b74840da53965989c1472807891298528f94d720119777c251b3109e`。用户原件保留，未重新下载。
- 来源：[Whoosh by qubodup / Freesound #60013](https://freesound.org/people/qubodup/sounds/60013/)。作者qubodup（Iwan Gabovitch），页面说明以竹棍录制、发布至公有领域，当前许可标记[CC0](https://creativecommons.org/publicdomain/zero/1.0/)；2026-11-28核对。保留作品名与作者供来源追溯。
- 运行文件`qubodup-whoosh.wav`：ffmpeg完整解码为44.1kHz、16位立体声PCM；无剪辑、变速、重采样、归一化或叠加音。转换后与原FLAC的完整16位PCM解码逐字节一致，SHA256：`ef2c7f89885d7b67697e7e316b42f3fb2c94d91ef64c3f60a9a00647fde93602`。Godot禁用压缩、裁边、归一化和循环，保留完整长度。
- 真实Effects节点绑定此WAV，保持−7dB、原速。开场交锋1.5秒、斩孟坦／韩福0.86秒各触发一次；移除这三处接触时叠加的合成impact，只留挥剑录音，拒马／中箭受击、弦箭及马蹄音不改。沿用音频暂停、静音、切段与退出释放；录音峰值约−3.4dBFS，节点增益后约−10.4dBFS。

2026-11-28网页兼容修正：Effects同步明确使用Stream播放，与开篇录音播放方式一致；录音内容、音量、三处触发时点及无循环设置保持。
