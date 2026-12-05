#!/usr/bin/env python3
"""Fight reload bench - a fight survives a reload of the game in the dojo
(issue #385).

Starts src/Game.qml in Clayground's live loader, the way the dojo does,
with time paused, and for each of the scenarios watchduel and boss:

1. reloads fresh into the scenario (rearmed, as the dojo's reloads keep
   it), steps STEPS frames of exactly 1/60 s, gives the knight GOLD gold
   and takes HP from an enemy (in the boss room it strikes the Warden into
   its phase 2, which brings its adds), steps again, and reads the fight:
   the dungeon and the room, the knight's place, HP and gold, every
   living enemy's name, kind, place and HP, and the next attack rolls. It
   then goes on to the next dungeon (through the camp) and reads it. That
   is the run without a reload.
2. plays the same again from a fresh reload, reads the same fight (it has
   to be the same, or the comparison below means nothing), then reloads
   as a save of the code does and reads the fight again: it has to be the
   one before the reload, and the attack rolls the ones before it. Then it
   goes on to the next dungeon: it has to be the one of the run without a
   reload.
3. reloads fresh once more: the scenario starts from its beginning, as
   read right after the first fresh reload.

Prints one PASS or FAIL line per check and exits with the number of
failures. The loader is found as the fight bench finds it.

Usage:
  run_fightreload.py [--loader <clayliveloader>] [--only watchduel|boss]
"""

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "fightbench"))
from run_fightbench import REPO, Inspect, find_loader  # noqa: E402

SCENARIOS = ["watchduel", "boss"]
STEPS = 150
MORE_STEPS = 60
GOLD = 37
PLACE_TOLERANCE = 0.01

# The fight as the game has it now, as JSON
FIGHT = """(function() {
    let grid = world.grid.map(r => r.join("")).join("/")
    return JSON.stringify({
        level: levelIndex, type: levelType, seed: masterSeed, levelSeed: levelSeedNow(),
        fightRoom: fightRoomActive, grid: grid,
        knight: player ? { x: player.xWu, y: player.yWu, hp: player.hp, gold: player.gold } : null,
        enemies: enemies.filter(e => e && e.destroyed === false).map(e => ({
            name: e.objectName, type: e.enemyType, tier: e.tier, lead: e.lead,
            x: e.xWu, y: e.yWu, hp: e.hp, phase: e.phase })),
        boss: { stage: bossFight.stage, adds: bossFight.addsCalled },
        rollsAt: _attackRng ? _attackRng.position() : null,
        rolls: (function() {
            let r = createRng(_attackRng ? _attackRng.position() : (levelSeedNow() ^ 0x6372))
            return [r(), r(), r(), r(), r()]
        })(),
        damageTaken: fightRecord.damageTaken
    })
})()"""

# The next dungeon, reached through the camp as the exits reach it; the
# dungeon master's panel, kept switched on on some machines, stays shut
NEXT = """(function() {
    fightRoomActive = false
    dungeonMaster = false
    resetDungeon()
    resetDungeon()
    let grid = world.grid.map(r => r.join("")).join("/")
    return JSON.stringify({
        level: levelIndex, type: levelType, levelSeed: levelSeedNow(), pos: dangerPosition,
        next: nextPosition, grid: grid,
        enemies: enemies.filter(e => e && e.destroyed === false).map(e => [e.enemyType, e.tier, e.xWu, e.yWu, e.hp])
    })
})()"""

# What changes in the fight between the two stretches of steps; ROLLS
# attack rolls drawn as the enemies draw them, so the level's generator
# stands past its start
ROLLS = 3
CHANGE = {
    "watchduel": f"""(function() {{
        for (let i = 0; i < {ROLLS}; i++) rollAttack()
        player.gold = {GOLD}
        let e = enemies.filter(e => e && e.destroyed === false && !e.lead)[0]
        if (e) e.hp = e.hp - 9
        return true
    }})()""",
    "boss": f"""(function() {{
        for (let i = 0; i < {ROLLS}; i++) rollAttack()
        player.gold = {GOLD}
        let w = enemies.find(e => e && e.destroyed === false && e.boss)
        if (!w) return false
        w.hp = Math.round(w.maxHp * Balance.boss.phaseAt) + 5
        w.takeDamage(200, player.xWu, player.yWu, false, false)
        return w.phase === 2
    }})()""",
}


def digest(text):
    return hashlib.sha1(text.encode()).hexdigest()[:12]


