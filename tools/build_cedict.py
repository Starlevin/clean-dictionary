#!/usr/bin/env python3
"""Generate assets/cedict.tsv.gz: the COMPLETE CC-CEDICT index.

Source/license: CC-CEDICT, maintained by the CC-CEDICT community,
published by MDBG. Referenced work: CEDICT (c) 1997, 1998
Paul Andrew Denisowski. License CC BY-SA 4.0
(https://creativecommons.org/licenses/by-sa/4.0/),
from https://www.mdbg.net/chinese/dictionary?page=cc-cedict .
This is adapted data under CC BY-SA 4.0, recorded separately from
the application code. See docs/CC-CEDICT-ATTRIBUTION.txt.

All 125,571 entries are kept (no frequency subset). Homograph
entries (different readings/senses) are all kept, never overwritten
by simplified key; both simplified and traditional headwords are
indexed at load time. Adaptations vs. the original release:
classifier CL: segments are dropped from senses, senses are joined
with "; ", and the file is stored as gzip-compressed TSV
(traditional<TAB>simplified<TAB>pinyin<TAB>senses; the traditional
column is empty when identical to simplified).

Usage: python3 tools/build_cedict.py [cedict zip path]
"""
import gzip
import re
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ZIP = Path(sys.argv[1]) if len(sys.argv) > 1 else (
    Path.home() / "workspace/user/files/cedict_1_0_ts_utf-8_mdbg.zip"
)

raw = zipfile.ZipFile(ZIP).read("cedict_ts.u8").decode("utf-8")
pat = re.compile(r"^(\S+) (\S+) \[([^\]]+)\] /(.+)/$")

rows = []
for line in raw.splitlines():
    if not line or line.startswith("#"):
        continue
    m = pat.match(line)
    if not m:
        raise SystemExit(f"unparsable line: {line!r}")
    trad, simp, pinyin, defs = m.groups()
    senses = [d for d in defs.split("/") if d and not d.startswith("CL:")]
    if not senses:
        continue
    rows.append(("" if trad == simp else trad, simp, pinyin, "; ".join(senses)))

tsv = "\n".join("\t".join(r) for r in rows).encode("utf-8")
path = ROOT / "assets/cedict.tsv.gz"
path.write_bytes(gzip.compress(tsv, compresslevel=9, mtime=0))
simp_keys = {r[1] for r in rows}
trad_keys = {r[0] or r[1] for r in rows}
print(
    f"entries={len(rows)} simp_keys={len(simp_keys)} "
    f"trad_keys={len(trad_keys)} tsv_bytes={len(tsv)} "
    f"gz_bytes={path.stat().st_size}"
)
