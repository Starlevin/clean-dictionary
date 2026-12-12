# Lexisle（clean_dictionary）

有道词典的开源、无广告、离线优先替代，融合 ChatGPT/Claude 式
智能输入与 FlClash 真液态玻璃。无广告、无会员弹窗、无需登录，
打开即可离线查词。

## 功能（MVP v1）

- 离线英汉词库 26,647 条（常用词 + 考试词），前缀联想按词频排序
- 词形还原查找：`gave → give`、`children → child`
- 查不到时给拼写相近建议（编辑距离）
- 详情页：音标、发音（在线真人音频优先，系统 TTS 兜底）、中文释义按词性分组、
  考试标签（中考/高考/四级/六级/考研/托福/雅思/GRE）、词形变化、
  英英释义折叠区、在线例句与同义词（拿不到时静默隐藏）
- 生词本（收藏）+ 查词历史，本地持久化
- 设置：英音/美音优先切换
- 每日一词按日期确定性选取；深色模式跟随系统
- 智能输入路由：单词直查 / 短语逐词对照 / 长句翻译解析入口 /
  中文汉英查询（ECDICT 中文释义反向索引）/ 自然语言问题进 AI，
  可手动切换模式；普通查词完全离线
- AI 助手（BYOK）：OpenAI 兼容接口 + Claude/Gemini 原生适配，
  流式输出、停止/重新生成/复制/追问/会话历史；快捷提示词
  （深度查词、长难句解析等 8 类，可自定义/收藏/排序/选默认模型）；
  API Key 存系统安全存储，不进备份与日志；未配置不影响词典功能
- 生词本 CSV/TXT 导入导出、JSON 数据备份恢复（不含 API Key）；
  附件导入文本、系统语音识别输入
- 暂未支持：划词查询、拍照翻译

## 架构

- **Flutter + prism_ui**：FlClash 作者 chen08209 的液态玻璃 UI 库
  （真 Shader 折射、悬浮 NavigationDock），信息架构与排版走
  `lib/design_tokens.dart` 统一设计系统，克制蓝色强调。
  玻璃只用在导航/控制层（Dock、搜索容器、圆形控件），
  阅读内容区保持实底保证可读性；玻璃接入收拢在
  `lib/widgets/glass.dart`，设置里可切换关闭/标准/极致三档。
- **状态管理**：Riverpod（flutter_riverpod 3.x），无 go_router、无后端。
- **离线优先**：词库打包在 `assets/dict.json`（约 5.5MB），
  启动时加载建前缀索引与词形还原反向索引。
- **在线补充**：dictionaryapi.dev（发音音频/例句/同义词，dio 请求），
  失败或离线时静默隐藏，不弹窗。
- **持久化**：shared_preferences 存 JSON（生词本/历史/设置）。

```
lib/
  main.dart            PrismApp 外壳
  theme.dart           配色 + 中文 UiLocalizations
  models/              WordEntry / OnlineEntry
  data/                dictionary（离线搜索）/ online_api / storage / quotes
  providers/           Riverpod providers
  pages/               home（dock 外壳）/ search / detail / word_list / settings
  widgets/             glass（玻璃封装）/ word_row
tools/
  build_dict.py        数据管线：ECDICT CSV -> assets/dict.json
test/
  dictionary_test.dart 搜索/词形还原/联想/每日一词单元测试
```

## 数据来源与许可证

- **词库**：[ECDICT](https://github.com/skywind3000/ecdict)（MIT License）。
  管线做了清洗（去冗余标记、义项截断、按词性合并）与筛选
  （考试标签非空 / 柯林斯星级 / 词频前 20000），从 770,611 条筛到 26,647 条。
- **UI 库**：[prism_ui](https://github.com/chen08209/prism_ui) ^0.1.3，
  **GPL-3.0**。因此本项目整体采用 GPL-3.0（见 `LICENSE`）：
  公开发布（分发 APK 等）时必须同时提供源代码。
  自用不发布则无此义务。
- **在线数据**：dictionaryapi.dev，释义源自 Wiktionary（CC BY-SA 3.0）。

## 运行

需要 Flutter ≥ 3.47（prism_ui 要求）、Dart ≥ 3.10。

```bash
flutter pub get
flutter run            # 连上手机或模拟器
flutter analyze
flutter test
```

打 APK：`flutter build apk --release --target-platform android-arm64`（需 Android SDK；
当前 release 用 debug 签名，自用安装没问题，上架应用商店需换正式签名）。

也可以走 GitHub Actions 云打包：`.github/workflows/build-apk.yml` 在 push 到
main 或手动触发时自动 analyze + test + 打 arm64 release APK 并上传为 artifact。
仓库快照只含文本文件，gradle-wrapper.jar 与启动图标由 CI 里
`flutter create --platforms=android` 补齐（不会覆盖现有代码与数据）。

## 重跑数据管线

```bash
python3 tools/build_dict.py            # 自动下载 ECDICT CSV 到 tools/.cache/
python3 tools/build_dict.py --csv /path/to/ecdict.csv
```

## 已知限制

- 中文释义来自 ECDICT，少数义项偏旧或排序不理想（如 give 的名词义排在动词义前），
  管线只做了规则清洗，没有人工校订。
- 音标为 ECDICT 的英式音标，英/美音区别只体现在发音音频与 TTS locale。
- 例句为英文原句，无中文翻译（dictionaryapi.dev 不提供）。
- 词库只含常用/考试词，生僻词查不到（会给相近建议）。
- 汉英方向未做（已定先英汉）。
