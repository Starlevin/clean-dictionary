#!/usr/bin/env python3
"""高频核心词自编简明义覆盖表（Lexisle 自编，非 WordNet/ECDICT 原文）。

背景：ECDICT 英英释义对 who/us/it/as 等高频功能词只收专名/缩写义
（who=世卫组织、us=美国、it=信息技术、as=砷…），学生查词被误导。
本表以独立编写的核心简明义（常用义优先）覆盖 t/d，例句见
lib/data/examples.dart 同批自编。大小写缩写 WHO/US/IT 单独成条，
普通词与句首 Who/It 命中小写条，专有义不混排第一。
apply_core_overrides(entries) 幂等：管线 build_dict.py 与
tools/apply_core_overrides.py（对现有 dict.json）共用。
"""

# 每条: t 中文义(词性分行), d 英英简明义(自编), p 音标(可选),
# x 词形(可选, 给出则整体替换), frq/tag(可选, 新条目用)
OVERRIDES = {
    # ---- 冠词 ----
    "a": {"t": "art. 一个, 一件, 一次（泛指, 用于辅音音素前）",
          "d": "art. one; used before a noun to mean a single person or thing not yet known\nart. each; every (as in twice a day)", "p": "ə"},
    "an": {"t": "art. 一个, 一件（泛指, 用于元音音素前）",
           "d": "art. one; the form of \"a\" used before a vowel sound", "p": "ən", "frq": 30},
    "the": {"t": "art. 这, 那, 这个, 那个（特指双方都知道的人或物）",
            "d": "art. used before a noun to show a particular person or thing already known or mentioned", "p": "ðə"},
    # ---- 代词 ----
    "i": {"t": "pron. 我（主格）",
          "d": "pron. the person who is speaking or writing", "p": "aɪ"},
    "me": {"t": "pron. 我（宾格）",
           "d": "pron. the object form of I; the person speaking, as the receiver of an action", "p": "miː", "x": ""},
    "he": {"t": "pron. 他（主格）",
           "d": "pron. a male person or animal already mentioned", "p": "hiː"},
    "us": {"t": "pron. 我们（宾格）",
           "d": "pron. the object form of we; the speaker together with other people", "p": "ʌs"},
    "it": {"t": "pron. 它, 这, 那（指事物、天气、时间等）",
           "d": "pron. a thing, animal, idea, or situation already mentioned\npron. used for weather, time, and distance", "p": "ɪt"},
    "its": {"t": "pron. 它的（形容词性物主代词）",
            "d": "pron. belonging to it; of a thing or animal", "p": "ɪts"},
    "who": {"t": "pron. 谁, 什么人（疑问）\npron. …的人（关系代词, 引导定语从句）",
            "d": "pron. which person or people (in questions)\npron. the person or people that (in relative clauses)", "p": "huː"},
    # ---- 连词/介词 ----
    "or": {"t": "conj. 或, 或者, 还是\nconj. 否则, 不然",
           "d": "conj. used to connect choices or alternatives\nconj. if not; otherwise", "p": "ɔː"},
    "as": {"t": "prep. 作为, 当作\nconj. 当…时, 因为, 像…一样, 随着\nadv. 同样地（as…as 与…一样）",
           "d": "prep. in the role or job of\nconj. while; because; in the way that\nadv. equally (as...as)", "p": "æz"},
    "at": {"t": "prep. 在（地点、时刻）, 向, 朝, 以（价格、速度）",
           "d": "prep. in or near a place, or at a particular time\nprep. towards; at a price or speed", "p": "æt"},
    # ---- be 动词各形式 ----
    "am": {"t": "v. 是, 在（be 的第一人称单数现在式, 与 I 连用）",
           "d": "v. the form of be used with I in the present tense", "p": "æm", "x": "0:be", "frq": 25},
    "is": {"t": "v. 是, 在（be 的第三人称单数现在式）",
           "d": "v. the form of be used with he, she, it, or a singular noun in the present tense",
           "p": "ɪz", "x": "0:be", "frq": 7},
    "are": {"t": "v. 是, 在（be 的复数及第二人称现在式）",
            "d": "v. the form of be used with you, we, they, or plural nouns in the present tense",
            "p": "ɑː", "x": "0:be", "frq": 14},
    "was": {"t": "v. 是, 在（be 的第一/三人称单数过去式）",
            "d": "v. the past tense of be for I, he, she, it, or a singular noun",
            "p": "wɒz", "x": "0:be", "frq": 16},
    "were": {"t": "v. 是, 在（be 的复数及第二人称过去式）",
             "d": "v. the past tense of be for you, we, they, or plural nouns",
             "p": "wɜː", "x": "0:be", "frq": 28},
    "been": {"t": "v. 是, 在过（be 的过去分词, 用于完成时）",
             "d": "v. the past participle of be, used in perfect tenses",
             "p": "biːn", "x": "0:be", "frq": 40},
    # ---- do / have ----
    "do": {"t": "v. 做, 干, 办\naux. 构成疑问句和否定句（无实义）\naux. 强调（确实）",
           "d": "v. to perform an action or task\naux. used to form questions and negatives\naux. used for emphasis",
           "p": "duː"},
    "does": {"t": "v. 做, 干（do 的第三人称单数现在式）\naux. 构成第三人称单数疑问/否定句\nn. 母鹿, 雌兔（doe 的复数, 读 /dəʊz/）",
             "d": "v. the third-person singular form of do in the present tense\naux. used to form questions and negatives with he, she, or it\nn. plural of doe, female deer or rabbits",
             "p": "dʌz", "x": "0:do", "frq": 55},
    "did": {"t": "v. 做, 干（do 的过去式）\naux. 构成过去时疑问/否定句",
            "d": "v. the past tense of do\naux. used to form past-tense questions and negatives",
            "p": "dɪd", "x": "0:do", "frq": 50},
    "have": {"t": "v. 有, 拥有, 持有\nv. 吃, 喝, 经历（have lunch 吃午饭）\naux. 已经（构成完成时）",
             "d": "v. to own or possess something\nv. to eat, drink, or experience something\naux. used with a past participle to form perfect tenses",
             "p": "hæv"},
    "has": {"t": "v. 有（have 的第三人称单数现在式）\naux. 已经（第三人称单数完成时）",
            "d": "v. the third-person singular form of have in the present tense\naux. used in perfect tenses with he, she, or it",
            "p": "hæz", "x": "0:have", "frq": 45},
    "had": {"t": "v. 有（have 的过去式和过去分词）\naux. 已经（构成过去完成时）",
            "d": "v. the past tense and past participle of have\naux. used to form the past perfect tense",
            "p": "hæd", "x": "0:have", "frq": 42},
    # ---- 情态动词 ----
    "can": {"t": "aux. 能, 会, 可以（能力、许可）\naux. 可能（疑问/否定句中表推测）\nn. 罐, 罐头, 容器",
            "d": "aux. to be able to do something; to be allowed to\naux. used to ask permission or make requests\nn. a metal container for food or drink",
            "p": "kæn", "x": "p:could/s:cans"},
    "may": {"t": "aux. 可以, 能够（许可、请求）\naux. 可能, 也许（推测）\nn. 五月（May, 首字母大写）",
            "d": "aux. used to ask for or give permission\naux. possibly; used to say something might happen\nn. the fifth month of the year (May)",
            "p": "meɪ"},
    "will": {"t": "aux. 将, 会（将来时）\naux. 愿意, 乐意（请求、意愿）\nn. 意志, 遗嘱",
             "d": "aux. used to talk about the future\naux. used for requests, offers, and willingness\nn. determination; a legal document about property after death",
             "p": "wɪl"},
    "more": {"t": "adj. 更多的, 更大的（many/much 的比较级）\nadv. 更, 更加, 更多\npron. 更多的人或物",
             "d": "adj. a larger amount or number of something\nadv. to a greater degree; again or for longer\npron. a larger amount or number",
             "p": "mɔː"},
    # ---- 高频动词/名词（常用义优先, 自编简明义）----
    "go": {"t": "v. 去, 走, 前往\nv. 变得, 变成（go bad 变坏）\nv. 进行, 进展, 运转\nn. 尝试, 轮次",
           "d": "v. to move or travel to a place\nv. to become (go bad, go quiet)\nv. to happen or make progress\nn. an attempt or a turn",
           "p": "ɡəʊ"},
    "run": {"t": "v. 跑, 奔跑\nv. 经营, 管理, 运行（机器/程序）\nn. 跑, 赛跑, 一段路程",
            "d": "v. to move fast on foot\nv. to manage a business; to operate a machine or program\nn. an act of running; a journey or route",
            "p": "rʌn"},
    "take": {"t": "v. 拿, 取, 带走\nv. 乘坐, 服用, 花费（时间）\nv. 接受, 参加（考试）, 拍照",
             "d": "v. to pick up, carry, or bring something\nv. to travel by; to swallow medicine; to need time\nv. to accept; to do an exam; to photograph",
             "p": "teɪk"},
    "get": {"t": "v. 得到, 获得, 收到\nv. 变得, 成为\nv. 到达, 抵达\nv. 理解, 听懂",
            "d": "v. to receive, buy, or obtain something\nv. to become\nv. to arrive at a place\nv. to understand",
            "p": "ɡet"},
    "book": {"t": "n. 书, 书籍, 本子\nv. 预订, 预约（票、房间、座位）",
             "d": "n. a set of printed pages bound together to read\nv. to reserve a ticket, room, table, or seat in advance",
             "p": "bʊk"},
    "booking": {"t": "n. 预订, 预约（票、酒店、座位等）\nn. 预约的演出/合同",
                "d": "n. an arrangement to reserve a ticket, room, table, or seat\nn. an engagement for a performer",
                "p": "ˈbʊkɪŋ", "frq": 3800},
    # ---- B 词形补条（原始词条/词形双向）----
    "gotten": {"t": "v. 得到, 变得（get 的过去分词, 美式常用）",
               "d": "v. past participle of get, common in American English",
               "p": "ˈɡɒtn", "x": "0:get", "frq": 2600},
    "hanged": {"t": "v. 绞死, 处绞刑（hang 表绞刑时的过去式/过去分词）",
               "d": "v. past tense and past participle of hang, used for execution by hanging (things are hung)",
               "p": "hæŋd", "x": "0:hang", "frq": 9000},
    "learnt": {"t": "v. 学习, 学会（learn 的过去式/过去分词, 英式常用）",
               "d": "v. past tense and past participle of learn, common in British English",
               "p": "lɜːnt", "x": "0:learn", "frq": 5200},
    "lied": {"t": "v. 说谎（lie 表说谎的过去式/过去分词；躺为 lay/lain）",
             "d": "v. past tense and past participle of lie, meaning to say something untrue",
             "p": "laɪd", "x": "0:lie", "frq": 6100},
    "shined": {"t": "v. 擦亮, 使发光（shine 的过去式/过去分词, 多用于及物义；照耀多用 shone）",
               "d": "v. past tense and past participle of shine, often for polishing; shone is used for giving out light",
               "p": "ʃaɪnd", "x": "0:shine", "frq": 12000},
    "bases": {"t": "n. 基础, 底部, 基地, 垒（base 的复数, 读 /ˈbeɪsɪz/）\nn. 基础, 依据（basis 的复数, 读 /ˈbeɪsiːz/）",
              "d": "n. plural of base: bottoms, foundations, or military bases\nn. plural of basis: the reasons or facts something is built on",
              "p": "ˈbeɪsɪz", "x": "0:base", "frq": 4800},
    "farthest": {"t": "adj. 最远的（far 的最高级, 指距离）\nadv. 最远地, 到最远处",
                 "d": "adj. at the greatest distance (superlative of far)\nadv. to the greatest distance",
                 "p": "ˈfɑːðɪst", "x": "0:far", "frq": 9800},
    # ---- B 基础短语直查（自编简义, 词组整体优先）----
    "boarding pass": {"t": "n. 登机牌", "p": "ˈbɔːdɪŋ pɑːs",
                      "d": "n. a card or phone pass that lets a passenger board a plane", "frq": 7500},
    "air conditioner": {"t": "n. 空调, 空调机", "p": "eə kənˈdɪʃənə",
                        "d": "n. a machine that cools and dries the air in a room", "frq": 6800},
    "credit card": {"t": "n. 信用卡", "p": "ˈkredɪt kɑːd",
                    "d": "n. a plastic card used to buy things and pay later", "frq": 4200},
    "good night": {"t": "int. 晚安", "p": "ˌɡʊd ˈnaɪt",
                   "d": "int. a greeting said when leaving at night or going to bed", "frq": 3600},
    "look after": {"t": "v. 照顾, 照看, 保管", "p": "lʊk ˈɑːftə",
                   "d": "v. to take care of a person, animal, or thing", "frq": 3100},
    "pick up": {"t": "v. 捡起, 拿起\nv. 接（人）, 搭载\nv. 学会, 习得（偶然）",
                "d": "v. to lift something from a surface\nv. to collect a person or thing\nv. to learn something without formal lessons",
                "frq": 2900},
    "check in": {"t": "v. 办理入住/登机手续, 报到登记", "p": "tʃek ɪn",
                 "d": "v. to register at a hotel or airport on arrival", "frq": 5400},
    "check out": {"t": "v. 退房, 结账离开\nv. 查看, 核查, 试试",
                  "d": "v. to leave a hotel after paying\nv. to look at or examine something",
                  "frq": 5600},
    "as soon as": {"t": "conj. 一…就…, 尽快", "p": "əz suːn æz",
                   "d": "conj. immediately after something happens; as quickly as possible", "frq": 2700},
    "by the way": {"t": "adv. 顺便说一下, 顺便问一下", "p": "baɪ ðə weɪ",
                   "d": "adv. used to introduce a new topic or an extra remark", "frq": 2500},
    "how much": {"t": "adv. 多少钱, 多少（不可数）", "p": "haʊ mʌtʃ",
                 "d": "adv. used to ask the price or amount of something", "frq": 2300},
    "take care": {"t": "v. 小心, 当心\nint. 保重（告别语）",
                  "d": "v. to be careful\nint. goodbye; look after yourself", "frq": 3300},
    "take place": {"t": "v. 发生, 举行（按计划）", "p": "teɪk pleɪs",
                   "d": "v. to happen, especially as planned", "frq": 2800},
    "look forward to": {"t": "v. 盼望, 期待（后接名词或动名词）", "p": "lʊk ˈfɔːwəd tuː",
                        "d": "v. to be pleased and excited about something that will happen", "frq": 3000},
    "take part in": {"t": "v. 参加, 参与（活动）", "p": "teɪk pɑːt ɪn",
                     "d": "v. to join in an activity with other people", "frq": 3200},
    "wi-fi": {"t": "n. 无线网络, 无线局域网（Wi-Fi）", "p": "ˈwaɪ faɪ",
              "d": "n. a wireless system for connecting computers and phones to the internet", "frq": 4500},
    "wifi": {"t": "n. 无线网络, 无线局域网（同 Wi-Fi）", "p": "ˈwaɪ faɪ",
             "d": "n. a wireless system for connecting computers and phones to the internet", "frq": 4600},

    # ---- 0.11 日常义修正（50 词抽验 + 前125高频快检，自编简明义）----
    "where": {"t": "adv. 在哪里, 到哪里\nconj. 在…的地方", "p": "weə",
              "d": "adv. at, in, or to what place\nconj. at or in the place that"},
    "see": {"t": "v. 看见, 看到\nv. 明白, 理解, 知道\nv. 见面, 拜访, 参观", "p": "siː",
            "d": "v. to notice with your eyes\nv. to understand or realize\nv. to meet or visit someone"},
    "down": {"t": "adv. 向下, 往下, 下来\nprep. 沿着…向下\nadj. 情绪低落的, 停机的", "p": "daʊn",
             "d": "adv. towards a lower place or position\nprep. from a higher to a lower point along\nadj. sad; not working (of a computer)"},
    "after": {"t": "prep. 在…之后\nconj. 在…以后\nadv. 后来, 之后", "p": "ˈɑːftə",
              "d": "prep. later than something\nconj. after something happens\nadv. later"},
    "with": {"t": "prep. 和, 跟, 与…一起\nprep. 用, 以（工具、方式）\nprep. 带有, 具有", "p": "wɪð",
             "d": "prep. together with someone or something\nprep. using something\nprep. having something"},
    "him": {"t": "pron. 他（宾格）", "p": "hɪm",
            "d": "pron. the object form of he; a male person already mentioned"},
    "our": {"t": "pron. 我们的（形容词性物主代词）", "p": "aʊə",
            "d": "pron. belonging to us; of the speaker and others"},
    "tell": {"t": "v. 告诉, 说\nv. 讲述（故事）\nv. 分辨, 判断（tell A from B）", "p": "tel",
             "d": "v. to say something to someone\nv. to describe a story or event\nv. to recognize or judge"},
    "in": {"t": "prep. 在…里面, 在（地点、时间）\nadv. 进来, 在家, 到达\nadj. 流行的", "p": "ɪn",
           "d": "prep. inside a place; during a period of time\nadv. into a place; at home\nadj. fashionable"},
    "out": {"t": "adv. 出去, 在外, 不在家\nadv. 熄灭, 结束, 过时\nprep. 从…出来（out of）", "p": "aʊt",
            "d": "adv. away from inside; not at home\nadv. no longer burning, working, or fashionable\nprep. out of: from inside something"},
    "give": {"t": "v. 给, 给予, 赠送\nv. 提供, 举办（give a talk）\nv. 让步, 塌陷", "p": "ɡɪv",
             "d": "v. to hand something to someone\nv. to provide or organize something\nv. to bend or break under pressure"},
    "good": {"t": "adj. 好的, 优良的\nadj. 愉快的, 有益的, 擅长的（good at）\nn. 好处, 利益", "p": "ɡʊd",
             "d": "adj. of high quality; pleasant\nadj. helpful; skilled at something\nn. benefit or advantage"},
    "like": {"t": "v. 喜欢, 想要\nprep. 像, 如同\nconj. 像…一样（口语）", "p": "laɪk",
             "d": "v. to enjoy or want something\nprep. similar to someone or something\nconj. in the same way as (informal)"},
    # 前125高频快检同类问题一并修
    "be": {"t": "v. 是, 在, 成为（原形, 形式 am/is/are/was/were/been）", "p": "biː",
           "d": "v. to exist; to have a quality or identity (forms: am, is, are, was, were, been)"},
    "and": {"t": "conj. 和, 与, 并且, 然后", "p": "ænd",
            "d": "conj. used to connect words, phrases, or sentences"},
    "of": {"t": "prep. …的, 属于…\nprep. 关于, 由…制成, …之中", "p": "ɒv",
           "d": "prep. belonging to or connected with\nprep. about; made from; among"},
    "to": {"t": "prep. 到, 向, 给\nprep. 不定式标记（to do）", "p": "tuː",
           "d": "prep. towards a place, person, or time\nprep. used before a verb to form the infinitive"},
    "that": {"t": "pron. 那, 那个\nconj. 引导从句（that 从句）\nadv. 那么, 那样", "p": "ðæt",
             "d": "pron. the person or thing mentioned or further away\nconj. used to introduce a clause\nadv. to such a degree"},
    "for": {"t": "prep. 为了, 给, 供\nprep. 因为, 持续（时间）, 代表", "p": "fɔː",
            "d": "prep. intended for someone or something\nprep. because of; during a period; representing"},
    "you": {"t": "pron. 你, 你们（主格/宾格）", "p": "juː",
            "d": "pron. the person or people being spoken to"},
    "this": {"t": "pron. 这, 这个\nadj. 这个（this book）\nadv. 这么（this far）", "p": "ðɪs",
             "d": "pron. the person or thing near or just mentioned\nadj. referring to a specific thing near\nadv. to this degree"},
    "they": {"t": "pron. 他们, 她们, 它们（主格）", "p": "ðeɪ",
             "d": "pron. people or things already mentioned (subject form)"},
    "but": {"t": "conj. 但是, 然而\nprep. 除…之外（all but）\nadv. 只, 仅仅", "p": "bʌt",
            "d": "conj. used to introduce something different or surprising\nprep. except\nadv. only"},
    "we": {"t": "pron. 我们（主格）", "p": "wiː",
           "d": "pron. the speaker together with other people (subject form)"},
    "his": {"t": "pron. 他的（物主代词）", "p": "hɪz",
            "d": "pron. belonging to a male person already mentioned"},
    "from": {"t": "prep. 从, 来自\nprep. 由于, 与…不同（different from）", "p": "frɒm",
             "d": "prep. starting at a place or time; coming from\nprep. because of; different from"},
    "not": {"t": "adv. 不, 没有（否定）", "p": "nɒt",
            "d": "adv. used to make a verb or statement negative"},
    "by": {"t": "prep. 被, 由\nprep. 在…旁边, 不迟于, 乘（交通工具）", "p": "baɪ",
           "d": "prep. done by someone or something\nprep. near; not later than; using transport"},
    "she": {"t": "pron. 她（主格）", "p": "ʃiː",
            "d": "pron. a female person already mentioned (subject form)"},
    "what": {"t": "pron. 什么\nadj. 什么样的, 多么（What a day!）", "p": "wɒt",
             "d": "pron. used to ask about a thing or information\nadj. used to ask about kind; how great"},
    "their": {"t": "pron. 他/她/它们的（物主代词）", "p": "ðeə",
              "d": "pron. belonging to them"},
    "if": {"t": "conj. 如果, 假如\nconj. 是否（宾语从句）", "p": "ɪf",
           "d": "conj. in the case that; supposing\nconj. whether"},
    "would": {"t": "aux. 将会, 愿意（will 的过去式）\naux. 请求/建议（Would you…?）", "p": "wʊd",
              "d": "aux. past form of will; used for imagined situations\naux. used in polite requests and offers"},
    "her": {"t": "pron. 她（宾格）, 她的", "p": "hɜː",
            "d": "pron. the object form of she; belonging to her"},
    "all": {"t": "adj. 所有的, 全部的\npron. 全部, 所有人/物\nadv. 完全, 全都", "p": "ɔːl",
            "d": "adj. every one of a group\npron. everything or everyone\nadv. completely"},
    "my": {"t": "pron. 我的（形容词性物主代词）", "p": "maɪ",
           "d": "pron. belonging to me"},
    "make": {"t": "v. 做, 制造, 制作\nv. 使, 让（make sb do）\nv. 赚（钱）, 成为", "p": "meɪk",
             "d": "v. to create or produce something\nv. to cause someone to do or feel something\nv. to earn money; to become"},
    "about": {"t": "prep. 关于\nadv. 大约, 左右\nprep. 在…周围", "p": "əˈbaʊt",
              "d": "prep. concerning a subject\nadv. approximately\nprep. around a place"},
    "know": {"t": "v. 知道, 了解\nv. 认识（某人）\nv. 确信, 明白", "p": "nəʊ",
             "d": "v. to have information or understanding\nv. to be familiar with a person or place\nv. to be certain"},
    "up": {"t": "adv. 向上, 起来, 完（eat up）\nprep. 沿着…向上\nadj. 起床的, 运转的", "p": "ʌp",
           "d": "adv. towards a higher place; completely\nprep. along or to a higher point\nadj. out of bed; working"},
    "one": {"t": "num. 一, 一个\npron. 一个人, 人们（泛指）", "p": "wʌn",
            "d": "num. the number 1\npron. a person in general"},
    "time": {"t": "n. 时间, 时刻\nn. 次, 回, 倍\nv. 计时, 安排时间", "p": "taɪm",
             "d": "n. minutes, hours, and days; a particular moment\nn. an occasion; multiplied by\nv. to measure or arrange the time of something"},
    "there": {"t": "adv. 在那里, 到那里\npron. 有（there is/are 存在句）", "p": "ðeə",
              "d": "adv. in or to that place\npron. used with be to say something exists"},
    "year": {"t": "n. 年, 年份\nn. 岁数, 年纪", "p": "jɪə",
             "d": "n. a period of twelve months\nn. age in years"},
    "so": {"t": "adv. 如此, 这么, 很\nconj. 所以, 因此\nadv. 也一样（So do I）", "p": "səʊ",
           "d": "adv. to such a degree; very\nconj. therefore\nadv. also (in short answers)"},
    "think": {"t": "v. 想, 思考\nv. 认为, 以为\nv. 打算, 考虑", "p": "θɪŋk",
              "d": "v. to use your mind\nv. to believe or have an opinion\nv. to plan or consider"},
    "when": {"t": "adv. 什么时候\nconj. 当…时, 每当", "p": "wen",
             "d": "adv. at what time\nconj. at the time that; whenever"},
    "which": {"t": "pron. 哪一个, 哪些\npron. …的（关系代词, 指物）", "p": "wɪtʃ",
              "d": "pron. used to ask about a choice\npron. referring to a thing just mentioned"},
    "them": {"t": "pron. 他们, 她们, 它们（宾格）", "p": "ðem",
             "d": "pron. the object form of they"},
    "some": {"t": "adj. 一些, 某些\npron. 一些人/物\nadv. 大约（some 20 people）", "p": "sʌm",
             "d": "adj. an amount or number of something\npron. some people or things\nadv. approximately"},
    "people": {"t": "n. 人, 人们\nn. 民族, 人民", "p": "ˈpiːpl",
               "d": "n. human beings in general\nn. the citizens or ethnic group of a place"},
    "into": {"t": "prep. 进入…里面, 到…里\nprep. 变成（turn into）", "p": "ˈɪntuː",
             "d": "prep. to the inside of something\nprep. becoming something different"},
    "just": {"t": "adv. 刚刚, 才\nadv. 只是, 仅仅, 正好\nadj. 公正的", "p": "dʒʌst",
             "d": "adv. a very short time ago\nadv. only; exactly\nadj. fair and right"},
    "your": {"t": "pron. 你/你们的（物主代词）", "p": "jɔː",
             "d": "pron. belonging to you"},
    "come": {"t": "v. 来, 到来\nv. 发生, 出现（come true 实现）", "p": "kʌm",
             "d": "v. to move towards a place or person\nv. to happen or arrive"},
    "could": {"t": "aux. 能, 可以（can 的过去式）\naux. 请求（Could you…?）", "p": "kʊd",
              "d": "aux. past form of can; used for possibility\naux. used in polite requests"},
    "now": {"t": "adv. 现在, 此刻\nadv. 立刻, 马上", "p": "naʊ",
            "d": "adv. at the present time\nadv. immediately"},
    "than": {"t": "conj. 比（比较级连词）", "p": "ðæn",
             "d": "conj. used after a comparative to compare two things"},
    "other": {"t": "adj. 其他的, 另外的\npron. 其他人/物", "p": "ˈʌðə",
              "d": "adj. different from the one mentioned\npron. another person or thing"},
    "how": {"t": "adv. 如何, 怎样\nadv. 多么, 多少（how much/many）", "p": "haʊ",
            "d": "adv. in what way\nadv. to what degree or amount"},
    "then": {"t": "adv. 然后, 接着\nadv. 那时, 当时", "p": "ðen",
             "d": "adv. after that; next\nadv. at that time"},
    "these": {"t": "pron. 这些\nadj. 这些（these books）", "p": "ðiːz",
              "d": "pron. the plural of this\nadj. referring to specific things near"},
    "want": {"t": "v. 想要, 需要\nn. 缺乏, 需要的东西", "p": "wɒnt",
             "d": "v. to wish for something\nn. a lack of something needed"},
    "way": {"t": "n. 方法, 方式\nn. 路, 路线, 方向\nn. 方面, 习惯", "p": "weɪ",
            "d": "n. a method of doing something\nn. a road or route\nn. a respect or habit"},
    "look": {"t": "v. 看, 瞧\nv. 看起来（look tired）\nn. 一看, 外貌", "p": "lʊk",
             "d": "v. to direct your eyes towards something\nv. to seem or appear\nn. an act of looking; appearance"},
    "first": {"t": "adj. 第一的, 最初的\nadv. 首先, 先\nn. 第一名, 首次", "p": "fɜːst",
              "d": "adj. coming before all others\nadv. before anything else\nn. the first person, thing, or time"},
    "also": {"t": "adv. 也, 而且, 此外", "p": "ˈɔːlsəʊ",
             "d": "adv. in addition; too"},
    "new": {"t": "adj. 新的, 新近的\nadj. 不熟悉的（new to）", "p": "njuː",
            "d": "adj. recently made, bought, or discovered\nadj. not familiar with something"},
    "because": {"t": "conj. 因为", "p": "bɪˈkɒz",
                "d": "conj. for the reason that"},
    "day": {"t": "n. 天, 日, 白天\nn. 时期, 时代（these days）", "p": "deɪ",
            "d": "n. a period of 24 hours; daytime\nn. a period of time"},
    "use": {"t": "v. 使用, 利用\nn. 用途, 使用", "p": "juːz",
            "d": "v. to do something with a tool or method\nn. the purpose or act of using something"},
    "no": {"t": "adv. 不, 没有\nadj. 没有的（no time）\nn. 否定的回答", "p": "nəʊ",
           "d": "adv. used to give a negative answer\nadj. not any\nn. a negative answer"},
    "man": {"t": "n. 男人, 男子\nn. 人类, 人", "p": "mæn",
            "d": "n. an adult male human\nn. human beings in general"},
    "find": {"t": "v. 找到, 发现\nv. 感到, 觉得（find it hard）", "p": "faɪnd",
             "d": "v. to discover or get something after searching\nv. to feel or experience something"},
    "here": {"t": "adv. 在这里, 到这里\nint. 给你（Here you are）", "p": "hɪə",
             "d": "adv. in, at, or to this place\nint. used when giving something to someone"},
    "thing": {"t": "n. 东西, 事物\nn. 事情, 情况", "p": "θɪŋ",
              "d": "n. an object or item\nn. a fact, event, or situation"},
    "many": {"t": "adj. 许多的（可数）\npron. 许多人/物", "p": "ˈmeni",
             "d": "adj. a large number of countable things\npron. a large number of people or things"},
    "well": {"t": "adv. 好, 顺利地\nadj. 健康的, 好的\nint. 嗯, 那么（话语标记）\nn. 井", "p": "wel",
             "d": "adv. in a good or successful way\nadj. healthy\nint. used to start speaking or pause\nn. a deep hole for water"},
    "only": {"t": "adv. 只, 仅仅, 才\nadj. 唯一的, 仅有的", "p": "ˈəʊnli",
             "d": "adv. no more than; just\nadj. the single one"},
    "those": {"t": "pron. 那些\nadj. 那些（those days）", "p": "ðəʊz",
              "d": "pron. the plural of that\nadj. referring to specific things further away"},
    "very": {"t": "adv. 很, 非常\nadj. 正是那个, 恰好的（the very day）", "p": "ˈveri",
             "d": "adv. to a great degree\nadj. exactly that one"},
    "even": {"t": "adv. 甚至, 连…都\nadj. 平坦的, 偶数的, 相等的", "p": "ˈiːvn",
             "d": "adv. used for emphasis, surprisingly\nadj. flat; divisible by two; equal"},
    "back": {"t": "adv. 回来, 向后, 恢复\nn. 背, 后面\nadj. 后面的, 过去的", "p": "bæk",
             "d": "adv. returning to a place or state\nn. the rear part of the body or something\nadj. at the rear; from the past"},
    "any": {"t": "adj. 任何的, 一些（疑问/否定）\npron. 任何人/物", "p": "ˈeni",
            "d": "adj. one or some of any kind\npron. any person or thing"},
    "through": {"t": "prep. 穿过, 通过\nprep. 凭借, 因为, 整个…期间", "p": "θruː",
                "d": "prep. from one side to the other\nprep. by means of; during the whole period"},
    "life": {"t": "n. 生活, 生命\nn. 一生, 寿命", "p": "laɪf",
             "d": "n. the state of being alive; daily living\nn. the period from birth to death"},
    "child": {"t": "n. 孩子, 儿童\nn. 子女", "p": "tʃaɪld",
              "d": "n. a young person\nn. a son or daughter"},
    "work": {"t": "v. 工作, 劳动\nv. 运转, 起作用\nn. 工作, 作品", "p": "wɜːk",
             "d": "v. to do a job or task\nv. to operate or have an effect\nn. a job; something made or done"},
    "should": {"t": "aux. 应该, 应当\naux. 将会（shall 的过去式, 较少用）", "p": "ʃʊd",
               "d": "aux. used to give advice or say what is right\naux. past form of shall"},
    "say": {"t": "v. 说, 讲\nv. 表明, 显示（The sign says…）", "p": "seɪ",
            "d": "v. to speak words\nv. to show or give information"},
    "on": {"t": "prep. 在…上面\nprep. 在（日期）, 关于\nadv. 继续, 向前, 开着", "p": "ɒn",
           "d": "prep. resting on a surface\nprep. on a day; about a subject\nadv. continuing; switched on"},
    "n't": {"t": "adv. 不（not 的缩略, 如 don't）", "p": "nt",
            "d": "adv. short form of not, as in don't and can't"},
    # ---- 0.11.2 首义修正（限定组, 自编简明义, t/d 首义与词性对齐）----
    # ECDICT/WordNet 首列多为生僻义（keep 城堡、let 网球、begin 人名、
    # over 板球、still 剧照、small 背部、mean 平均数、might 只有力量…），
    # 常用义提到首位, 合理次义后置保留。
    "own": {"t": "adj. 自己的\nv. 拥有, 持有\nv. 承认（own up 坦白）",
            "d": "adj. belonging to a particular person; one's own\nv. to have or possess something\nv. to admit something (own up)",
            "p": "əʊn"},
    "keep": {"t": "v. 保持, 使处于某种状态\nv. 继续, 持续（keep doing）\nv. 保存, 保管, 遵守（承诺/规则）\nn. 城堡主楼, 塔楼（中世纪城堡）",
             "d": "v. to stay or make something stay in a state or place\nv. to continue doing something\nv. to hold on to something; to obey a promise or rule\nn. the main tower of a medieval castle",
             "p": "kiːp"},
    "let": {"t": "v. 允许, 让（let sb do sth）\nv. 出租（房屋）\nn. 网球擦网重发球",
            "d": "v. to allow someone to do something\nv. to rent out a house or room\nn. in tennis, a serve that touches the net and is played again",
            "p": "let"},
    "northern": {"t": "adj. 北方的, 北部的, 来自北方的",
                 "d": "adj. in or from the north part of a place",
                 "p": "ˈnɔːðən"},
    "begin": {"t": "v. 开始, 着手",
              "d": "v. to start; to start doing something",
              "p": "bɪˈɡɪn"},
    "over": {"t": "prep. 在…上方, 越过, 覆盖…\nadv. 结束, 翻过来, 到另一边\nadj. 结束的\nn. 板球一轮（六球）",
             "d": "prep. above or across something; covering something\nadv. finished; to the other side\nadj. finished\nn. in cricket, a set of six balls bowled by one player",
             "p": "ˈəʊvə"},
    "still": {"t": "adv. 仍然, 还\nadj. 静止的, 安静的, 不起泡的（饮料）\nn. 剧照, 静物照片\nn. 蒸馏器",
              "d": "adv. continuing up to now; even now\nadj. not moving; quiet; without bubbles (of a drink)\nn. a photograph from a film\nn. equipment used for distilling liquids",
              "p": "stɪl"},
    "without": {"t": "prep. 没有, 缺乏, 不带",
                "d": "prep. not having something; lacking something",
                "p": "wɪˈðaʊt"},
    "small": {"t": "adj. 小的, 少量的, 小型的\nn. 小号尺码",
              "d": "adj. little in size or amount\nn. a small size of clothing",
              "p": "smɔːl"},
    "large": {"t": "adj. 大的, 大量的, 大型的\nn. 大号尺码",
              "d": "adj. big in size or amount\nn. a large size of clothing",
              "p": "lɑːdʒ"},
    "might": {"t": "aux. 可能, 也许（may 的过去式, 表推测/请求）\nn. 力量, 威力",
              "d": "aux. used to say something is possible; past form of may\nn. great strength or power",
              "p": "maɪt"},
    "must": {"t": "aux. 必须, 应当, 一定要\nn. 必须做的事, 必备之物",
             "d": "aux. used to say something is necessary or very important\nn. something that is necessary or essential",
             "p": "mʌst"},
    "mean": {"t": "v. 意思是, 指的是\nv. 打算, 想要（mean to do）\nadj. 吝啬的, 刻薄的\nn. 平均数, 中间值",
             "d": "v. to have a particular meaning; to refer to something\nv. to intend to do something\nadj. unkind; not generous with money\nn. an average value",
             "p": "miːn"},
    "old": {"t": "adj. 旧的, 老的, 年老的\nadj. …岁的（ten years old）\nn. 以前, 往昔（in days of old）",
            "d": "adj. having lived or existed for a long time; not new\nadj. of a stated age\nn. past times (in days of old)",
            "p": "əʊld"},
    "leave": {"t": "v. 离开, 出发\nv. 留下, 剩下, 遗忘\nn. 休假, 请假, 许可",
              "d": "v. to go away from a place or person\nv. to let something stay; to forget to take something\nn. time away from work; permission",
              "p": "liːv"},
    # live 词性分读：v. 读 /lɪv/（居住/活着）, adj. 读 /laɪv/（活的/直播）,
    # 与 pronunciation.dart 的 ipaVariantsFor 分读表对齐。
    "live": {"t": "v. 居住, 住在（读 /lɪv/）\nv. 活着, 生存（读 /lɪv/）\nadj. 活的, 现场直播的（读 /laɪv/）",
             "d": "v. to have your home in a place (pronounced /lɪv/)\nv. to be alive; to exist (pronounced /lɪv/)\nadj. alive; broadcast as it happens (pronounced /laɪv/)",
             "p": "lɪv; laɪv"},
    # Muslim 指人/形容词, Islam 才是宗教名；词库只有小写条,
    # 查 Muslim/Islam 经 lookup 小写化命中这两条（不新增条目）。
    "muslim": {"t": "n. 穆斯林（伊斯兰教信徒）\nadj. 伊斯兰教的, 穆斯林的",
               "d": "n. a person who follows Islam\nadj. relating to Islam or Muslims",
               "p": "ˈmʊzlɪm"},
    "islam": {"t": "n. 伊斯兰教",
              "d": "n. the religion founded by the Prophet Muhammad, based on the Quran",
              "p": "ˈɪzlɑːm"},
    # ---- 0.11.1 词义细节（自编简明义）----
    # apple 普通义只写苹果/苹果树；「家伙」是 bad apple 习语义，另列。
    "apple": {"t": "n. 苹果\nn. 苹果树",
              "d": "n. a round fruit with red, green, or yellow skin and firm white flesh\nn. the tree that grows apples",
              "p": "ˈæpl"},
    "bad apple": {"t": "n. 害群之马, 坏榜样（习语）",
                  "d": "n. a person whose bad behaviour influences others in a group (idiom)",
                  "p": "ˌbæd ˈæpl", "frq": 15000, "tag": "gk"},
    # 缩写补汉义+对应人称（例句见 examples.dart）。
    "hasn't": {"t": "aux. 没有, 还没有（has not 的缩写, 用于 he/she/it 与单数名词）",
               "d": "aux. short form of has not, used with he, she, it, or a singular noun",
               "p": "ˈhæznt"},
    "haven't": {"t": "aux. 没有, 还没有（have not 的缩写, 用于 I/you/we/they 与复数名词）",
                "d": "aux. short form of have not, used with I, you, we, they, or plural nouns",
                "p": "ˈhævnt"},
    "wouldn't": {"t": "aux. 不会, 不愿意（would not 的缩写）",
                 "d": "aux. short form of would not",
                 "p": "ˈwʊdnt"},
    "that's": {"t": "那是（that is 的缩写）\n那已经（that has 的缩写）",
               "d": "short form of that is\nshort form of that has",
               "p": "ðæts"},
    # 音标逐词校对（单一音标, 不冒充英/美区分）：
    # overdraft 首音 əj 误；simultaneously 尾部 ly 应为 li。
    # ky 标签空音标四词补确证读音：axe 同 ax、cosy 同 cozy、
    # credentials 为 credential 复数、muted 为 mute 过去分词读音。
    "overdraft": {"p": "ˈəʊvədrɑːft"},
    "simultaneously": {"p": "ˌsɪməlˈteɪniəsli"},
    "axe": {"p": "æks"},
    "cosy": {"p": "ˈkəʊzi"},
    "credentials": {"p": "krɪˈdenʃəlz"},
    "muted": {"p": "ˈmjuːtɪd"},
    # ---- 0.11.4 日常/学术直查补齐（自编精校简明义，非 ECDICT/WordNet
    # 原文；装机实测 online/internet/app/VPN/AI 等两入口漏查并误推
    # outline/interest/apt/van。中文义精校不按 CC-CEDICT 排序误给：
    # laptop=笔记本电脑（非「本本」）、sign in 首义登录（签到次义）、
    # sign up 首义注册（报名次义）。单一音标未区分英/美，不冒充双口音；
    # 无真人录音，缺音退同口音离线 TTS 并标类型。无考试标签。----
    "online": {"t": "adj. 在线的, 联网的\nadv. 在网上, 在线地",
               "d": "adj. connected to the internet; available on the internet\nadv. on the internet",
               "p": "ˈɒnlaɪn", "frq": 2100},
    "offline": {"t": "adj. 离线的, 未联网的\nadv. 离线地",
                "d": "adj. not connected to the internet\nadv. without an internet connection",
                "p": "ˈɒflaɪn", "frq": 6800},
    "internet": {"t": "n. 互联网, 因特网（常作 the Internet）",
                 "d": "n. the worldwide network of computers that people use to share information and communicate",
                 "p": "ˈɪntənet", "frq": 1900},
    "email": {"t": "n. 电子邮件\nv. 给…发电子邮件",
              "d": "n. messages sent and received by computer or phone over the internet\nv. to send a message by email",
              "p": "ˈiːmeɪl", "tag": ""},
    "smartphone": {"t": "n. 智能手机",
                   "d": "n. a mobile phone that can run apps and connect to the internet",
                   "p": "ˈsmɑːtfəʊn", "frq": 5200},
    "laptop": {"t": "n. 笔记本电脑",
               "d": "n. a small portable computer that folds shut",
               "p": "ˈlæptɒp", "frq": 4600},
    "download": {"t": "v. 下载（从网上获取文件/数据）\nn. 下载的文件, 下载量",
                 "d": "v. to copy a file or data from the internet to your device\nn. a file that has been downloaded",
                 "p": "ˌdaʊnˈləʊd", "frq": 3400},
    "upload": {"t": "v. 上传（把文件/数据传到网上）\nn. 上传的文件",
               "d": "v. to send a file or data from your device to the internet\nn. a file that has been uploaded",
               "p": "ˌʌpˈləʊd", "frq": 5900},
    "app": {"t": "n. 应用程序, 应用（手机/电脑软件, application 的简称）",
            "d": "n. a program on a phone or computer, short for application",
            "p": "æp", "frq": 2600},
    "username": {"t": "n. 用户名（登录账号用的名字）",
                 "d": "n. the name you use to log in to an account or website",
                 "p": "ˈjuːzəneɪm", "frq": 7200},
    "bluetooth": {"t": "n. 蓝牙（短距离无线传输技术, 商标 Bluetooth）",
                  "d": "n. a wireless technology for connecting nearby devices without cables",
                  "p": "ˈbluːtuːθ", "frq": 8100},
    "streaming": {"t": "n. 流媒体播放, 在线串流（边下载边播放音视频）",
                  "d": "n. playing music or video over the internet without downloading the whole file first",
                  "p": "ˈstriːmɪŋ", "frq": 7600},
    "factorial": {"t": "n. 阶乘（数学: n! = 1×2×…×n）\nadj. 阶乘的",
                  "d": "n. in mathematics, the product of all whole numbers from 1 to a given number, written n!\nadj. relating to a factorial",
                  "p": "fækˈtɔːriəl", "frq": 15000},
    "globalization": {"t": "n. 全球化（英式拼写 globalisation）",
                      "d": "n. the process by which countries and economies become more connected around the world",
                      "p": "ˌɡləʊbəlaɪˈzeɪʃən", "frq": 8900},
    "solute": {"t": "n. 溶质（溶解在溶剂中的物质）",
               "d": "n. a substance that is dissolved in a liquid to form a solution",
               "p": "ˈsɒljuːt", "frq": 16000},
    "conduction": {"t": "n. 传导（热或电通过物质传递）",
                   "d": "n. the movement of heat or electricity through a material",
                   "p": "kənˈdʌkʃən", "frq": 17000},
    "log in": {"t": "v. 登录（账号/系统, 输入用户名和密码进入）",
               "d": "v. to enter an account or computer system by typing your username and password",
               "p": "lɒɡ ɪn", "frq": 4800},
    "sign in": {"t": "v. 登录（账号/网站）\nv. 签到, 登记到场（活动/会议）",
                "d": "v. to enter an account or website with your username and password\nv. to write your name to show you have arrived",
                "p": "saɪn ɪn", "frq": 5000},
    "sign up": {"t": "v. 注册（账号）\nv. 报名参加（课程/活动）",
                "d": "v. to create an account for a service or website\nv. to join a course or activity by putting your name on a list",
                "p": "saɪn ʌp", "frq": 5100},
    "log out": {"t": "v. 退出登录, 登出（账号/系统）",
                "d": "v. to leave an account or computer system so that others cannot use it",
                "p": "lɒɡ aʊt", "frq": 6500},
    "search engine": {"t": "n. 搜索引擎（在网上查找信息的网站/工具）",
                      "d": "n. a website or program used to find information on the internet",
                      "p": "sɜːtʃ ˈendʒɪn", "frq": 6200},
    "text message": {"t": "n. 短信, 文字消息",
                     "d": "n. a short written message sent by mobile phone",
                     "p": "tekst ˈmesɪdʒ", "frq": 5700},
    "email address": {"t": "n. 电子邮箱地址",
                      "d": "n. the address used to send email to a person, such as name@example.com",
                      "p": "ˈiːmeɪl əˈdres", "frq": 6600},
    "social media": {"t": "n. 社交媒体（供用户发布内容、互动交流的网站和应用）",
                     "d": "n. websites and apps where people share content and communicate with each other",
                     "p": "ˈsəʊʃəl ˈmiːdiə", "frq": 4300},
    "QR code": {"t": "n. 二维码（可扫描的方形条码）",
                "d": "n. a square code that a phone camera can scan to open a link or get information",
                "p": "ˌkjuː ˈɑː kəʊd", "frq": 7000},
}

