#!/usr/bin/env python3
"""Machine Island headless test runner.

Copies the project to a scratch folder, adds a test-only overlay there (never in
the real project), runs one suite as several Godot processes (singleplayer, host,
client, late joiner) over direct ENet instead of the NodeTunnel relay, and
prints PASS / FAIL lines.

    python tools/test/run.py knock --godot /path/to/godot
    python tools/test/run.py death
    python tools/test/run.py stamina
    python tools/test/run.py swim
    python tools/test/run.py block
    python tools/test/run.py items
    python tools/test/run.py inventory
    python tools/test/run.py daynight
    python tools/test/run.py food
    python tools/test/run.py loot
    python tools/test/run.py harvest
    python tools/test/run.py forage
    python tools/test/run.py seed
    python tools/test/run.py chat
    python tools/test/run.py raft
    python tools/test/run.py shots          # knocked screenshots, needs a renderer
    python tools/test/run.py preview --anims fall/lying,crawling/crawl
    python tools/test/run.py sync           # only refresh the scratch copy

See tools/README.md for details. Python 3.9+, standard library only.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
MANIFEST = ".sync_manifest.json"
TEST_FOLDER = "_test"          # inside the scratch copy
SKIP_DIRS = {".git", ".godot", "tools", TEST_FOLDER, "__pycache__"}
RESCAN_EXT = {".gd", ".tscn", ".tres", ".res", ".import", ".gdshader", ".shader",
              ".glb", ".gltf", ".fbx", ".png", ".jpg", ".wav", ".ogg", ".mp3"}
NOISE = ("relay", "NodeTunnel", "nodetunnel error", "Supplied", "leaked", "still in use",
         "Pages in use", "ObjectDB", "status < 0", "multiplayer instance isn't",
         "Unable to send packet on channel")     # ENet only: a kicked peer is closing
CHECK = re.compile(r"^\[(\w+)\]\s+(?:[\d.]+\s+)?(PASS|FAIL) (.*)")
ERROR = re.compile(r"^(ERROR|SCRIPT ERROR|USER ERROR)")

# Roles: (role, start delay in s, timeout in s). A role with a trigger starts
# when the host log contains that text (a late joiner needs the host to be ready).
SUITES = {
    "knock": dict(
        script="knock.gd", headless=True,
        roles=[("sp", 0, 40), ("host", 0, 150), ("client", 6, 145)],
        late=("late", "late joiner window", 25),
    ),
    "death": dict(
        script="death.gd", headless=True,
        roles=[("sp", 0, 90), ("host", 0, 90), ("client", 6, 85)],
        late=("late", "server has 36 items", 25),
        report_only={"client", "late"},     # these print state for the host's checks, no PASS lines
    ),
    "stamina": dict(
        script="stamina.gd", headless=True,
        roles=[("sp", 0, 90), ("host", 0, 90), ("client", 6, 80)],
        late=None,
    ),
    "stamina-shots": dict(
        script="stamina.gd", headless=False,
        roles=[("shot", 0, 200)],
        late=None, report_only={"shot"},
    ),
    "swim": dict(
        script="swim.gd", headless=True,
        roles=[("sp", 0, 160), ("host", 0, 100), ("client", 6, 95)],
        late=None,
    ),
    "swim-shots": dict(
        script="swim.gd", headless=False,
        roles=[("shot", 0, 280)],
        late=None, report_only={"shot"},
    ),
    "items": dict(
        script="items.gd", headless=True, extra=["relay_sim.gd"],
        roles=[("sp", 0, 60), ("host", 0, 110), ("client", 6, 100)],
        late=("late", "late joiner window", 30),
    ),
    "inventory": dict(
        script="inventory.gd", headless=True, extra=["relay_sim.gd"],
        roles=[("sp", 0, 90), ("host", 0, 110), ("client", 6, 100)],
        late=None, report_only={"client"},
    ),
    "inventory-shots": dict(
        script="inventory.gd", headless=False,
        roles=[("shot", 0, 200)],
        late=None, report_only={"shot"},
    ),
    "block": dict(
        script="block.gd", headless=True,
        roles=[("sp", 0, 90), ("host", 0, 90), ("client", 6, 80)],
        late=None,
    ),
    "block-shots": dict(
        script="block.gd", headless=False,
        roles=[("shot", 0, 280)],
        late=None, report_only={"shot"},
    ),
    "daynight": dict(
        script="daynight.gd", headless=True,
        roles=[("sp", 0, 60), ("host", 0, 110), ("client", 6, 100)],
        late=("late", "late joiner window", 30), report_only={"client"},
    ),
    "zombies": dict(
        script="zombies.gd", headless=True,
        roles=[("sp", 0, 200), ("host", 0, 120), ("client", 6, 110)],
        late=("late", "late joiner window", 30), report_only={"client"},
    ),
    "food": dict(
        script="food.gd", headless=True,
        roles=[("sp", 0, 200), ("host", 0, 170), ("client", 6, 160)],
        late=("late", "late joiner window", 30), report_only={"client"},
    ),
    "food-shots": dict(
        script="food.gd", headless=False,
        roles=[("shot", 0, 400)],
        late=None, report_only={"shot"},
    ),
    "raft": dict(
        script="raft.gd", headless=True, extra=["relay_sim.gd"],
        roles=[("sp", 0, 200), ("host", 0, 170), ("client", 6, 160)],
        late=("late", "late joiner window", 40), report_only={"client"},
    ),
    "raft-shots": dict(
        script="raft.gd", headless=False, extra=["relay_sim.gd"],
        roles=[("shost", 0, 280), ("client", 8, 270)],
        late=None, report_only={"shost", "client"},
    ),
    "settings": dict(
        script="settings.gd", headless=True,
        roles=[("sp", 0, 90)],
        late=None,
    ),
    "settings-shots": dict(
        script="settings.gd", headless=False,
        roles=[("shot", 0, 280)],
        late=None, report_only={"shot"},
    ),
    "seed": dict(
        script="seed.gd", spawn="found", headless=True,
        roles=[("sp", 0, 240), ("host", 0, 100), ("client", 6, 90)],
        late=("late", "late joiner window", 30), report_only={"client"},
    ),
    "seed-shots": dict(
        script="seed.gd", spawn="found", headless=False,
        roles=[("shot", 0, 400)],
        late=None, report_only={"shot"},
    ),
    "loot": dict(
        script="loot.gd", headless=True,
        roles=[("sp", 0, 90), ("host", 0, 100), ("client", 6, 90)],
        late=("late", "late joiner window", 30), report_only={"client"},
    ),
    "harvest": dict(
        script="harvest.gd", headless=True,
        roles=[("sp", 0, 60), ("host", 0, 90), ("client", 6, 80)],
        late=None, report_only={"client"},
    ),
    "forage": dict(
        script="forage.gd", headless=True,
        roles=[("sp", 0, 200), ("host", 0, 130), ("client", 6, 120)],
        late=("late", "late joiner window", 50), report_only={"client"},
    ),
    "forage-shots": dict(
        script="forage.gd", headless=False,
        roles=[("shot", 0, 500)],
        late=None, report_only={"shot"},
    ),
    "chat": dict(
        script="chat.gd", headless=True,
        roles=[("sp", 0, 60), ("host", 0, 110), ("client", 6, 100)],
        late=("late", "late joiner window", 40), report_only={"client"},
    ),
    "chat-shots": dict(
        script="chat.gd", headless=False,
        roles=[("shost", 0, 280), ("client", 8, 270)],
        late=None, report_only={"shost", "client"},
    ),
    "loot-shots": dict(
        script="loot.gd", headless=False,
        roles=[("shot", 0, 280)],
        late=None, report_only={"shot"},
    ),
    "shots": dict(
        script="knock.gd", headless=False,
        roles=[("shost", 0, 280), ("client", 8, 270)],
        late=None, report_only={"shost", "client"},
    ),
    "death-shots": dict(
        script="death.gd", headless=False,
        roles=[("shot", 0, 120)],
        late=None, report_only={"shot"},
    ),
}


def log(msg: str) -> None:
    print(msg, flush=True)


# --------------------------------------------------------------------- sync --

def _walk(root: Path, excludes: set[str]):
    for dirpath, dirnames, filenames in os.walk(root):
        rel_dir = Path(dirpath).relative_to(root)
        dirnames[:] = [d for d in dirnames
                       if d not in SKIP_DIRS and (rel_dir / d).as_posix() not in excludes]
        for name in filenames:
            yield rel_dir / name


def sync(dest: Path, excludes: set[str]) -> bool:
    """Copy changed project files into dest and patch the overlay.

    Returns True when anything that needs an editor re-scan changed."""
    dest.mkdir(parents=True, exist_ok=True)
    manifest_path = dest / MANIFEST
    old: dict[str, list] = {}
    if manifest_path.exists():
        old = json.loads(manifest_path.read_text())
    new: dict[str, list] = {}
    copied: list[Path] = []
    for rel in _walk(REPO, excludes):
        src = REPO / rel
        st = src.stat()
        key = rel.as_posix()
        new[key] = [st.st_size, int(st.st_mtime)]
        if old.get(key) != new[key] or not (dest / rel).exists():
            (dest / rel).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src, dest / rel)
            copied.append(rel)
    for key in set(old) - set(new):
        gone = dest / key
        if gone.exists():
            gone.unlink()
    manifest_path.write_text(json.dumps(new))
    if not (dest / ".godot").exists() and (REPO / ".godot").exists():
        shutil.copytree(REPO / ".godot", dest / ".godot")
    copied_keys = {p.as_posix() for p in copied}
    patch_overlay(dest, copied_keys)
    if copied:
        log(f"sync: {len(copied)} file(s) copied")
    return any(p.suffix.lower() in RESCAN_EXT for p in copied)


def patch_overlay(dest: Path, copied: set[str]) -> None:
    """Test-only edits, applied to the scratch copy right after a file is copied."""
    # 1. autoload for the test script
    if "project.godot" in copied or not _has(dest / "project.godot", "res://_test/suite.gd"):
        p = dest / "project.godot"
        lines = p.read_text().splitlines()
        out, in_auto, done = [], False, False
        for line in lines:
            if in_auto and line.startswith("[") and not done:
                while out and out[-1] == "":
                    out.pop()
                out += ['T="*res://_test/suite.gd"', ""]
                done = True
            if line.strip() == "[autoload]":
                in_auto = True
            out.append(line)
        if in_auto and not done:
            out.append('T="*res://_test/suite.gd"')
        p.write_text("\n".join(out) + "\n")
    # 2. no relay: singleplayer roles run offline, ENet roles skip the relay connect
    nh = next(dest.rglob("network_handler.gd"), None)
    if nh and not _has(nh, "T_ROLE"):
        text = nh.read_text()
        hook = ('\tif OS.get_environment("T_ROLE") in ["sp", "shot"]:\n'
                '\t\tusing_multiplayer = false\n'
                '\telif OS.get_environment("T_ROLE") != "":\n'
                '\t\treturn\n')
        text, n = re.subn(r"(func _ready\(\) -> void:\n)", r"\1" + hook.replace("\\", "\\\\"), text, count=1)
        if n == 0:
            sys.exit("overlay: NetworkHandler._ready() not found, update tools/test/run.py")
        # and never connect to the real relay when a test ends a session
        text = text.replace("func _connect_to_relay() -> void:\n", "func _connect_to_relay() -> void:\n\tif OS.get_environment(\"T_ROLE\") != \"\":\n\t\treturn\n")
        nh.write_text(text)
    # 3. the suites were written for the editor's island and its spawn point
    spawn = next(dest.rglob("spawn_point_component.gd"), None)
    if spawn and not _has(spawn, "T_SPAWN"):
        spawn.write_text(spawn.read_text().replace(
            "\t_place()\n", '\tif OS.get_environment("T_SPAWN") != "level":\n\t\t_place()\n', 1))
    rules = dest / "src" / "resources" / "game_rules.tres"
    if rules.exists() and not _has(rules, "world_seed"):
        rules.write_text(rules.read_text().rstrip() + '\nworld_seed = "0"\n')
    # 4. headless has no captured mouse: the mouse-captured gate is off in the copy only
    for name in ("revive_component.gd", "carry_component.gd", "knock_controls_component.gd", "block_component.gd",
                 "eat_component.gd", "build_component.gd", "campfire_use_component.gd"):
        for f in dest.rglob(name):
            t = f.read_text()
            if "Input.mouse_mode != Input.MOUSE_MODE_CAPTURED" in t:
                f.write_text(t.replace("Input.mouse_mode != Input.MOUSE_MODE_CAPTURED", "false"))
    for f in dest.rglob("tool_component.gd"):
        f.write_text(f.read_text().replace("Input.mouse_mode == Input.MOUSE_MODE_CAPTURED", "true"))


def _has(path: Path, needle: str) -> bool:
    return path.exists() and needle in path.read_text()


def install_suite(dest: Path, script: str) -> None:
    folder = dest / TEST_FOLDER
    folder.mkdir(exist_ok=True)
    shutil.copy2(HERE / script, folder / "suite.gd")


def rescan(godot: str, dest: Path) -> None:
    log("scanning the scratch copy with the editor (first run or changed files, can take minutes)...")
    subprocess.run([godot, "--headless", "--editor", "--quit", "--path", str(dest)],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=1800)


# ----------------------------------------------------------------- running --

def render_prefix(headless: bool) -> tuple[list[str], list[str]]:
    """(command prefix, extra godot args) for headless or rendered runs."""
    if headless:
        return [], ["--headless"]
    if sys.platform.startswith("linux") and not os.environ.get("DISPLAY"):
        xvfb = shutil.which("xvfb-run")
        if not xvfb:
            sys.exit("no display and no xvfb-run: install xvfb or run on a desktop")
        return [xvfb, "-a", "-s", "-screen 0 1280x720x24"], ["--rendering-driver", "opengl3", "--resolution", "640x360"]
    return [], ["--resolution", "640x360"]


def fast_sky(dest: Path) -> None:
    """Software GL renders the volumetric sky at about 1 fps: flat sky in the copy."""
    sky = dest / "src" / "shaders" / "sky_clouds.gdshader"
    if sky.exists():
        sky.write_text("shader_type sky;\nvoid sky() { COLOR = mix(vec3(0.75, 0.82, 0.9), "
                       "vec3(0.35, 0.55, 0.85), clamp(EYEDIR.y * 2.0, 0.0, 1.0)); }\n")


def run_suite(name: str, godot: str, dest: Path, out: Path, verbose: bool) -> int:
    suite = SUITES[name]
    install_suite(dest, suite["script"])
    for name in suite.get("extra", []):
        shutil.copy2(HERE / name, dest / TEST_FOLDER / name)
    out.mkdir(parents=True, exist_ok=True)
    prefix, extra = render_prefix(suite["headless"])
    if not suite["headless"] and prefix:
        fast_sky(dest)
    env_base = dict(os.environ, T_OUT=str(out), T_SPAWN=suite.get("spawn", "level"))

    def start(role: str, timeout: int):
        logf = out / f"{role}.log"
        proc = subprocess.Popen(prefix + [godot, *extra, "--path", str(dest)],
                                env=dict(env_base, T_ROLE=role),
                                stdout=open(logf, "w"), stderr=subprocess.STDOUT)
        return dict(role=role, proc=proc, log=logf, deadline=time.time() + timeout, killed=False)

    t0 = time.time()
    pending = [(d, r, t) for (r, d, t) in suite["roles"]]
    running: list[dict] = []
    late = suite["late"]
    late_started = late is None
    host_log = out / "host.log"
    while pending or running or not late_started:
        now = time.time()
        for item in list(pending):
            if now - t0 >= item[0]:
                running.append(start(item[1], item[2]))
                pending.remove(item)
        if not late_started and host_log.exists() and late[1] in host_log.read_text(errors="replace"):
            running.append(start(late[0], late[2]))
            late_started = True
        for r in list(running):
            if r["proc"].poll() is not None:
                running.remove(r)
            elif now > r["deadline"]:
                r["proc"].terminate()      # only processes this script started
                r["killed"] = True
                running.remove(r)
        if not late_started and not pending and not running:
            log("late joiner never started: the host did not reach its trigger line")
            break
        time.sleep(0.5)
    return report(suite, out, verbose)


def report(suite: dict, out: Path, verbose: bool) -> int:
    roles = [r[0] for r in suite["roles"]] + ([suite["late"][0]] if suite["late"] else [])
    fails = 0
    for role in roles:
        logf = out / f"{role}.log"
        text = logf.read_text(errors="replace") if logf.exists() else ""
        passed, failed, errors = 0, [], {}
        for line in text.splitlines():
            m = CHECK.match(line)
            if m:
                if m.group(2) == "PASS":
                    passed += 1
                    if verbose:
                        log(f"  [{role}] PASS {m.group(3)}")
                else:
                    failed.append(m.group(3))
                continue
            if ERROR.match(line) and not any(n in line for n in NOISE):
                errors[line[:200]] = errors.get(line[:200], 0) + 1
            elif verbose and line.startswith("["):
                log(f"  {line}")
        quiet = role in suite.get("report_only", set()) or role == "late"
        status = "ok" if not failed and not errors and (passed or quiet) else "PROBLEM"
        log(f"== {role}: {passed} passed, {len(failed)} failed, {len(errors)} error line(s)  [{status}]")
        for f in failed:
            log(f"   FAIL {f}")
        for e, n in list(errors.items())[:8]:
            log(f"   {n}x {e}")
        if not passed and not failed and not quiet:
            log(f"   no checks reported, see {logf}")
        fails += len(failed) + len(errors) + (0 if passed or quiet else 1)
    if not suite["headless"]:
        log(f"{len(list(out.glob('*.png')))} screenshot(s) in {out}")
    log(f"logs: {out}")
    return 1 if fails else 0


# ----------------------------------------------------------------- preview --

def run_preview(godot: str, dest: Path, out: Path, anims: str, view: str) -> int:
    shutil.copy2(HERE.parent / "preview" / "anim_view.gd", dest / TEST_FOLDER / "anim_view.gd")
    out.mkdir(parents=True, exist_ok=True)
    prefix, extra = render_prefix(False)
    env = dict(os.environ, T_OUT=str(out), ANIMS=anims, VIEW=view)
    cmd = prefix + [godot, *extra, "--path", str(dest), "--script", f"res://{TEST_FOLDER}/anim_view.gd"]
    proc = subprocess.run(cmd, env=env, capture_output=True, text=True, timeout=600)
    for line in (proc.stdout + proc.stderr).splitlines():
        if line.startswith(("SCRIPT", "Parse", "ANIMS")):
            log(line)
    pngs = sorted(out.glob("*_*.png"))
    log(f"{len(pngs)} frame(s) in {out}")
    try:
        from PIL import Image, ImageDraw   # optional
    except ImportError:
        log("Pillow not installed: no contact sheet (pip install pillow)")
        return 0
    names = sorted({p.name.rsplit("_", 1)[0] for p in pngs})
    w = 170
    for i in range(0, len(names), 7):
        chunk = names[i:i + 7]
        sheet = Image.new("RGB", (w * 4 + 130, w * len(chunk)), "white")
        d = ImageDraw.Draw(sheet)
        for r, n in enumerate(chunk):
            d.text((5, r * w + 80), n, fill="black")
            for c, pct in enumerate((0, 33, 66, 100)):
                f = out / f"{n}_{pct}.png"
                if f.exists():
                    sheet.paste(Image.open(f).resize((w, w)), (130 + c * w, r * w))
        sheet.save(out / f"sheet_{i // 7 + 1}.png")
    log(f"contact sheets: {out}/sheet_*.png (frames at 0, 33, 66, 100 %)")
    return 0


# -------------------------------------------------------------------- main --

def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("what", choices=[*SUITES, "preview", "sync"])
    ap.add_argument("--godot", default=os.environ.get("GODOT") or shutil.which("godot"),
                    help="Godot 4.8 binary (or set GODOT). On Windows use the console exe.")
    ap.add_argument("--dest", default=str(Path(tempfile.gettempdir()) / "machine-island-test"),
                    help="scratch copy of the project (kept between runs)")
    ap.add_argument("--out", default=None, help="logs and screenshots (default: <dest>/_out/<what>)")
    ap.add_argument("--exclude", action="append", default=[],
                    help="project folder to leave out of the copy, e.g. assets (repeatable)")
    ap.add_argument("--no-scan", action="store_true", help="skip the editor re-scan")
    ap.add_argument("-v", "--verbose", action="store_true", help="print every PASS line too")
    ap.add_argument("--anims", default="", help="preview: lib/anim list, empty means all")
    ap.add_argument("--view", default="side", choices=["side", "front", "top"], help="preview camera")
    args = ap.parse_args()
    if not args.godot:
        sys.exit("give the Godot binary with --godot or the GODOT environment variable")
    dest = Path(args.dest)
    changed = sync(dest, set(args.exclude))
    if changed and not args.no_scan:
        rescan(args.godot, dest)
    if args.what == "sync":
        log(f"scratch copy ready: {dest}")
        return 0
    out = Path(args.out) if args.out else dest.parent / (dest.name + "_out") / args.what
    if args.what == "preview":
        (dest / TEST_FOLDER).mkdir(exist_ok=True)
        return run_preview(args.godot, dest, out, args.anims, args.view)
    return run_suite(args.what, args.godot, dest, out, args.verbose)


if __name__ == "__main__":
    sys.exit(main())
