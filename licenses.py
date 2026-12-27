#!/usr/bin/env python3
"""Writes THIRD_PARTY_LICENSES.txt from the crates linked into the engine. Rerun when engine/Cargo.lock changes."""
import json, pathlib, subprocess, sys

root = pathlib.Path(__file__).parent
meta = json.loads(subprocess.check_output(
    ["cargo", "metadata", "--format-version", "1", "--locked", "--filter-platform", "aarch64-apple-darwin"], cwd=root / "engine"))
nodes = {n["id"]: n for n in meta["resolve"]["nodes"]}
seen, todo = set(), [meta["resolve"]["root"]]
while todo:  # normal dependencies only: build and test tools don't end up in the app
    i = todo.pop()
    if i in seen:
        continue
    seen.add(i)
    todo += [d["pkg"] for d in nodes[i]["deps"] if any(k["kind"] is None for k in d["dep_kinds"])]

out = ["OpenCorrect includes the open source packages below.\n"]
missing = []
for p in sorted((p for p in meta["packages"] if p["id"] in seen and p["name"] != "slipcore"), key=lambda p: p["name"]):
    folder = pathlib.Path(p["manifest_path"]).parent
    files = sorted(f for f in folder.iterdir() if f.is_file() and f.name.upper().startswith(("LICENSE", "LICENCE", "COPYING", "NOTICE", "UNLICENSE")))
    out.append("=" * 78 + f"\n{p['name']} {p['version']}  ({p['license']})\n{p['repository'] or ''}")
    if p["name"] == "harper-core":
        out.append("Modified for OpenCorrect: see engine/PATCHES.md in the OpenCorrect source.")
    if not files:
        missing.append(f"{p['name']} ({p['license']})")
    out += [f.read_text(errors="replace").strip() for f in files]
(root / "THIRD_PARTY_LICENSES.txt").write_text("\n\n".join(out) + "\n")
print(len(seen) - 1, "packages")
if missing:
    print("no license file shipped by:", ", ".join(missing), file=sys.stderr)