# 大小写缩写单独成条：全大写输入才命中，普通词/句首大写走小写条。
ABBREVIATIONS = {
    "WHO": {"t": "abbr. 世界卫生组织（World Health Organization）",
            "d": "abbr. World Health Organization, the United Nations agency for health",
            "p": "ˌdʌbljuː eɪtʃ ˈəʊ", "frq": 6000},
    "US": {"t": "abbr. 美国（the United States）",
           "d": "abbr. the United States of America",
           "p": "ˌjuː ˈes", "frq": 900},
    "IT": {"t": "abbr. 信息技术（information technology）",
           "d": "abbr. information technology, the use of computers to store and send information",
           "p": "ˌaɪ ˈtiː", "frq": 3500},

    # 0.11.4 缩写词头（大小写不敏感命中, 与 WHO/US/IT 不同:
    # url/vpn/ai 小写也是同一概念; AI 只是字典词头, 不接入任何模型）。
    "URL": {"t": "abbr. 网址, 统一资源定位符（Uniform Resource Locator）",
            "d": "abbr. the address of a page or file on the internet",
            "p": "ˌjuː ɑːr ˈel", "frq": 6400},
    "VPN": {"t": "abbr. 虚拟专用网络（virtual private network）",
            "d": "abbr. a secure private connection over the internet, often used to protect privacy or reach a work network",
            "p": "ˌviː piː ˈen", "frq": 7800},
    "AI": {"t": "abbr. 人工智能（artificial intelligence）",
           "d": "abbr. computer systems that can do tasks that usually need human intelligence, such as understanding language",
           "p": "ˌeɪ ˈaɪ", "frq": 2300},
}