class Bench:
    def __init__(self, loader, tmp):
        sandbox_dir = os.path.join(tmp, "src")
        env = dict(os.environ)
        env.setdefault("QT_QPA_PLATFORM", "offscreen")
        env.setdefault("QML_XHR_ALLOW_FILE_READ", "1")
        env["CLAY_SOUND_MUTE"] = "1"
        env["QT_DISABLE_SHADER_DISK_CACHE"] = "1"
        self.log = open(os.path.join(tmp, "loader.log"), "w")
        self.proc = subprocess.Popen(
            [loader, "--sbx", os.path.join(sandbox_dir, "Game.qml"), "--instance", "fightreload"],
            cwd=os.path.dirname(loader), env=env, stdout=self.log, stderr=subprocess.STDOUT)
        self.ins = Inspect(sandbox_dir, "fightreload")

    def stop(self):
        self.proc.terminate()
        try:
            self.proc.wait(5)
        except subprocess.TimeoutExpired:
            self.proc.kill()
            self.proc.wait()
        self.log.close()

    def reload(self, **request):
        """Reloads as asked and waits for the new scene and, unless fresh,
        for its state to come back; the loader's state afterwards"""
        before = self.ins.state().get("generation", 0)
        self.ins.request(dict({"action": "reload"}, **request))
        deadline = time.time() + 60
        while time.time() < deadline:
            st = self.ins.state()
            done = st.get("generation", 0) > before and st.get("phase") == "ready"
            if done and not request.get("fresh"):
                done = (st.get("viewRestore") in ("restored", "failed")
                        and st.get("viewRestoredGeneration") == st.get("generation"))
            if done:
                time.sleep(0.5)
                return st
            time.sleep(0.1)
        raise TimeoutError(f"no reload ({request})")

    def step(self, frames):
        resp = self.ins.request({"action": "time", "step": frames}, timeout=60)
        if resp.get("error"):
            raise RuntimeError(resp["error"])

    def fight(self):
        return json.loads(self.ins.eval1(FIGHT) or "null")

    def play(self, scenario):
        """A fresh reload into the scenario, the steps and the change: the
        fight at its start and after them"""
        self.reload(scenario=scenario, rearm=True, fresh=True)
        start = self.fight()
        self.step(STEPS)
        changed = self.ins.eval1(CHANGE[scenario])
        self.step(MORE_STEPS)
        return start, self.fight(), changed

    def next_dungeon(self):
        return json.loads(self.ins.eval1(NEXT) or "null")


def same_place(a, b):
    return abs(a["x"] - b["x"]) <= PLACE_TOLERANCE and abs(a["y"] - b["y"]) <= PLACE_TOLERANCE


def compare_fights(before, after):
    """What differs between two readings of a fight, [] for nothing"""
    out = []
    for k in ("level", "type", "seed", "levelSeed", "fightRoom"):
        if before[k] != after[k]:
            out.append(f"{k} {before[k]} -> {after[k]}")
    if before["grid"] != after["grid"]:
        out.append(f"grid {digest(before['grid'])} -> {digest(after['grid'])}")
    kb, ka = before["knight"], after["knight"]
    if not ka:
        out.append("no knight")
    else:
        if not same_place(kb, ka):
            out.append(f"knight at ({kb['x']:.3f}, {kb['y']:.3f}) -> ({ka['x']:.3f}, {ka['y']:.3f})")
        for k in ("hp", "gold"):
            if kb[k] != ka[k]:
                out.append(f"knight {k} {kb[k]} -> {ka[k]}")
    eb = {e["name"]: e for e in before["enemies"]}
    ea = {e["name"]: e for e in after["enemies"]}
    if sorted(eb) != sorted(ea):
        out.append(f"enemies {sorted(eb)} -> {sorted(ea)}")
    for name in sorted(set(eb) & set(ea)):
        b, a = eb[name], ea[name]
        for k in ("type", "tier", "lead", "hp", "phase"):
            if b[k] != a[k]:
                out.append(f"{name} {k} {b[k]} -> {a[k]}")
        if not same_place(b, a):
            out.append(f"{name} at ({b['x']:.3f}, {b['y']:.3f}) -> ({a['x']:.3f}, {a['y']:.3f})")
    for k in ("stage", "adds"):
        if before["boss"][k] != after["boss"][k]:
            out.append(f"boss {k} {before['boss'][k]} -> {after['boss'][k]}")
    if before["damageTaken"] != after["damageTaken"]:
        out.append(f"damage taken {before['damageTaken']} -> {after['damageTaken']}")
    return out


def lineup(f):
    """A fight's enemies without their names: kind, place and HP, sorted"""
    return sorted((e["type"], e["tier"], round(e["x"], 2), round(e["y"], 2), e["hp"]) for e in f["enemies"])


