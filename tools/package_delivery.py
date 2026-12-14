#!/usr/bin/env python3
"""组装 0.12.0 完整交付包目录并压缩。
结构：apk/ source/ dictionary/ screenshots/ recordings/ tests/ docs/ acceptance/
不含签名私钥、API 密钥、key.properties、signing/。
用法：python3 tools/package_delivery.py [apk路径]
"""
import hashlib
import pathlib
import shutil
import subprocess
import sys
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "dist" / "lexisle-v0120-delivery"
ZIP = ROOT / "dist" / "lexisle-v0120-delivery.zip"

EXCLUDE_DIRS = {
    ".git", "build", ".dart_tool", "signing", "dist", "screenshots",
    ".gradle", "__pycache__",
}
EXCLUDE_FILES = {"key.properties", "local.properties"}
EXCLUDE_SUFFIX = {".jks", ".keystore", ".iml"}


def sha256(path: pathlib.Path) -> str:
    h = hashlib.sha256()
    h.update(path.read_bytes())
    return h.hexdigest()


def copy_source(dst: pathlib.Path) -> int:
    count = 0
    for src in ROOT.rglob("*"):
        rel = src.relative_to(ROOT)
        if any(part in EXCLUDE_DIRS for part in rel.parts):
            continue
        if src.is_dir():
            continue
        if src.name in EXCLUDE_FILES or src.suffix in EXCLUDE_SUFFIX:
            continue
        if "jniLibs" in rel.parts and src.suffix == ".so":
            pass  # 临时 libdartjni.so 随源码并在 docs 说明来源
        target = dst / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src, target)
        count += 1
    return count


def main() -> None:
    apk = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "dist/Lexisle.apk"
    if OUT.exists():
        shutil.rmtree(OUT)
    for sub in ["apk", "source", "dictionary", "screenshots",
                "recordings", "tests", "docs", "acceptance"]:
        (OUT / sub).mkdir(parents=True)

    # apk/
    shutil.copy2(apk, OUT / "apk/Lexisle.apk")
    (OUT / "apk/SHA256.txt").write_text(
        f"{sha256(apk)}  Lexisle.apk\n"
        "versionName 0.12.0 / versionCode 19 / arm64-v8a\n"
        "签名证书 SHA-256 指纹："
        "21b018afdd88354172cfde2047ce9d084ee24cf9ef24aa6c2801f7712b7e8ff3\n"
        "包名 com.qinghan.clean_dictionary（可覆盖升级旧版，保留生词/历史）\n",
        encoding="utf-8",
    )

    # source/（无密钥）
    n = copy_source(OUT / "source")

    # dictionary/
    for name in ["coverage-0.8.0.md", "CC-CEDICT-ATTRIBUTION.txt",
                 "LICENSE-WORDNET-3.0.txt", "direct-entries-0.11.4.md"]:
        src = ROOT / "docs" / name
        if src.exists():
            shutil.copy2(src, OUT / "dictionary" / name)
    exp = ROOT / "docs/expansion-research-0.12.0.md"
    if exp.exists():
        shutil.copy2(exp, OUT / "dictionary/expansion-research.md")

    # screenshots/（本轮相关 + 全量 golden）
    shots = 0
    for png in sorted((ROOT / "screenshots").glob("*.png")):
        shutil.copy2(png, OUT / "screenshots" / png.name)
        shots += 1

    # recordings/ 无真机如实说明
    (OUT / "recordings/README.txt").write_text(
        "未验证：本轮无已授权 Android 真机/模拟器（云端无 KVM、arm64 包），"
        "无真机交互录像。宿主 golden 截图见 screenshots/，与真机验收明确区分。\n",
        encoding="utf-8",
    )

    # tests/ 代码 + 日志
    for t in sorted((ROOT / "test").glob("*.dart")):
        shutil.copy2(t, OUT / "tests" / t.name)
    for log_name, src in [("full-test.log", "/tmp/fulltest.log"),
                          ("analyze.log", "/tmp/analyze.log")]:
        p = pathlib.Path(src)
        if p.exists():
            shutil.copy2(p, OUT / "tests" / log_name)

    # docs/
    for name in ["changelog-0.12.0.md", "core-words-0.10.0.md",
                 "tag-review-0.11.2.md"]:
        src = ROOT / "docs" / name
        if src.exists():
            shutil.copy2(src, OUT / "docs" / name)
    shutil.copy2(ROOT / "README.md", OUT / "docs/README.md")
    (OUT / "docs/build-guide.md").write_text(
        "# 构建指南\n\n"
        "- Flutter 3.50.3 / Dart SDK >=3.10，`flutter pub get` 后 "
        "`flutter analyze && flutter test`。\n"
        "- Android：`flutter build apk --release --target-platform android-arm64`，"
        "签名读 `android/key.properties`（不在交付包内，交接方自备固定签名）。\n"
        "- 本机离线构建链：`~/workspace/tools/mirror/run-once.sh`"
        "（离线 Gradle 缓存 + 本地 Maven 镜像，禁用 CMake 任务并复用"
        "旧包同版 libdartjni.so，来源与指纹见 README；有 CMake/Ninja "
        "环境构建前移除 android/app/src/main/jniLibs 下临时库）。\n"
        "- 词库生成：`tools/build_dict.py`、`tools/build_cedict.py`"
        "（CC-CEDICT 原包需自备，署名见 dictionary/）。\n",
        encoding="utf-8",
    )

    # acceptance/
    acc = ROOT / "docs/acceptance-0.12.0.md"
    if acc.exists():
        shutil.copy2(acc, OUT / "acceptance/acceptance-report.md")

    if ZIP.exists():
        ZIP.unlink()
    with zipfile.ZipFile(ZIP, "w", zipfile.ZIP_DEFLATED) as z:
        for f in sorted(OUT.rglob("*")):
            if f.is_file():
                z.write(f, f.relative_to(OUT.parent))
    print(f"source files={n} screenshots={shots}")
    print(f"zip={ZIP} bytes={ZIP.stat().st_size} sha256={sha256(ZIP)}")


if __name__ == "__main__":
    main()