# 0.11.2 来源修正：以下 46 键的考试标签全部是自编补充时写入
# （core_overrides / build_dict supplement / ABBREVIATIONS），无
# ECDICT 原始条或考纲依据；booking 的 ielts 不在覆盖表里、疑似
# ECDICT 原条带入，离线无法确证来源，一律按无依据清除。
# 不套用小写词标签（WHO/US/IT 不继承 who/us/it 的标签）。
# frq 数字保留仅供内部排序，界面不展示（见 detail_page）。
# 逐键复核记录见 docs/tag-review-0.11.2.md。
TAG_CLEAR = {
    "bad apple",
    "air conditioner",
    "am",
    "an",
    "are",
    "as soon as",
    "bases",
    "been",
    "boarding pass",
    "booking",
    "by the way",
    "cell phone",
    "check in",
    "check out",
    "credit card",
    "did",
    "does",
    "farthest",
    "good morning",
    "good night",
    "gotten",
    "had",
    "hanged",
    "has",
    "how much",
    "is",
    "IT",
    "learnt",
    "lied",
    "look after",
    "look forward to",
    "look up",
    "pick up",
    "railway station",
    "shined",
    "subway station",
    "take care",
    "take off",
    "take part in",
    "take place",
    "train station",
    "US",
    "was",
    "were",
    "WHO",
    "wi-fi",
    "wifi",
}