def summary(f):
    k = f["knight"] or {}
    return (f"level {f['level']} {'fight room' if f['fightRoom'] else f['type']}, knight at "
            f"({k.get('x', 0):.2f}, {k.get('y', 0):.2f}) HP {k.get('hp')} gold {k.get('gold')}, "
            f"{len(f['enemies'])} enemies: "
            + ", ".join(f"{e['name']} {e['type']} HP {e['hp']} at ({e['x']:.2f}, {e['y']:.2f})"
                        for e in f["enemies"]))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--loader", help="path to clayliveloader")
    ap.add_argument("--only", choices=SCENARIOS)
    args = ap.parse_args()

    loader = find_loader(args.loader)
    if not loader:
        print("FAIL no clayliveloader: pass --loader, set CLAYLIVELOADER or "
              "configure the build with -DCLAYGROUND_WITH_TOOLS=ON", file=sys.stderr)
        sys.exit(1)

    tmp = tempfile.mkdtemp(prefix="sas_fightreload_")
    skip = shutil.ignore_patterns(".clay", "__pycache__", "*.py")
    shutil.copytree(os.path.join(REPO, "src"), os.path.join(tmp, "src"), ignore=skip)
    os.symlink(os.path.join(REPO, "sound"), os.path.join(tmp, "sound"))

    failures = 0

    def check(ok, what):
        nonlocal failures
        print("[FightReload]", "PASS" if ok else "FAIL", what)
        if not ok:
            failures += 1

    bench = Bench(loader, tmp)
    try:
        if not bench.ins.wait_phase("ready"):
            print("FAIL the game did not load; logs in", tmp, file=sys.stderr)
            return finish(bench, tmp, failures + 1)
        bench.ins.request({"action": "time", "paused": True})

        for scenario in [args.only] if args.only else SCENARIOS:
            # 1. the run without a reload
            start, plain, changed = bench.play(scenario)
            check(changed is True, f"{scenario}: the fight changed between the steps ({changed})")
            print(f"[FightReload] INFO {scenario} after {STEPS + MORE_STEPS} steps: {summary(plain)}")
            plain_next = bench.next_dungeon()

            # 2. the same run with a reload in the middle of the fight
            start2, fight, _ = bench.play(scenario)
            diff = compare_fights(plain, fight)
            check(not diff, f"{scenario}: the same steps play the same fight twice"
                  + (f" ({'; '.join(diff)})" if diff else ""))
            st = bench.reload()
            check(st.get("viewRestore") == "restored",
                  f"{scenario}: the reload says the state came back (viewRestore {st.get('viewRestore')})")
            after = bench.fight()
            print(f"[FightReload] INFO {scenario} after the reload: {summary(after)}")
            diff = compare_fights(fight, after)
            check(not diff, f"{scenario}: after the reload the dungeon, the room, the knight's place, HP "
                  f"and gold, and every living enemy's kind, place and HP are the same "
                  f"({len(after['enemies'])} enemies)" + (f" ({'; '.join(diff)})" if diff else ""))
            check(fight["rollsAt"] is not None and fight["rollsAt"] == after["rollsAt"]
                  and fight["rolls"] == after["rolls"],
                  f"{scenario}: the level's attack rolls go on from where they were: its generator at "
                  f"{after['rollsAt']} (before the reload {fight['rollsAt']}), the next five "
                  f"{[round(r, 4) for r in after['rolls']]}")
            reloaded_next = bench.next_dungeon()
            same = all(plain_next[k] == reloaded_next[k]
                       for k in ("level", "levelSeed", "pos", "next", "grid", "enemies"))
            check(same and reloaded_next["type"] == "dungeon",
                  f"{scenario}: the next dungeon (level {reloaded_next['level']}, seed "
                  f"{reloaded_next['levelSeed']}, danger position {reloaded_next['pos']:.3f}, "
                  f"{len(reloaded_next['enemies'])} enemies, grid {digest(reloaded_next['grid'])}) is the "
                  f"one of the run without a reload (seed {plain_next['levelSeed']}, position "
                  f"{plain_next['pos']:.3f}, {len(plain_next['enemies'])} enemies, grid "
                  f"{digest(plain_next['grid'])})")

            # 3. fresh: the scenario from its beginning
            bench.reload(fresh=True)
            fresh = bench.fight()
            same = (fresh["level"] == start["level"] and fresh["fightRoom"] == start["fightRoom"]
                    and fresh["grid"] == start["grid"] and same_place(fresh["knight"], start["knight"])
                    and fresh["knight"]["hp"] == start["knight"]["hp"]
                    and fresh["knight"]["gold"] == start["knight"]["gold"]
                    and lineup(fresh) == lineup(start))
            check(same, f"{scenario}: a fresh reload starts the scenario from its beginning "
                  f"(knight HP {fresh['knight']['hp']} gold {fresh['knight']['gold']}, "
                  f"{len(fresh['enemies'])} enemies at their spawn with full HP)")
    except (TimeoutError, RuntimeError) as e:
        print("FAIL", e, "- logs in", tmp, file=sys.stderr)
        failures += 1
    return finish(bench, tmp, failures)


def finish(bench, tmp, failures):
    bench.stop()
    if failures == 0:
        shutil.rmtree(tmp, ignore_errors=True)
    else:
        print("[FightReload] logs in", tmp)
    print(f"[FightReload] {failures} failed")
    sys.exit(failures)


if __name__ == "__main__":
    main()
