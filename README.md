# Lexisle（clean_dictionary）

有道词典式结构的开源、无广告、离线优先英汉词典。自有名称与素材，
不冒充有道。无广告、无会员弹窗、无需登录，打开即可离线查词。

## 当前版本：0.12.2+21（极简首页，无 AI、无每日一词）

首页极简：问候一句（无边框）、输入框为视觉中心、底部胶囊导航；
快捷入口默认隐藏（外观实验室/布局编辑可调回，最多四个），最近
查询默认折叠一行。查词/翻译左右滑动，两种输入框分开：查词框
放大镜 + 实时候选，翻译框箭头提交后逐词对照。浅色阴影与描边
已清理（软阴影、无满屏边框）。AI 服务与每日一词已下线，无
INTERNET 权限，旧 AI 配置与加密 Key 启动清理。
「+」附件面板为真实相册（MediaStore 最近图片/相册切换/多选预览）、
拍照、本地文件与剪贴板，附件缩略图进输入框可删除。
本地 OCR 尚未实现（离线引擎未随包），不假装识词；文档
（txt/md/csv/json）本地抽取文本并做高频词汇分析。
0.8.0 视觉定稿：首次默认 OLED 纯黑 #000、卡面中性 #111、暖白字、
冰蓝 #B9DFFF 只点亮播放/选中/焦点/玻璃高光（无蓝黑底/蓝滤镜）；
另有纸白浅色＋淡蓝、中性深色、跟随系统，已保存的显式偏好不被
新默认覆盖。真液态玻璃（prism_ui，GPL-3.0）只用在导航与搜索层，
词条正文不透明高对比；普通模糊不称真玻璃，低性能可降级关闭。
数据覆盖分报见 `docs/coverage-0.8.0.md`。

### 功能

- 离线英汉词库 26,654 条（常用词 + 考试词，含 737 条短语条目；界面计数动态显示），
  前缀联想按词频排序，拼写相近建议（编辑距离）
- 汉英查询：CC-CEDICT 完整索引 125,571 条优先（简繁词头+拼音+英文义，同形多义全列），其次 ECDICT 中文释义反查英文词条
- 词形还原查找：`went → go`、`gave → give`、`children → child`
- 短语：有词库条目直达详情（according to / take off / look up 等）；
  无条目明确提示并回退逐词对照，不冒充短语释义
- 详情页：英美音标对照（差异表内词，如 tomato 英 /təˈmɑːtəʊ/
  美 /təˈmeɪtoʊ/；record 名 /ˈrekɔːd/ 动 /rɪˈkɔːd/ 分行）、
  本机 TTS 离线音色发音（英 en-GB / 美 en-US 各自须有离线音色，
  联网音色拒绝，缺失明确标注不冒充，界面标注 TTS）、
  中文释义按词性分组、离线双语例句、考试标签、词形变化、
  英英释义折叠区、复制单词/释义
- 表外词只显示词库单一音标并注明未区分英美；音标缺失明确标注
- 生词本（收藏）+ 查词历史，本地持久化；详情返回恢复搜索词与滚动位置
- 本地时段/周末问候（可关，纯本地生成）；液态玻璃只在工具栏/导航轻用，
  深浅可读，低性能可降级关闭
- 生词本 CSV/TXT 导入导出、JSON 数据备份恢复；附件导入文本。语音识别入口已隐藏（无法确认本机离线识别，不向联网识别服务派发）
- 暂未支持：划词查询、拍照翻译、整句机器翻译（长句只做逐词对照）

## 数据来源与许可证（代码 / 数据 / 例句 / 录音分别记录）