# 原形词形表补充（双向）：给原形条 exchange 追加缺失形式。
EXCHANGE_ADD = {
    "be": ["p:was", "p:were", "d:been"],
    "get": ["d:gotten"],
    "hang": ["p:hanged", "d:hanged"],
    "learn": ["p:learnt", "d:learnt"],
    "lie": ["p:lied", "d:lied"],
    "shine": ["p:shined", "d:shined"],
    "basis": ["s:bases"],
    "far": ["t:farthest"],
    "do": ["3:does", "p:did"],
    "have": ["3:has", "p:had", "d:had"],
}


import re as _re


def normalize_phonetic(p):
    """音标乱码规范化（有确证的编码损坏才修）：
    ^ 是 ɡ 的损坏形（god ^ɔd、telegram 'teli^ræm 逐例可证）；
    反斜杠串+冒号是 ɜː 的损坏形（bert b\\:t）；
    (?@) 是变体读音标记损坏形，无确证不冒充英/美，整段变体去掉
    只保留首读音。西里尔 ә/є、希腊 ε 同 build_dict。"""
    if not p:
        return p
    p = p.replace("ә", "ə").replace("є", "ɛ").replace("ε", "ɛ")
    p = _re.sub(r";\s*\(\?@\).*", "", p)
    p = _re.sub(r"\\+:", "ɜː", p)
    p = _re.sub(r"\\+", "ɜː", p)
    p = p.replace("^", "ɡ")
    return p.strip(" ;,")


