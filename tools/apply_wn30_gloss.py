#!/usr/bin/env python3
"""用 Princeton WordNet 3.0 完整 gloss 修复 assets/dict.json 英英释义截断行。

素材: tools/wn30/primary-source-checks.jsonl（2693 条，基线 0.7.1+9 核对；
每行字段 word / pos / source_synset_offset / source_gloss /
old_gloss_line_sha256 / line_index_zero_based）。许可证见
tools/wn30/LICENSE-WORDNET-3.0.txt 与 docs/LICENSE-WORDNET-3.0.txt
（WordNet 3.0 Copyright 2006 by Princeton University，须保留声明）。

匹配口径（逐项全部满足才修复，任一不符保留原文并计入未匹配分类）:
  1. word 按 NFKC casefold 在词库中存在；
  2. line_index_zero_based 指向的 d 行存在；
  3. 该行 SHA-256 与 old_gloss_line_sha256 一致（旧行 digest 不同不自动应用）；
  4. 行首词性标记与 pos 一致（含形容词卫星 s；标记可带或不带句点，
     如 "n. ..." 与 "n ..." 都是 ECDICT 原始格式，修复时原样保留标记）；
  5. 行尾为省略号 …（截断行）；
  6. 去掉词性标记与省略号后的字面前缀 >= 65 字符，且是 source_gloss 的
     字面前缀（允许截断处被 rstrip 掉的尾部空白/分号/逗号差异）。

修复方式: 保留原词性标记，正文换成完整 source_gloss（原文照抄，不改写）。
其他义项、其他字段一律不动。脚本幂等: 已修复行再次运行计 already_applied，
不重复改动。

自编补义（非 WordNet，勿伪称 WN 来源）:
  - bank: 原英英只有河岸/堆/排，缺金融首义，首行补自编金融义。
  - record: 原英英只有 3 条名词义、动词义缺失（生成时 max_lines=3 截掉），
    末尾补自编动词义；名词首义的截断由 WN30 行修复。
  两条均按精确行文本判重，幂等。

管线: tools/build_dict.py 生成 entries 后、写 assets/dict.json 前调用
apply_wn30()，重新生成可复现本修复；也可单独运行本脚本就地修复现有
assets/dict.json:  python3 tools/apply_wn30_gloss.py [--dict PATH] [--jsonl PATH]
"""
import argparse, collections, hashlib, json, os, re, sys, unicodedata

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_DICT = os.path.join(ROOT, "assets", "dict.json")
DEFAULT_JSONL = os.path.join(ROOT, "tools", "wn30", "primary-source-checks.jsonl")
MIN_PREFIX = 65
POS_RE = re.compile(r"^([a-z]+)(\.?)\s+")

# 自编补义: (word, 位置 'first'|'last', 完整行文本)
SUPPLEMENTS = [
    ("bank", "first",
     "n. a financial institution where people and businesses keep money, "
     "borrow money, and use other financial services"),
    ("record", "last",
     "v. to write down or store information so that it can be used later; "
     "to capture sound or images on a device"),
]


def _key(word):
    return unicodedata.normalize("NFKC", word).casefold()


def load_rows(path=DEFAULT_JSONL):
    with open(path, encoding="utf-8") as f:
        return [json.loads(line) for line in f if line.strip()]


def count_truncated(entries):
    return sum(
        1
        for e in entries
        for line in (e.get("d") or "").split("\n")
        if line.rstrip().endswith("…")
    )


def apply_wn30(entries, rows):
    """就地修复 entries 的 d 字段，返回统计 dict。"""
    by_word = {_key(e["w"]): e for e in entries}
    stats = collections.Counter()
    seen_targets = set()
    for row in rows:
        word, pos = row["word"], row["pos"]
        idx = row["line_index_zero_based"]
        entry = by_word.get(_key(word))
        if entry is None:
            stats["unmatched:word_not_found"] += 1
            continue
        if (id(entry), idx) in seen_targets:
            stats["unmatched:duplicate_target"] += 1
            continue
        seen_targets.add((id(entry), idx))
        lines = (entry.get("d") or "").split("\n")
        if idx < 0 or idx >= len(lines) or not lines[idx]:
            stats["unmatched:line_index_out_of_range"] += 1
            continue
        line = lines[idx]
        m = POS_RE.match(line)
        if not m or m.group(1) != pos:
            stats["unmatched:pos_mismatch"] += 1
            continue
        marker = line[: m.end()]  # 如 "n. " / "n "，原样保留
        repaired = marker + row["source_gloss"]
        if line == repaired:
            stats["already_applied"] += 1
            continue
        digest = hashlib.sha256(line.encode("utf-8")).hexdigest()
        if digest != row["old_gloss_line_sha256"]:
            stats["unmatched:sha_mismatch"] += 1
            continue
        if not line.rstrip().endswith("…"):
            stats["unmatched:not_truncated"] += 1
            continue
        body = line[m.end():].rstrip()
        prefix = body[:-1].rstrip(" ;,")  # 去省略号与截断处尾随标点
        if len(prefix) < MIN_PREFIX:
            stats["unmatched:prefix_too_short"] += 1
            continue
        if not row["source_gloss"].startswith(prefix):
            stats["unmatched:prefix_mismatch"] += 1
            continue
        lines[idx] = repaired
        entry["d"] = "\n".join(lines)
        stats["repaired"] += 1

    # 自编补义（bank 金融首义 / record 动词义），精确行判重、幂等。
    for word, where, text in SUPPLEMENTS:
        entry = by_word.get(_key(word))
        if entry is None:
            stats[f"supplement_missing_word:{word}"] += 1
            continue
        lines = (entry.get("d") or "").split("\n") if entry.get("d") else []
        if text in lines:
            stats[f"supplement_already_present:{word}"] += 1
            continue
        if where == "first":
            lines.insert(0, text)
        else:
            lines.append(text)
        entry["d"] = "\n".join(lines)
        stats[f"supplement_added:{word}"] += 1

    stats["rows_total"] = len(rows)
    stats["remaining_truncated"] = count_truncated(entries)
    return dict(stats)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dict", default=DEFAULT_DICT)
    ap.add_argument("--jsonl", default=DEFAULT_JSONL)
    args = ap.parse_args()
    with open(args.dict, encoding="utf-8") as f:
        entries = json.load(f)
    before = count_truncated(entries)
    stats = apply_wn30(entries, load_rows(args.jsonl))
    with open(args.dict, "w", encoding="utf-8") as f:
        json.dump(entries, f, ensure_ascii=False, separators=(",", ":"))
    print(f"截断行: 修复前 {before} -> 修复后 {stats['remaining_truncated']}")
    for k in sorted(stats):
        print(f"  {k}: {stats[k]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
