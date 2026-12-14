# 0.11.2 考试标签逐键复核（46 键）

背景：以下 46 键的考试标签（tag）与词频排名数字（frq）多为自编补充时写入，
无 ECDICT 原始条或考纲依据，界面展示会误导为考纲/权威排名。

处理原则（0.11.2）：

- 46 键 tag 全部移除：管线层删去 core_overrides / build_dict supplement /
  ABBREVIATIONS 里的 tag 字段，并由 core_overrides 的 `TAG_CLEAR` 集合在
  `apply_core_overrides` 时显式清除已有 tag（含 booking 疑似 ECDICT 带入的
  ielts——离线无法确证来源，一律按无依据隐藏）。不套用小写词标签：
  WHO/US/IT 不继承 who/us/it 的标签。
- frq 数字保留在数据里仅供内部排序（联想/汉英排序），详情页不再展示
  「词频 N」；全 lib 搜索确认详情页是唯一排名数字展示处，已移除。
- 其余词（ECDICT 原条标签）保留展示，详情页标签区加小字注明
  「考试标签为词库分类，不代表考纲」。

逐键结果（原 tag/frq 为 0.11.2 修改前 dict.json 实查值）：

| 键 | 原 tag | 原 frq | 来源判定 | 处理 |
|---|---|---|---|---|
| IT | gk | 3500 | core_overrides ABBREVIATIONS 自编写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| US | zk gk | 900 | core_overrides ABBREVIATIONS 自编写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| WHO | gk | 6000 | core_overrides ABBREVIATIONS 自编写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| air conditioner | zk gk | 6800 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| am | zk gk | 25 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| an | zk gk | 30 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| are | zk gk | 14 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| as soon as | zk gk cet4 | 2700 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| bases | gk cet4 | 4800 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| been | zk gk | 40 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| boarding pass | gk | 7500 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| booking | ielts | 3800 | 不在 core_overrides tag 里，疑似 ECDICT 原条带入，离线无法确证 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| by the way | zk gk | 2500 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| cell phone | zk gk cet4 | 2800 | build_dict.py supplement 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| check in | gk | 5400 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| check out | gk | 5600 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| credit card | zk gk cet4 | 4200 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| did | zk gk | 50 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| does | zk gk | 55 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| farthest | zk gk | 9800 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| good morning | zk gk | 2400 | build_dict.py supplement 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| good night | zk gk | 3600 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| gotten | gk cet4 | 2600 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| had | zk gk | 42 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| hanged | gk | 9000 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| has | zk gk | 45 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| how much | zk gk | 2300 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| is | zk gk | 7 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| learnt | zk gk | 5200 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| lied | gk | 6100 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| look after | zk gk cet4 | 3100 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| look forward to | zk gk cet4 | 3000 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| look up | zk gk cet4 | — | build_dict.py supplement 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| pick up | zk gk cet4 | 2900 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| railway station | zk gk | 5200 | build_dict.py supplement 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| shined | gk | 12000 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| subway station | zk gk | 6100 | build_dict.py supplement 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| take care | zk gk | 3300 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| take off | zk gk cet4 | — | build_dict.py supplement 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| take part in | zk gk cet4 | 3200 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| take place | zk gk cet4 | 2800 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| train station | zk gk | 3200 | build_dict.py supplement 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| was | zk gk | 16 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| were | zk gk | 28 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| wi-fi | gk | 4500 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |
| wifi | gk | 4600 | core_overrides OVERRIDES 自编补充写入 | 移除 tag（TAG_CLEAR 清除，frq 保留排序不展示） |

验证：`python3 tools/apply_core_overrides.py` 后 dict.json 共 26,689 条
（条数不变），46 键 tag 全空；重复执行幂等（第二次 tag_cleared=0）。
