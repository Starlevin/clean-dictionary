#!/usr/bin/env python3
"""把 core_overrides 自编核心义覆盖应用到现有 assets/dict.json（幂等）。

管线 build_dict.py 生成时也会自动调用同一函数；本脚本用于无 ECDICT
原始 CSV 缓存时直接修现有词库。用法: python3 tools/apply_core_overrides.py
"""
import json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from core_overrides import apply_core_overrides

path = os.path.join(ROOT, "assets", "dict.json")
entries = json.load(open(path, encoding="utf-8"))
before = len(entries)
stats = apply_core_overrides(entries)
with open(path, "w", encoding="utf-8") as f:
    json.dump(entries, f, ensure_ascii=False, separators=(",", ":"))
print(f"词条 {before} -> {len(entries)}，覆盖统计 {stats}")
for w in ["who", "WHO", "us", "US", "does", "were", "bases", "wi-fi", "booking"]:
    print(w, "=>", next((e for e in entries if e["w"] == w), None))
