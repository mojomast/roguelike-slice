#!/usr/bin/env python3
"""Static module wiring inventory for Shotty Pew Pew 2 (INT-12 seed).

Builds a reference graph over src/ scripts and scenes plus data/ resources,
walks it from the runtime roots (main scene + autoloads) and from the
integration-tier tests, and writes docs/integration/module_inventory.json
and docs/integration/module_inventory.md.

Static only: a module marked WIRED is referenced (directly or transitively)
from the main scene or an autoload. That is an upper bound on "reached by a
player action"; dynamic loads (load_all of a data folder) are followed by
treating a folder string as a reference to everything under it.

Usage: python3 tools/integration/module_inventory.py [repo_root]
"""
import json, os, re, sys, collections

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", ".."))
EXTS = (".gd", ".tscn", ".tres", ".gdshader")
RES_RE = re.compile(r'res://([A-Za-z0-9_./-]+)')
CLASS_RE = re.compile(r'^class_name\s+([A-Za-z_][A-Za-z0-9_]*)', re.M)
WORD_RE = re.compile(r'[A-Za-z_][A-Za-z0-9_]*')
INTEGRATION_TESTS = ("tests/integration/", "tests/sim/", "tests/core/test_main_scene.gd",
                     "tests/typing/test_type_pew_mode.gd", "tests/helpers/run_sim.gd")

def rel(p): return os.path.relpath(p, ROOT).replace(os.sep, "/")

def files_under(top):
    out = []
    for d, _, fs in os.walk(os.path.join(ROOT, top)):
        if "/." in d.replace(os.sep, "/"): continue
        for f in fs:
            if f.endswith(EXTS): out.append(rel(os.path.join(d, f)))
    return sorted(out)

def strip_comments(text, ext):
    if ext != ".gd": return text
    lines = []
    for ln in text.splitlines():
        # drop full-line and trailing comments, keep strings roughly intact
        i = ln.find("#")
        if i >= 0 and ln.count('"', 0, i) % 2 == 0: ln = ln[:i]
        lines.append(ln)
    return "\n".join(lines)

src_files = files_under("src")
data_files = files_under("data")
test_files = files_under("tests")
all_files = src_files + data_files + test_files
text = {}
for f in all_files:
    with open(os.path.join(ROOT, f), encoding="utf-8", errors="replace") as h:
        text[f] = strip_comments(h.read(), os.path.splitext(f)[1])

class_of = {}
for f in src_files:
    if f.endswith(".gd"):
        m = CLASS_RE.search(text[f])
        if m: class_of[m.group(1)] = f
file_set = set(all_files)

def refs(f):
    out = set()
    t = text[f]
    for p in RES_RE.findall(t):
        p = p.rstrip("/.")
        if p in file_set: out.add(p)
        elif os.path.isdir(os.path.join(ROOT, p)):
            out.update(x for x in all_files if x.startswith(p + "/") and not x.startswith("tests/"))
    if f.endswith(".gd"):
        for w in set(WORD_RE.findall(t)):
            tgt = class_of.get(w)
            if tgt and tgt != f: out.add(tgt)
    return out

graph = {f: refs(f) for f in all_files}

def walk(starts):
    seen, q = set(), collections.deque(starts)
    while q:
        f = q.popleft()
        if f in seen: continue
        seen.add(f)
        q.extend(graph.get(f, ()))
    return seen

autoloads = []
with open(os.path.join(ROOT, "project.godot"), encoding="utf-8") as h:
    proj = h.read()
main_scene = re.search(r'run/main_scene="res://([^"]+)"', proj).group(1)
in_auto = False
for ln in proj.splitlines():
    if ln.startswith("["): in_auto = ln.strip() == "[autoload]"
    elif in_auto and "res://" in ln:
        autoloads.append(RES_RE.search(ln).group(1))
roots = [main_scene] + autoloads
runtime = walk(roots)
integ_roots = [f for f in test_files if f.startswith(INTEGRATION_TESTS)]
integ = walk(integ_roots)
unit_refs = collections.defaultdict(list)
for t in test_files:
    for r in graph[t]:
        if r.startswith("src/"): unit_refs[r].append(t)

OWNER = [("src/core/run_controller", "RunController"), ("src/core/run_state", "RunState"),
         ("src/core/game_world", "GameWorld"), ("src/core/profile", "Profile"),
         ("src/core/settings", "Settings"), ("src/core/event_bus", "EventBus"),
         ("src/core/", "core (see file)"), ("src/run/", "RunState/RunController"),
         ("src/boss/", "GameWorld (boss)"), ("src/enemies/", "GameWorld (enemies)"),
         ("src/bullets/", "GameWorld (BulletField)"), ("src/combat/", "GameWorld (combat)"),
         ("src/player/", "PlayerController"), ("src/weapons/", "PlayerController (weapons)"),
         ("src/pickups/", "GameWorld (pickups)"), ("src/upgrades/", "RunState (rules)"),
         ("src/stage/", "GameWorld (stage director)"), ("src/levels/", "LevelLibrary"),
         ("src/typing/", "TypingDirector"), ("src/ui/", "UI"), ("src/audio/", "MusicDirector/Audio"),
         ("src/vfx/", "VFX"), ("src/gpu_fx/", "VFX (GPU)"), ("src/skins/", "Skins"),
         ("src/components/", "Entity components")]
