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
                e["p"] = r["phonetic"].strip()
            definition = clean_definition(r["definition"] or "")
            if definition:
                e["d"] = definition
            if r["exchange"]:
                e["x"] = r["exchange"].strip()
            if tag:
                e["tag"] = tag
            rank = frq or bnc
            if rank:
                e["frq"] = rank
            entries.append(e)

    entries.sort(key=lambda e: e["w"])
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
