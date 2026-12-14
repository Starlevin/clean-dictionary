#!/usr/bin/env python3
"""从 ECDICT 生成精简离线英汉词库 assets/dict.json。

数据源: ECDICT (https://github.com/skywind3000/ecdict), MIT License.
用法: python3 tools/build_dict.py [--csv /path/to/ecdict.csv]
不带参数时自动下载 ecdict.csv 到 tools/.cache/。
"""
import argparse, csv, json, os, re, sys, urllib.request

csv.field_size_limit(10 ** 7)
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
URL = "https://raw.githubusercontent.com/skywind3000/ecdict/master/ecdict.csv"

# 释义里常见的冗余标记,清洗时去掉这些行/前缀
DROP_LINE = re.compile(r"^\[(网络|医|化|物|生|经|法|计|军|建|机|电|地|植|动|语|心|哲|宗|史|天|矿|船|空|铁|纺|印|摄|音|美|体|农|林|渔|牧|商|贸|财|税|保|证|股|期|汇|银|保)\]")
POS_RE = re.compile(r"^(n|v|vt|vi|adj|adv|prep|conj|pron|art|num|int|aux|abbr|pl|a|ad)\.\s*")
# 词性规范化: a./ad. 是旧式写法
POS_NORM = {"a": "adj", "ad": "adv"}


def clean_lines(text, max_lines=4, max_len=90):
    """把 ECDICT 的字面 \\n 分隔释义清洗成行列表。"""
    if not text:
        return []
    out = []
    for raw in text.replace("\\n", "\n").split("\n"):
        line = raw.strip()
        if not line or DROP_LINE.match(line):
            continue
        line = re.sub(r"\[[^\]]{1,6}\]", "", line).strip()  # 去 [网络] 之类残留
        line = line.replace("；", ";").replace("，", ",").replace("：", ":")
        line = re.sub(r"\s+", " ", line).strip(" ;,")
        if not line:
            continue
        if len(line) > max_len:
            line = line[:max_len].rstrip(" ;,") + "…"
        if line not in out:
            out.append(line)
        if len(out) >= max_lines:
            break
    return out


def clean_translation(text):
    """中文释义:按词性分行,同词性合并,义项去重并截断。"""
    groups = []  # [(pos, [senses])]
    for line in clean_lines(text, max_lines=6, max_len=140):
        m = POS_RE.match(line)
        pos = POS_NORM.get(m.group(1), m.group(1)) if m else ""
        body = line[m.end():] if m else line
        senses = [s.strip() for s in re.split(r"[,;、]", body) if s.strip()]
        # 去掉过长/带括号补充的生僻义,保留前几个常用义
        senses = [s for s in senses if len(s) <= 18][:6]
        if not senses:
            continue
        for g in groups:
            if g[0] == pos:
                for s in senses:
                    if s not in g[1] and len(g[1]) < 8:
                        g[1].append(s)
                break
        else:
            groups.append((pos, senses))
    return "\n".join((f"{p}. " if p else "") + ", ".join(s) for p, s in groups[:4])


