# 词库扩充研究（0.12.0，未联网下载）

当前覆盖：英汉 26,716 条（ECDICT 筛选 + 自编补条）、汉英 CC-CEDICT
125,571 条全量、英英 WordNet 3.0 修复 2,693 条、真人录音 33 段。
本轮离线环境无新数据包，未实际扩充；以下为合法可分发路径（已核许可口径）。

| 来源 | 内容 | 许可 | 取舍 |
|---|---|---|---|
| ECDICT 全量 | 770,611 条，现仅筛 ~26.7k | MIT（多源汇编须注明） | 放宽过滤（frq≤60000/分层包）零新许可负担；包体积与低频义质量为代价 |
| Kaikki/Wiktextract | Wiktionary 结构化释义/词形/发音/翻译 | 数据 CC BY-SA 4.0（英维） | 须离线预筛小子集，署名贡献者+Kaikki，改编 SA |
| Open English WordNet 2025 | 135,969 词英英+同反义 | CC BY 4.0（+Princeton 双署名） | 升级现 WN3.0 gloss；无中文 |
| CMUdict 0.7b | 134k 美式发音 ARPAbet | BSD-2 | 补 2,534 条缺音标，需转 IPA；仅美音 |
| Tatoeba | 英中句对可定制导出 | CC BY 2.0 FR | 双语例句扩充，署名即可 |
| JMdict | 日英 ~219k | CC BY-SA 4.0 | 日语包；英文释义不能冒充日汉 |
| FreeDict | eng-fra 等 | 多为 GPL，逐本查 | 法语包候选 |
| 萌辞典 | 汉语单语 | CC BY-ND 3.0 TW | ND 禁改作，与混编不兼容，慎用 |

避坑：标 MIT 的 GitHub 字典仓库底层文本版权未清者不采用。

## 本地 OCR 评估
Android 无公开系统 OCR API；ML Kit bundled 需联网取依赖、Tesseract4Android
AAR（Apache-2.0，tessdata_fast eng ~4MB/chi_sim 2.47MB）为可行路径，
但本地 Gradle/pub 缓存均无相关依赖，离线无法构建。本轮经典模式 OCR
未实现并如实标注；图片识别走 AI BYOK 多模态。后续先 vendor
Tesseract4Android + tessdata 再接入。