- **代码**：本项目 GPL-3.0（见 `LICENSE`），因 UI 库
  [prism_ui](https://github.com/chen08209/prism_ui) ^0.1.3 为 GPL-3.0。
  公开发布（分发 APK 等）时必须同时提供源代码；自用不发布则无此义务。
- **词库数据**：[ECDICT](https://github.com/skywind3000/ECDICT)
  （skywind3000/ECDICT）仓库 **MIT License**，可分发，须保留版权与
  许可声明。注意 ECDICT 数据为多源汇编，本项目声明如实注明来源与 MIT。
  管线清洗（去冗余标记、义项截断、按词性合并）与筛选（考试标签非空 /
  柯林斯星级 / 词频前 20000），从 770,611 条筛到 26,647 条。
- **汉英数据**：CC-CEDICT 完整索引 125,571 条（简体键 121,795、
  繁体键 122,990，同形多义保留不覆写），`assets/cedict.tsv.gz`，
  生成脚本 `tools/build_cedict.py`（全量条目；释义去量词 CL: 段、
  义项分号合并、gzip TSV 存储）。署名：CC-CEDICT, maintained by the
  CC-CEDICT community, published by MDBG. Referenced work:
  CEDICT © 1997, 1998 Paul Andrew Denisowski.
  出处 https://www.mdbg.net/chinese/dictionary?page=cc-cedict ，
  许可 **CC BY-SA 4.0** https://creativecommons.org/licenses/by-sa/4.0/ 。
  原包 125,571 条（2026-12-11 发布，ZIP SHA-256
  03dd79e29fd119574fceb10896399c6735f7b9cb863332422d41cada0e7508a6）。
  本索引为改编数据，沿用 CC BY-SA 4.0；完整署名见
  `docs/CC-CEDICT-ATTRIBUTION.txt` 与设置「关于」。
  英文词条反查部分来自 ECDICT（MIT，见上）。
- **英英释义修复**：ECDICT 英英释义生成时 110 字截断产生的 2,835 条
  省略号行中，2,693 条已用 **Princeton WordNet 3.0** 完整 gloss 原文
  修复（逐项核对词形、行序、旧行 SHA-256、词性与字面前缀后才应用，
  见 `tools/apply_wn30_gloss.py` 与 `tools/wn30/`；`tools/build_dict.py`
  生成后自动重跑修复，重新生成可复现）。剩余 142 条无精确匹配，保留
  原截断行。WordNet 3.0 Copyright 2006 by Princeton University. All
  rights reserved. 完整许可证见 `docs/LICENSE-WORDNET-3.0.txt`
  （随应用分发时须在设置「关于」保留该声明）。bank 金融首义与 record
  动词义为本项目自编补义，非 WordNet 来源。0.10.0 起高频功能词
  （who/us/it/as/can 等）核心简明义、词形补条与基础短语为本项目
  自编覆盖（`tools/core_overrides.py`，对照表 `docs/core-words-0.10.0.md`），
  常用义优先，大小写缩写 WHO/US/IT 单独成条，非 WordNet 来源。
  0.11.4 起日常/学术直查补齐 28 组（online/offline/internet/email/
  smartphone/laptop/download/upload/app/username/URL/log in/sign in/
  sign up/log out/search engine/text message/email address/social media/
  QR code/Bluetooth/VPN/AI/streaming/factorial/globalization/solute/
  conduction）为本项目自编精校简明义与例句（同一覆盖表），中文义
  精校（laptop=笔记本电脑、sign in 首义登录、sign up 首义注册），
  单一音标未区分英美、无考试标签、无真人录音（退离线 TTS 标类型）；
  AI 只是字典词头，不接入任何模型。别名 e-mail/globalisation/
  qr-code 等落同一条目（`lib/data/dictionary.dart` kAliases）。
- **例句**：当前约 480 个高频词/短语的双语例句为本项目**手写原创**
  （`lib/data/examples.dart`），无第三方许可负担。
  Tatoeba 例句为 **CC BY 2.0 FR**、须署名；本版无法下载其句对文件，
  待后续引入英中句对子集并署名。原在线英文例句（无中文翻译）已下线。
- **音标**：英美 IPA 差异表（`lib/data/pronunciation.dart`，133 词）
  为手工核对，来源为通用音标知识并参照 Wiktionary（**CC BY-SA**）
  词条核对，在此署名。未引入 Kaikki/Wiktionary 全量数据；
  WordNet 词形未引入（词形回查用 ECDICT exchange 字段已满足）。
- **录音/发音**：随包 33 段真人录音（21 拼写、11 词英美双口音，
  美 22 英 11；Wikimedia Commons / Lingua Libre，逐条作者/许可/来源/
  修改说明见 `assets/audio/manifest.json` 与 `NOTICE.txt`，设置「关于」
  可查）。英音新增 10 段为 Association Shtooka / Judith Franck
  （CC BY 3.0 US），美音多为 Dvortygirl（CC BY-SA 3.0）。
  按词形+口音+词性精确匹配，缺音退本机离线 TTS 并标注类型，
  不冒充、不偷换口音；IT 等全大写缩写不读成普通词。
  apple/more 英音源响度偏高，播放器侧温和限响（gain 0.75），源音未改。
  原在线真人音频（dictionaryapi.dev）许可不明确，已下线。

## 架构

- **Flutter + prism_ui**：液态玻璃只用在导航/工具栏等控制层，
  阅读内容区实底保证可读；玻璃接入收拢在 `lib/widgets/glass.dart`，
  设置里可切换关闭/标准/极致，低性能自动降级。
- **状态管理**：Riverpod（flutter_riverpod 3.x），无后端、无网络请求。
- **离线词库**：`assets/dict.json`（约 5.5MB）启动加载，建前缀二分索引、
  词形还原反向索引、首字母分桶（拼写建议）、中文释义反向索引（懒构建）。
- **持久化**：shared_preferences 存 JSON（生词本/历史/设置/外观）。

### SQLite 评估与迁移计划（本版不引入）

评估结论：暂不引入 SQLite。理由：词库为只读打包数据，内存索引
（前缀二分 + 分桶 + 反向索引）已覆盖全部查询路径，26k 词条规模
全量加载内存可控；引入 sqflite 等新依赖会增加本地离线构建风险
（原生插件 + Gradle 依赖），且用户数据（收藏/历史）量级小、
shared_preferences 足够。迁移计划（词库扩到 10 万+ 或需全文检索时）：
1. 数据管线输出预置 SQLite 文件随包分发，表结构 entries(word, phonetic,
   translation, definition, exchange, tag, frq) + lemma(form, word)
   + zh_sense(sense, word)，word/form/sense 建索引；
2. 只读打开 assets 拷贝到应用目录，版本号写入 user_version 做升级判断；
3. 用户数据仍留 shared_preferences，与词库解耦，覆盖升级不丢；
4. 查询层保持 Dictionary 接口不变，内部换 SQL，验收测试复用。

```
lib/
  main.dart            应用外壳
  theme.dart           配色 + 中文 UiLocalizations
  models/              WordEntry
  data/                dictionary（离线搜索）/ pronunciation（IPA+TTS）/
                       examples（双语例句）/ input_router / storage
  providers/           Riverpod providers
  pages/               home（dock 外壳）/ search / detail / translate /
                       word_list / settings / appearance_lab / learn
  widgets/             glass（玻璃封装）/ word_row / components
tools/
  build_dict.py        数据管线：ECDICT CSV -> assets/dict.json
test/
  acceptance_test.dart 基础验收逐项实测（真实词库 + widget）
  dictionary_test.dart 搜索/词形还原/联想
  golden_test.dart     360/393/412dp × 深浅截图自查（产物 screenshots/）
```

## 运行与打包

需要 Flutter ≥ 3.47（prism_ui 要求）、Dart ≥ 3.10。

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release --target-platform android-arm64
```

本地打包用固定签名 `signing/lexisle.jks`（经 `android/key.properties`
引用，密码不入库不回显），产物 `dist/Lexisle.apk`，验签指纹须为
`21b018afdd88354172cfde2047ce9d084ee24cf9ef24aa6c2801f7712b7e8ff3`，
与旧版一致才可覆盖升级保留数据。
本地构建链：`~/workspace/tools/mirror/run-once.sh`（离线 Gradle 缓存 +
本地 Maven 镜像 + 进程内 Kotlin）；本机无 ninja/CMake，
`android/app/src/main/jniLibs/arm64-v8a/libdartjni.so` 为临时复用件，
来源 0.7.0+8 包内同版 jni 插件库（131,792 字节），
SHA-256 `7afd945b4d7e067cdd451a826507398c36c3615da1af4a71bd36d79650c78b41`；
在有 CMake/ninja 的环境构建前应移除，避免与 CMake 产物重复。

## 已知限制

- 汉英为 CC-CEDICT 全量 125,571 条；原库没有的中文词仍查不到。
- 双语例句只覆盖约 488 个高频词，表外词明确标注暂无（Tatoeba 待引入）。
- 英美音标差异表 133 词，表外词单一音标未区分英美。
- 真人录音只覆盖 21 种拼写，其余为本机离线 TTS 合成并标注；
  设备无 en-GB/en-US 离线音色时对应口音标缺失且不发声，
  不以另一口音冒充。
- 中文释义来自 ECDICT，少数义项偏旧或排序不理想，管线只做规则清洗。
- 词库只含常用/考试词，生僻词查不到（会给相近建议）。
- 架构范围：arm64-v8a（完整 Flutter 主库仅 arm64-v8a），
  按 arm64 真机验收；模拟器无 KVM，真机运行待验（壁纸导入、
  拖拽排序、玻璃折射、120Hz 等外观项同此）。