def clean_definition(text):
    lines = clean_lines(text, max_lines=3, max_len=110)
    return "\n".join(lines)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--csv", default=None, help="已有 ecdict.csv 路径")
    args = ap.parse_args()
    path = args.csv
    if not path:
        cache = os.path.join(ROOT, "tools", ".cache")
        os.makedirs(cache, exist_ok=True)
        path = os.path.join(cache, "ecdict.csv")
        if not os.path.exists(path):
            print(f"下载 {URL} ...")
            urllib.request.urlretrieve(URL, path)

    entries = []
    seen = set()
    with open(path, encoding="utf-8") as f:
        for r in csv.DictReader(f):
            word = (r["word"] or "").strip()
            low = word.lower()
            if not word or low in seen:
                continue
            if not re.fullmatch(r"[A-Za-z][A-Za-z\-' ]*", word):
                continue
            tag = (r["tag"] or "").strip()
            frq = int(r["frq"] or 0)
            bnc = int(r["bnc"] or 0)
            collins = int(r["collins"] or 0)
            # 筛选:考试词 / 柯林斯星级 / 高频词
            if not (tag or collins > 0 or 0 < frq <= 20000 or 0 < bnc <= 20000):
                continue
            translation = clean_translation(r["translation"] or "")
            if not translation:
                continue
            seen.add(low)
            e = {"w": low, "t": translation}
            if r["phonetic"]:
                # 音标规范化: ECDICT 用西里尔 ә(U+04D9)/є(U+0454) 与希腊
                # ε 冒充 IPA,统一为 ə(U+0259)/ɛ(U+025B)。
                # ^ = ɡ、反斜杠串 = ɜː、(?@) 变体标记整段去掉，
                # 见 core_overrides.normalize_phonetic（生成后亦会再跑）。
                sys.path.insert(0, os.path.join(ROOT, "tools"))
                from core_overrides import normalize_phonetic
                e["p"] = normalize_phonetic(r["phonetic"].strip())
            definition = clean_definition(r["definition"] or "")
            if definition:
                e["d"] = definition
            if r["exchange"]:
                x = r["exchange"].strip()
                # 已知数据错误修正: 排除错误词形(复数/比较级误造与
                # bathing 原形误写 bthe); bathing 原形改回 bathe。
                bad = {"childrens", "feets", "mader", "gones", "bthe"}
                parts = []
                for part in x.split("/"):
                    form = part.split(":", 1)[-1]
                    if form in bad:
                        if word.lower() == "bathing" and part.startswith("0:"):
                            parts.append("0:bathe")
                        continue
                    parts.append(part)
                x = "/".join(parts)
                if x:
                    e["x"] = x
            if tag:
                e["tag"] = tag
            rank = frq or bnc
            if rank:
                e["frq"] = rank
            entries.append(e)

    # 短语补充条目(手写原创释义,ECDICT 筛选后缺失的高频短语动词)。
    # 自编补充不写考试标签(无考纲依据,0.11.2 清除,见 core_overrides TAG_CLEAR)。
    supplement = [
        {"w": "look up", "t": "vt. 查阅, 查找\nvi. 抬头看, 好转", "p": "luk ʌp",
         "d": "v. to search for information in a dictionary or reference book\nv. to improve (of a situation)"},
        {"w": "take off", "t": "vi. 起飞, 脱下, 匆匆离开\nvt. 脱下, 拿掉, 模仿", "p": "teik ɒf",
         "d": "v. to leave the ground and begin to fly\nv. to remove clothing\nv. to become successful or popular"},
        # 日常短语补条(自编释义,ECDICT 筛选后缺失)。
        {"w": "train station", "t": "n. 火车站", "p": "treɪn ˈsteɪʃən",
         "d": "n. a place where trains stop for passengers to get on and off", "frq": 3200},
        {"w": "railway station", "t": "n. 火车站, 铁路车站", "p": "ˈreɪlweɪ ˈsteɪʃən",
         "d": "n. a station where trains stop for passengers (British English)", "frq": 5200},
        {"w": "subway station", "t": "n. 地铁站", "p": "ˈsʌbweɪ ˈsteɪʃən",
         "d": "n. a station on an underground railway system", "frq": 6100},
        {"w": "cell phone", "t": "n. 手机, 移动电话", "p": "ˈsel fəʊn",
         "d": "n. a mobile phone that works by radio signals", "frq": 2800},
        {"w": "good morning", "t": "int. 早上好, 上午好", "p": "ˌɡʊd ˈmɔːnɪŋ",
         "d": "int. a greeting used in the morning", "frq": 2400},
    ]
    have = {e["w"] for e in entries}
    entries.extend(e for e in supplement if e["w"] not in have)
    entries.sort(key=lambda e: e["w"])
    # WN30 英英截断修复 + bank/record 自编补义（见 tools/apply_wn30_gloss.py
    # 与 tools/wn30/ 许可证）。clean_definition 的 110 字截断会产生省略号行，
    # 修复必须在每次生成后自动重跑，否则重新生成会覆盖已修复的 dict.json。
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    from apply_wn30_gloss import apply_wn30, load_rows
    print("WN30 修复:", apply_wn30(entries, load_rows()))
    # 高频核心词自编简明义覆盖（who/us/it 等功能词常用义优先，
    # 大小写缩写 WHO/US/IT 分条；见 tools/core_overrides.py）。
    # 必须在 WN30 之后跑，覆盖表优先且不伪称 WordNet。
    from core_overrides import apply_core_overrides
    print("核心义覆盖:", apply_core_overrides(entries))
    out = os.path.join(ROOT, "assets", "dict.json")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", encoding="utf-8") as f:
        json.dump(entries, f, ensure_ascii=False, separators=(",", ":"))
    size = os.path.getsize(out)
    print(f"词条 {len(entries)} 条 -> {out} ({size/1024/1024:.2f} MB)")
    for w in ["abandon", "perceive", "give", "child", "serendipity"]:
        hit = next((e for e in entries if e["w"] == w), None)
        print(w, "=>", hit)


if __name__ == "__main__":
    sys.exit(main())