def apply_core_overrides(entries):
    """就地覆盖/补条，返回统计。幂等：重复执行结果不变。"""
    by = {e["w"]: e for e in entries}
    stats = {"overridden": 0, "added": 0, "abbr": 0, "exchange": 0,
             "tag_cleared": 0}
    for word, fields in OVERRIDES.items():
        e = by.get(word)
        if e is None:
            e = {"w": word}
            entries.append(e)
            by[word] = e
            stats["added"] += 1
        else:
            stats["overridden"] += 1
        for k, v in fields.items():
            if v == "" and k in ("x", "tag"):
                # 显式清除："" 表示删掉已有字段（如无依据的考试标签）。
                e.pop(k, None)
            else:
                e[k] = v
    for word, fields in ABBREVIATIONS.items():
        e = by.get(word)
        if e is None:
            e = {"w": word}
            entries.append(e)
            by[word] = e
        for k, v in fields.items():
            if v == "" and k == "tag":
                e.pop("tag", None)
            else:
                e[k] = v
        stats["abbr"] += 1
    # 无依据考试标签清除（46 键，见 TAG_CLEAR 说明）。
    for word in TAG_CLEAR:
        e = by.get(word)
        if e is not None and e.pop("tag", None) is not None:
            stats["tag_cleared"] += 1
    for word, adds in EXCHANGE_ADD.items():
        e = by.get(word)
        if e is None:
            continue
        parts = [p for p in (e.get("x") or "").split("/") if p]
        for add in adds:
            if add not in parts:
                parts.append(add)
                stats["exchange"] += 1
        # 同代码多形式保留（was/were 都是 p:），但去掉重复形式
        seen, uniq = set(), []
        for p in parts:
            if p not in seen:
                seen.add(p)
                uniq.append(p)
        e["x"] = "/".join(uniq)
    for e in entries:
        if e.get("p"):
            e["p"] = normalize_phonetic(e["p"])
    entries.sort(key=lambda e: e["w"])
    return stats