LIFE = [("src/core/profile", "profile"), ("src/core/settings", "application"), ("src/core/unlock", "profile"),
        ("src/core/run_history", "profile"), ("src/core/local_leaderboard", "profile"), ("src/core/bestiary", "profile"),
        ("src/core/event_bus", "application"), ("src/core/run_", "run"), ("src/run/", "run"),
        ("src/upgrades/", "run"), ("src/stage/", "sector"), ("src/levels/", "sector"),
        ("src/boss/", "encounter"), ("src/enemies/", "encounter"), ("src/bullets/", "sector"),
        ("src/pickups/", "sector"), ("src/vfx/", "temporary effect"), ("src/gpu_fx/", "temporary effect"),
        ("src/audio/", "application"), ("src/ui/", "application"), ("src/typing/", "sector"),
        ("src/player/", "run"), ("src/weapons/", "run"), ("src/combat/", "sector")]

def pick(table, f, default):
    for pre, v in table:
        if f.startswith(pre): return v
    return default

mods = []
for f in src_files:
    if not f.endswith(".gd"): continue
    m = CLASS_RE.search(text[f])
    mid = m.group(1) if m else os.path.splitext(os.path.basename(f))[0]
    wired = f in runtime
    ut = sorted(unit_refs.get(f, []))
    itests = sorted(t for t in integ_roots if f in graph[t])
    integ_reach = wired and f in integ
    if wired and itests: status = "INTEGRATION_VERIFIED"
    elif wired: status = "WIRED"
    elif ut: status = "UNIT_VERIFIED"
    else: status = "IMPLEMENTED"
    mods.append({
        "module_id": mid, "source_path": f,
        "runtime_owner": pick(OWNER, f, "unassigned"),
        "lifetime": pick(LIFE, f, "unknown"), "lifetime_source": "heuristic-by-folder",
        "implementation_status": status,
        "reachable_from_runtime_roots": wired,
        "integration_point": None if wired else "none (standalone)",
        "unit_tests": ut[:6], "unit_test_count": len(ut),
        "integration_tests": itests[:6],
        "reached_by_integration_test_walk": integ_reach,
        "graphically_verified": False, "playtested": False,
        "persistence": "profile" if pick(LIFE, f, "") == "profile" else ("run-snapshot?" if pick(LIFE, f, "") == "run" else "none"),
        "dependencies": sorted(x for x in graph[f] if x.startswith("src/") and x.endswith(".gd"))[:12],
        "outstanding_work": [] if wired else ["wire into a runtime owner or mark deferred"],
    })

# integration points for wired modules: the first runtime file that references them
referrers = collections.defaultdict(list)
for a, bs in graph.items():
    if a in runtime:
        for b in bs: referrers[b].append(a)
for m in mods:
    if m["reachable_from_runtime_roots"]:
        r = sorted(x for x in referrers.get(m["source_path"], []) if x.startswith("src/"))
        m["integration_point"] = r[0] if r else "root"

c = collections.Counter(m["implementation_status"] for m in mods)
summary = {
    "generated_from": "static reference analysis (tools/integration/module_inventory.py)",
    "roots": roots, "integration_test_roots": len(integ_roots),
    "total_modules": len(mods),
    "standalone": sum(1 for m in mods if not m["reachable_from_runtime_roots"]),
    "reachable_in_normal_play_static": sum(1 for m in mods if m["reachable_from_runtime_roots"]),
    "with_integration_coverage": c["INTEGRATION_VERIFIED"],
    "integration_coverage_definition": "wired AND referenced directly by an integration-tier test (lower bound)",
    "reached_by_integration_test_walk_upper_bound": sum(1 for m in mods if m["reached_by_integration_test_walk"]),
    "graphically_verified": 0, "playtested": 0,
    "by_status": dict(sorted(c.items())),
}
os.makedirs(os.path.join(ROOT, "docs/integration"), exist_ok=True)
with open(os.path.join(ROOT, "docs/integration/module_inventory.json"), "w", encoding="utf-8") as h:
    json.dump({"summary": summary, "modules": mods}, h, indent=1, sort_keys=False)
    h.write("\n")
by_dir = collections.defaultdict(lambda: collections.Counter())
for m in mods:
    d = "/".join(m["source_path"].split("/")[:2])
    by_dir[d]["total"] += 1
    by_dir[d]["standalone" if not m["reachable_from_runtime_roots"] else "wired"] += 1
lines = ["# Module wiring inventory", "",
         "Generated by tools/integration/module_inventory.py from a static reference walk.",
         "WIRED means referenced (directly or transitively) from the main scene or an autoload;",
         "it is an upper bound on what a player can reach. Nothing here has been verified in a",
         "graphical runtime or by a human playtest yet.", "",
         "| Measure | Count |", "|---|---|"]
for k in ("total_modules", "standalone", "reachable_in_normal_play_static", "with_integration_coverage", "reached_by_integration_test_walk_upper_bound", "graphically_verified", "playtested"):
    lines.append(f"| {k.replace('_', ' ')} | {summary[k]} |")
lines += ["", "| Status | Count |", "|---|---|"] + [f"| {k} | {v} |" for k, v in sorted(c.items())]
lines += ["", "## By folder", "", "| Folder | Total | Wired | Standalone |", "|---|---|---|---|"]
for d in sorted(by_dir):
    x = by_dir[d]; lines.append(f"| {d} | {x['total']} | {x['wired']} | {x['standalone']} |")
lines += ["", "## Standalone modules", "", "| Module | Path | Unit tests |", "|---|---|---|"]
for m in sorted((m for m in mods if not m["reachable_from_runtime_roots"]), key=lambda m: m["source_path"]):
    lines.append(f"| {m['module_id']} | {m['source_path']} | {m['unit_test_count']} |")
with open(os.path.join(ROOT, "docs/integration/module_inventory.md"), "w", encoding="utf-8") as h:
    h.write("\n".join(lines) + "\n")
print(json.dumps(summary, indent=1))
