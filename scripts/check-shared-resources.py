#!/usr/bin/env python3
"""Checks the shared resources used by the 5 native apps (TASK 011-B). Standard library only.

Fails (exit 1) on:
  - FR / EN key sets differ, an empty value, or different {placeholders} between FR and EN
  - a colour in shared/design-tokens/tokens.json differs from the docs/DESIGN.md colour table
  - a fixture is missing from the list every core iterates, or a stray file sits in shared/test-fixtures
  - shared/expected/sweep.txt differs from the independent reference (scripts/reference-sweep.py)
Reports (never fails, never deletes): which platforms reference each translation key literally, written to
docs/SHARED_RESOURCES.md with --write. A key not found literally may still be built dynamically (e.g. "mochi" + state).

Usage: python3 -I scripts/check-shared-resources.py [--write]
"""
import json
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PLATFORMS = {
    "macOS/iOS": ["apps/macos/Sources", "apps/ios/MetroPocketiOS"],
    "Android": ["apps/android/app/src/main", "apps/android/core/src/main"],
    "Linux": ["apps/linux/app", "apps/linux/core"],
    "Windows": ["apps/windows/src"],
}
SOURCE_EXT = (".swift", ".kt", ".c", ".h", ".cs", ".xaml")
errors = []


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        return f.read()


def sources(dirs):
    text = []
    for d in dirs:
        for base, _, files in os.walk(os.path.join(ROOT, d)):
            if "/build" in base or "/Resources/" in base + "/":
                continue
            for f in files:
                if f.endswith(SOURCE_EXT):
                    with open(os.path.join(base, f), encoding="utf-8", errors="replace") as h:
                        text.append(h.read())
    return "\n".join(text)


# 1. Translations
strings = json.loads(read("shared/translations/strings.json"))
fr, en = strings["fr"], strings["en"]
if set(fr) != set(en):
    errors.append(f"FR/EN keys differ: only FR {sorted(set(fr) - set(en))}, only EN {sorted(set(en) - set(fr))}")
ph = re.compile(r"\{[A-Za-z0-9_]+\}")
for k in sorted(set(fr) & set(en)):
    if not str(fr[k]).strip() or not str(en[k]).strip():
        errors.append(f"empty value for {k}")
    if sorted(ph.findall(str(fr[k]))) != sorted(ph.findall(str(en[k]))):
        errors.append(f"placeholders differ for {k}: {ph.findall(str(fr[k]))} vs {ph.findall(str(en[k]))}")

# 2. Colour tokens vs the approved design table
tokens = json.loads(read("shared/design-tokens/tokens.json"))["color"]
design = dict(re.findall(r"^\| (\w+) \| `(#[0-9A-Fa-f]{6})` \|", read("docs/DESIGN.md"), re.M))
for name, value in tokens.items():
    if design.get(name, "").upper() != value.upper():
        errors.append(f"colour {name}: tokens.json {value} vs DESIGN.md {design.get(name)}")
if set(design) - set(tokens):
    errors.append(f"colours in DESIGN.md but not in tokens.json: {sorted(set(design) - set(tokens))}")

# 3. Fixture set
fixtures = sorted(f[:-5] for f in os.listdir(os.path.join(ROOT, "shared/test-fixtures")) if f.endswith(".json"))
stray = sorted(f for f in os.listdir(os.path.join(ROOT, "shared/test-fixtures")) if not f.endswith(".json"))
if stray:
    errors.append(f"non-JSON files in shared/test-fixtures: {stray}")
lists = {
    "Swift": "apps/macos/Sources/MetroPocketCore/Data/MockTransitDataProvider.swift",
    "Kotlin": "apps/android/core/src/main/kotlin/io/github/jesuisj/metropocket/core/Providers.kt",
    "C": "apps/linux/core/mp_provider.c",
    "C#": "apps/windows/src/MetroPocket.Core/Providers.cs",
}
for lang, rel in lists.items():
    path = os.path.join(ROOT, rel)
    if not os.path.exists(path):
        errors.append(f"{lang} fixture list file not found: {rel}")
        continue
    body = read(rel)
    missing = [f for f in fixtures if f'"{f}"' not in body]
    if missing:
        errors.append(f"{lang} fixture list ({rel}) misses {missing}")

# 4. Sweep golden file
r = subprocess.run([sys.executable, "-I", os.path.join(ROOT, "scripts/reference-sweep.py"), "--check",
                    os.path.join(ROOT, "shared/expected/sweep.txt")], capture_output=True, text=True)
if r.returncode != 0:
    errors.append("shared/expected/sweep.txt differs from scripts/reference-sweep.py: " + r.stdout.strip()[:300])

# 5. Key usage report
src = {p: sources(d) for p, d in PLATFORMS.items()}
rows, not_found = [], []
for k in sorted(fr):
    used = [p for p, t in src.items() if re.search(r'["\']' + re.escape(k) + r'["\']', t)]
    if not used and "_" in k:   # key built from a prefix at run time, e.g. "b_" + state
        pre = k.split("_")[0] + "_"
        used = [p + "*" for p, t in src.items() if re.search(r'["\']' + re.escape(pre), t)]
    rows.append((k, used))
    if not used:
        not_found.append(k)

print(f"translations: {len(fr)} FR / {len(en)} EN keys, placeholders checked")
print(f"colour tokens: {len(tokens)} checked against docs/DESIGN.md")
print(f"fixtures: {len(fixtures)} in shared/, lists checked: {', '.join(lists)}")
for p in PLATFORMS:
    print(f"  {p}: {sum(1 for _, u in rows if p in u or p + '*' in u)} of {len(rows)} keys referenced (literally or by prefix)")
print(f"  keys not found in any platform's code: {len(not_found)} {not_found}")

if "--write" in sys.argv:
    lines = ["# 공통 리소스 사용 현황 (자동 생성)", "",
             "`python3 -I scripts/check-shared-resources.py --write`로 만든다. 손으로 고치지 않는다.", "",
             "- 번역 키가 코드에 문자열로 그대로 나오는지만 본다. 여기서 \"–\"인 키도 코드에서 조합한 이름으로 쓰일 수 있다(예: 상태 이름을 붙여 만드는 키).",
             "- 사용 여부가 확실하지 않은 키는 삭제하지 않는다.", "",
             "| 키 | FR | " + " | ".join(PLATFORMS) + " |", "|---|---|" + "---|" * len(PLATFORMS)]
    for k, used in rows:
        v = str(fr[k]).replace("|", "\\|").replace("\n", " ")
        lines.append(f"| `{k}` | {v[:40]} | " + " | ".join("✓" if p in used else ("✓(접두사)" if p + "*" in used else "–") for p in PLATFORMS) + " |")
    with open(os.path.join(ROOT, "docs/SHARED_RESOURCES.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote docs/SHARED_RESOURCES.md")

if errors:
    print("SHARED RESOURCES: FAIL")
    for e in errors:
        print("  - " + e)
    sys.exit(1)
print("SHARED RESOURCES: OK")
