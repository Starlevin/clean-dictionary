# Lexisle 0.10.0 高频核心词对照小表

核心简明义与例句均为 Lexisle 自编（非 WordNet/ECDICT 原文），常用义优先；
数据管线 `tools/core_overrides.py` 覆盖，例句 `lib/data/examples.dart`。下表由随包 `assets/dict.json` 实测生成。

| 查询 | 前两义（中文） | 英英首义 | 例句 | 原形 |
|---|---|---|---|---|
| a | art. 一个, 一件, 一次（泛指, 用于辅音音素前） | art. one; used before a noun to mean a single person or thing not yet known | I saw a dog in the park. 我在公园里看到一只狗。 | — |
| an | art. 一个, 一件（泛指, 用于元音音素前） | art. one; the form of "a" used before a vowel sound | She ate an apple for lunch. 她午饭吃了一个苹果。 | — |
| the | art. 这, 那, 这个, 那个（特指双方都知道的人或物） | art. used before a noun to show a particular person or thing already known or mentioned | Please close the door. 请把门关上。 | — |
| I | pron. 我（主格） | pron. the person who is speaking or writing | I am a student. 我是一名学生。 | — |
| me | pron. 我（宾格） | pron. the object form of I; the person speaking, as the receiver of an action | Please help me with this box. 请帮我搬一下这个箱子。 | — |
| he | pron. 他（主格） | pron. a male person or animal already mentioned | He is my best friend. 他是我最好的朋友。 | — |
| us | pron. 我们（宾格） | pron. the object form of we; the speaker together with other people | The teacher told us a story. 老师给我们讲了一个故事。 | — |
| it | pron. 它, 这, 那（指事物、天气、时间等） | pron. a thing, animal, idea, or situation already mentioned | It is raining today. 今天在下雨。 | — |
| its | pron. 它的（形容词性物主代词） | pron. belonging to it; of a thing or animal | The cat hurt its leg. 这只猫伤了它的腿。 | — |
| who | pron. 谁, 什么人（疑问）；pron. …的人（关系代词, 引导定语从句） | pron. which person or people (in questions) | Who is that girl? 那个女孩是谁？ | — |
| or | conj. 或, 或者, 还是；conj. 否则, 不然 | conj. used to connect choices or alternatives | Tea or coffee? 喝茶还是咖啡？ | — |
| as | prep. 作为, 当作；conj. 当…时, 因为, 像…一样, 随着 | prep. in the role or job of | As a teacher, she is very patient. 作为一名老师，她很有耐心。 | — |
| at | prep. 在（地点、时刻）, 向, 朝, 以（价格、速度） | prep. in or near a place, or at a particular time | We met at the station at six. 我们六点在车站见面。 | — |
| am | v. 是, 在（be 的第一人称单数现在式, 与 I 连用） | v. the form of be used with I in the present tense | I am ready now. 我现在准备好了。 | be |
| is | v. 是, 在（be 的第三人称单数现在式） | v. the form of be used with he, she, it, or a singular noun in the present tense | She is happy today. 她今天很开心。 | be |
| are | v. 是, 在（be 的复数及第二人称现在式） | v. the form of be used with you, we, they, or plural nouns in the present tense | They are good friends. 他们是好朋友。 | be |
| was | v. 是, 在（be 的第一/三人称单数过去式） | v. the past tense of be for I, he, she, it, or a singular noun | He was at home yesterday. 他昨天在家。 | be |
| were | v. 是, 在（be 的复数及第二人称过去式） | v. the past tense of be for you, we, they, or plural nouns | We were late for school. 我们上学迟到了。 | be |
| been | v. 是, 在过（be 的过去分词, 用于完成时） | v. the past participle of be, used in perfect tenses | I have been to Beijing twice. 我去过北京两次。 | be |
| do | v. 做, 干, 办；aux. 构成疑问句和否定句（无实义） | v. to perform an action or task | Do you like music? 你喜欢音乐吗？ | — |
| does | v. 做, 干（do 的第三人称单数现在式）；aux. 构成第三人称单数疑问/否定句 | v. the third-person singular form of do in the present tense | She does her homework every day. 她每天做作业。 | do |
| did | v. 做, 干（do 的过去式）；aux. 构成过去时疑问/否定句 | v. the past tense of do | Did you see the film? 你看那部电影了吗？ | do |
| have | v. 有, 拥有, 持有；v. 吃, 喝, 经历（have lunch 吃午饭） | v. to own or possess something | I have two brothers. 我有两个兄弟。 | — |
| has | v. 有（have 的第三人称单数现在式）；aux. 已经（第三人称单数完成时） | v. the third-person singular form of have in the present tense | He has a new bike. 他有一辆新自行车。 | have |
| had | v. 有（have 的过去式和过去分词）；aux. 已经（构成过去完成时） | v. the past tense and past participle of have | We had a great time yesterday. 我们昨天玩得很开心。 | have |
| can | aux. 能, 会, 可以（能力、许可）；aux. 可能（疑问/否定句中表推测） | aux. to be able to do something; to be allowed to | I can swim very well. 我游泳游得很好。 | — |
| may | aux. 可以, 能够（许可、请求）；aux. 可能, 也许（推测） | aux. used to ask for or give permission | May I come in? 我可以进来吗？ | — |
| will | aux. 将, 会（将来时）；aux. 愿意, 乐意（请求、意愿） | aux. used to talk about the future | I will call you tomorrow. 我明天给你打电话。 | — |
| more | adj. 更多的, 更大的（many/much 的比较级）；adv. 更, 更加, 更多 | adj. a larger amount or number of something | I need more time. 我需要更多时间。 | — |
| go | v. 去, 走, 前往；v. 变得, 变成（go bad 变坏） | v. to move or travel to a place | We went to the park yesterday. 我们昨天去了公园。 | — |
| run | v. 跑, 奔跑；v. 经营, 管理, 运行（机器/程序） | v. to move fast on foot | He runs every morning. 他每天早上跑步。 | run |
| take | v. 拿, 取, 带走；v. 乘坐, 服用, 花费（时间） | v. to pick up, carry, or bring something | Take your time. 慢慢来，不着急。 | — |
| get | v. 得到, 获得, 收到；v. 变得, 成为 | v. to receive, buy, or obtain something | I got a letter from my friend. 我收到朋友的一封信。 | — |
| book | n. 书, 书籍, 本子；v. 预订, 预约（票、房间、座位） | n. a set of printed pages bound together to read | This book is very interesting. 这本书很有趣。 | — |
| booking | n. 预订, 预约（票、酒店、座位等）；n. 预约的演出/合同 | n. an arrangement to reserve a ticket, room, table, or seat | I made a booking for two nights. 我预订了两个晚上。 | book |

## 大小写命中对照

| 输入 | 命中条 | 首义 |
|---|---|---|
| who | who | pron. 谁, 什么人（疑问） |
| Who | who | pron. 谁, 什么人（疑问） |
| WHO | WHO | abbr. 世界卫生组织（World Health Organization） |
| us | us | pron. 我们（宾格） |
| Us | us | pron. 我们（宾格） |
| US | US | abbr. 美国（the United States） |
| it | it | pron. 它, 这, 那（指事物、天气、时间等） |
| It | it | pron. 它, 这, 那（指事物、天气、时间等） |
| IT | IT | abbr. 信息技术（information technology） |

## 词形与短语补齐（0.10.0）

词形条：were（be 过去式复数）、gotten（get 过去分词·美）、hanged（hang 绞刑）、learnt（learn·英）、lied（lie 说谎）、shined（shine 擦亮）、bases（base/basis 复数分读）、farthest（far 最高级）；does 首义 do 三单、doe 复数列第三义。

短语直查：boarding pass、air conditioner、credit card、good night、look after、pick up、check in、check out、as soon as、by the way、how much、take care、take place、look forward to、take part in、Wi-Fi/wifi（自编简义+双语例句，词组整体优先）。
