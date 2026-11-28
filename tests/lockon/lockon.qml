// Lock-on bench - locked on an elite the knight moves at duel pace, and
// circling is calm for every lock (issue #367, Balance.focus).
//
// Starts the fight room's duels paused (Clayground.paused) and
// single-steps them (Clayground.physicsStep), the enemy halted in the
// room's middle, and measures the knight's walk - its path a second - and
// its circling - the degrees a second it goes round what it is locked on,
// centre to centre - on the physics clock. Each measure places the knight,
// presses its key or moves the pad's stick, reads the controller's axes
// back and steps, in one go: no wall-clock wait lies between placing the
// knight and measuring it.
// - F locks on the lead: walking away from it the knight goes
//   focus.walk wu a second, also with the smith's last boots, which give
//   it 9 without the lock; with its shield up it goes no faster than
//   without the lock (knight.blockSpeed of its walk) nor than focus.walk;
//   charging it goes the lower of focus.walk and its charge speed;
// - locked or not, its swing lasts as many steps, its charge is full after
//   as many, its shield takes a blow perfectly from the step it rises, and
//   its dash goes as far: their timing is today's;
// - F again lets go, and from the physics step after the knight walks at
//   its full speed;
// - D held, locked on the lead 2 wu off, it circles at most focus.circle
//   degrees a second (today 215); 8 wu off it walks focus.walk;
// - the middle button locks on and lets go as F does;
// - a pad's L2 locks on, its stick circles at most focus.circle degrees a
//   second, and L2 again gives the full walk back from the step after;
// - locked on a weak grunt the knight walks its full speed, and circling
//   is capped the same: 2 wu off at focus.circle degrees a second, 8 wu
//   off at its full walk, as without the cap;
// - in the watch duel (Balance.lead.watch) a knight locked on nothing
//   locks on the lead as it steps forward, at duel pace, and F lets go as
//   ever; a blow waking a watching lead locks on it too; one locked on a
//   spawn hole's creature stays on it; one farther
//   from the lead than the lock holds (Game.lockBreak) does not lock;
// - at the Swift duel pace, the quickest, a guardian lead turns its shield
//   at enemy.shieldTurnSpeed / 1.3 degrees a second, below focus.circle:
//   locked on it 2 wu off, D held and W whenever it drifts past 2.1 wu,
//   the knight walks round its shield - the lead turning it after the
//   knight each step as its fight does - and stands where the shield
//   stops no blow of its;
// - locked on the Hollow Warden the knight walks focus.walk as on a lead
//   (issue #368), and 2 wu off it circles at most focus.circle degrees a
//   second.
// A wall-clock wait in which the world stepped anyway is printed as a
// note. Prints one PASS or FAIL line per check and exits with the number
// of failures.
//
//   QT_QPA_PLATFORM=offscreen qml -I <build>/bin/qml tests/lockon/lockon.qml

import QtQuick
import QtQuick.Window
import QtTest
import Clayground.Common
import Clayground.GameController
import "../../src"

Window {
    id: bench
    width: 1000
    height: 600
    visible: true
    color: "#1a1a2e"

    property var game: null
    property int failures: 0

    function check(ok, what) {
        console.log("[LockOn]", ok ? "PASS" : "FAIL", what)
        if (!ok) failures++
    }

    // Keys go where a keyboard sends them, to the item with the focus: the
    // game, for the press and for the release
    TestEvent { id: input }
    function press(key) { game.forceActiveFocus(); input.keyClick(key, Qt.NoModifier, -1) }
    function hold(key) { game.forceActiveFocus(); input.keyPress(key, Qt.NoModifier, -1) }
    function release(key) { game.forceActiveFocus(); input.keyRelease(key, Qt.NoModifier, -1) }
    function middle() {
        input.mousePress(game, 500, 300, Qt.MiddleButton, Qt.NoModifier, -1)
        input.mouseRelease(game, 500, 300, Qt.MiddleButton, Qt.NoModifier, -1)
    }

    // The pad, fed the way the dojo inspector's gamepad input feeds it
    QtObject {
        id: agent
        property bool active: false
        property var gamepad: ({})
        signal stateChanged()
        function set(state) {
            gamepad = state
            active = true
            stateChanged()
        }
    }
    SyntheticGamepad {
        gameController: bench.game ? bench.game.gameController : null
        source: agent
    }
    function pad(state) { agent.set(state) }

    Component.onCompleted: {
        let c = Qt.createComponent(Qt.resolvedUrl("../../src/Game.qml"))
        if (c.status !== Component.Ready) {
            console.log("[LockOn] FAIL", c.errorString())
            Qt.exit(1)
            return
        }
        game = c.createObject(bench.contentItem, {width: 1000, height: 600, muted: true,
                                                  recordStoreName: "ShapesAndStoneLockOnBench"})
        script.start()
    }

    readonly property var f: Balance.focus
    function alive(e) { return !!e && e.destroyed === false }
    function r2(x) { return Math.round(x * 100) / 100 }
    function near(a, b, tol) { return Math.abs(a - b) <= tol }
    function centre(o) { return Qt.point(o.xWu + o.widthWu / 2, o.yWu - o.heightWu / 2) }
    function put(o, x, y) { o.xWu = x - o.widthWu / 2; o.yWu = y + o.heightWu / 2 }
    function stepN(n) { for (let i = 0; i < n; i++) Clayground.physicsStep(1) }
    function dt() { return game.player.world.timeStep }
    function gap(a, b) { let p = centre(a), q = centre(b); return Math.hypot(p.x - q.x, p.y - q.y) }
    function axes() { return "axes " + game.gameController.axisX + ", " + game.gameController.axisY }
    // The knight d wu below enemy e, centre to centre, at rest
    function below(e, d) {
        let c = centre(e), p = game.player
        put(p, c.x, c.y - d)
        p.body.linearVelocity = Qt.point(0, 0)
    }
    // n physics steps after one to set the velocity: the knight's path a
    // second and the degrees a second it went round what it is locked on,
    // with where it was for the line
    function measure(n) {
        let p = game.player, t = p.lockTarget
        let r0 = t ? gap(p, t) : 0
        let at = centre(p)
        stepN(1)
        let prev = centre(p), path = 0, sweep = 0
        let angle = q => t ? Math.atan2(centre(t).y - q.y, centre(t).x - q.x) * 180 / Math.PI : 0
        let a = angle(prev)
        for (let i = 0; i < n; i++) {
            Clayground.physicsStep(1)
            let c = centre(p)
            path += Math.hypot(c.x - prev.x, c.y - prev.y)
            let b = angle(c), d = b - a
            while (d > 180) d -= 360
            while (d < -180) d += 360
            sweep += d
            a = b
            prev = c
        }
        let where = "from " + r2(at.x - game._fightRoomCx) + ", " + r2(at.y - game._fightRoomCy)
            + " off the room's middle" + (t ? ", " + r2(r0) + " to " + r2(gap(p, t)) + " wu off its target" : "")
        return { speed: path / (n * dt()), turn: Math.abs(sweep) / (n * dt()), where: where }
    }
    // key held for n measured steps, read back on the controller first
    function walkKey(key, n, ax, ay) {
        hold(key)
        let held = game.gameController.axisX === ax && game.gameController.axisY === ay
        let read = axes()
        let m = measure(n)
        release(key)
        m.held = held
        m.where += ", " + read
        return m
    }
    // The knight's speed on the step after the next one, wu a second: the
    // velocity a step sets moves the knight on the step after it, as for
    // any input
    function nextStep() {
        let p = game.player
        Clayground.physicsStep(1)
        let c0 = centre(p)
        Clayground.physicsStep(1)
        let c = centre(p)
        return Math.hypot(c.x - c0.x, c.y - c0.y) / dt()
    }
    function tough(p) {
        p.maxHp = 100000
        p.hp = 100000
        p.knockback = 0
        p.graceLeft = 1e6
        p.mana = p.maxMana
    }

    // The timing of the swing, the charge, the shield and the dash, as
    // the knight stands now
    function timings() {
        let p = game.player, t = {}
        p.mana = p.maxMana
        stepN(60)
        p.attack()
        let n = 0
        while (p.isAttacking && n < 200) { Clayground.physicsStep(1); n++ }
        t.swing = n
        stepN(60)
        p.pressSwing()
        n = 0
        while (!p.chargeFull && n < 200) { Clayground.physicsStep(1); n++ }
        t.charge = n
        p.dropSwing()
        stepN(60)
        p.mana = p.maxMana
        p.raiseShield()
        t.perfect = p.isBlocking && p.perfectGuard
        Clayground.physicsStep(1)
        t.shield = p.isBlocking
        p.lowerShield()
        stepN(60)
        // The dash with S held, away from the lead above the knight
        hold(Qt.Key_S)
        let c0 = centre(p)
        p.mana = p.maxMana
        p.dash()
        n = 0
        while (p.isDashing && n < 200) { Clayground.physicsStep(1); n++ }
        release(Qt.Key_S)
        let c = centre(p)
        t.dash = Math.hypot(c.x - c0.x, c.y - c0.y)
        t.dashSteps = n
        stepN(60)
        return t
    }
    function timingLine(t) {
        return "swing " + t.swing + " steps, charge full after " + t.charge + ", shield perfect at once "
            + t.perfect + ", dash " + r2(t.dash) + " wu in " + t.dashSteps
    }

    property var lead: null
    property var gruntWeak: null

    // ---- the duel room, a grunt lead halted in its middle ----
    function checkDuel() {
        let p = game.player
        tough(p)
        lead = game.enemies.find(e => alive(e) && e.lead)
        lead.halt()
        put(lead, game._fightRoomCx, game._fightRoomCy)
        below(lead, 4)
        stepN(2)
        press(Qt.Key_F)
        check(p.lockedOn && p.lockTarget === lead && p.duelFocus,
              "F locks on the lead (locked " + p.lockedOn + ", duel focus " + p.duelFocus + ")")
        below(lead, 4)
        let m = walkKey(Qt.Key_S, 30, 0, -1)
        check(m.held && near(m.speed, f.walk, 0.05),
              "locked on the lead the knight walks away from it at " + r2(m.speed) + " wu/s (" + f.walk
              + "), " + m.where)
        p.bootsLevel = 3
        below(lead, 4)
        m = walkKey(Qt.Key_S, 30, 0, -1)
        check(m.held && near(m.speed, f.walk, 0.05) && p.maxSpeed > 8.9,
              "with the smith's last boots (" + p.maxSpeed + " wu/s unlocked) it walks " + r2(m.speed)
              + ", " + m.where)
        for (let boots of [3, 0]) {
            p.bootsLevel = boots
            let today = p.maxSpeed * Balance.knight.blockSpeed
            below(lead, 4)
            p.mana = p.maxMana
            p.raiseShield()
            m = walkKey(Qt.Key_S, 30, 0, -1)
            p.lowerShield()
            check(m.held && near(m.speed, Math.min(today, f.walk), 0.05) && m.speed <= today + 0.05,
                  "boots " + boots + ", its shield up it walks " + r2(m.speed) + " wu/s, today "
                  + r2(today) + ", " + m.where)
        }
        stepN(60)
        below(lead, 4)
        let charge = p.maxSpeed * Balance.knight.chargeSpeed
        hold(Qt.Key_S)
        p.pressSwing()
        stepN(Math.ceil(Balance.knight.chargeStart / dt()) + 1)
        m = measure(20)
        let charging = p.isCharging
        p.dropSwing()
        release(Qt.Key_S)
        check(charging && near(m.speed, Math.min(charge, f.walk), 0.05),
              "charging it walks " + r2(m.speed) + " wu/s, the lower of " + f.walk + " and its charge's "
              + r2(charge) + ", " + m.where)
        below(lead, 4)
        let locked = timings()
        check(p.lockedOn, "locked: " + timingLine(locked))
        below(lead, 4)
        hold(Qt.Key_S)
        stepN(2)
        press(Qt.Key_F)
        let v = nextStep()
        release(Qt.Key_S)
        check(!p.lockedOn && near(v, p.maxSpeed, 0.05),
              "F again lets go, and from the step after it walks " + r2(v) + " wu/s (" + p.maxSpeed + ")")
        below(lead, 4)
        stepN(2)
        let t = timings()
        check(!p.lockedOn && t.swing === locked.swing && t.charge === locked.charge
              && t.perfect && locked.perfect && t.shield && locked.shield
              && near(t.dash, locked.dash, 0.05) && t.dashSteps === locked.dashSteps,
              "unlocked the same timing: " + timingLine(t))
        p.bootsLevel = 3
        below(lead, 4)
        m = walkKey(Qt.Key_S, 20, 0, -1)
        p.bootsLevel = 0
        check(!p.lockedOn && m.held && near(m.speed, 9.0, 0.05),
              "unlocked, the last boots walk " + r2(m.speed) + " wu/s, " + m.where)
        // Circling with D
        below(lead, 2)
        stepN(2)
        press(Qt.Key_F)
        let today = p.maxSpeed / 2 * 180 / Math.PI
        below(lead, 2)
        m = walkKey(Qt.Key_D, 60, 1, 0)
        check(p.lockedOn && m.held && near(m.turn, f.circle, 2),
              "D held, 2 wu off the lead it circles " + r2(m.turn) + " degrees a second (" + f.circle
              + ", today " + Math.round(today) + "), " + r2(m.speed) + " wu/s, " + m.where)
        below(lead, 8)
        m = walkKey(Qt.Key_D, 60, 1, 0)
        check(m.held && near(m.speed, f.walk, 0.05),
              "8 wu off it walks " + r2(m.speed) + " wu/s round it, " + r2(m.turn) + " degrees a second, "
              + m.where)
        press(Qt.Key_F)
        check(!p.lockedOn, "F lets go")
        below(lead, 4)
        stepN(2)
        middle()
        let on = p.lockedOn && p.lockTarget === lead
        middle()
        check(on && !p.lockedOn, "the middle button locks on the lead and lets go (" + on + ")")
        below(lead, 2)
        stepN(2)
        pad({triggerL2: 1})
    }
    function checkPad() {
        let p = game.player
        pad({})
        check(p.lockedOn && p.lockTarget === lead, "a pad's L2 locks on the lead (" + p.lockedOn + ")")
        below(lead, 2)
        pad({axisX: 1})
        let held = game.gameController.axisX === 1, read = axes()
        let m = measure(60)
        check(p.lockedOn && held && near(m.turn, f.circle, 2),
              "the pad's stick, 2 wu off the lead, circles " + r2(m.turn) + " degrees a second, "
              + r2(m.speed) + " wu/s, " + m.where + ", " + read)
        pad({axisX: 1, triggerL2: 1})
        let v = nextStep()
        check(!p.lockedOn && near(v, p.maxSpeed, 0.05),
              "L2 again lets go, and from the step after the stick walks it " + r2(v) + " wu/s")
        pad({axisX: 1})
        pad({})
    }
    function checkWeak() {
        let p = game.player
        let c = centre(lead)
        game.spawnEnemy(c.x + 6, c.y, 1, "grunt")
        gruntWeak = game.enemies[game.enemies.length - 1]
        gruntWeak.halt()
        lead.halt()
        lead.die("")
        stepN(2)
        put(gruntWeak, game._fightRoomCx, game._fightRoomCy)
        below(gruntWeak, 4)
        stepN(2)
        p.lockTarget = gruntWeak
        below(gruntWeak, 4)
        let m = walkKey(Qt.Key_S, 30, 0, -1)
        check(p.lockedOn && !p.duelFocus && m.held && near(m.speed, p.maxSpeed, 0.05),
              "locked on a weak grunt the knight walks away from it at its full " + r2(m.speed) + " wu/s, "
              + m.where)
        below(gruntWeak, 2)
        m = walkKey(Qt.Key_D, 60, 1, 0)
        check(m.held && near(m.turn, f.circle, 2),
              "2 wu off the grunt it circles " + r2(m.turn) + " degrees a second, " + r2(m.speed) + " wu/s, "
              + m.where)
        below(gruntWeak, 8)
        m = walkKey(Qt.Key_D, 60, 1, 0)
        check(m.held && near(m.speed, p.maxSpeed, 0.05),
              "8 wu off nothing changes: " + r2(m.speed) + " wu/s round it, " + r2(m.turn)
              + " degrees a second, " + m.where)
        p.lockTarget = null
    }

    // ---- the watch duel ----
    property var watcher: null
    property var fodder: []
    function freshWatch() {
        let p = game.player
        tough(p)
        watcher = game.enemies.find(e => alive(e) && e.lead)
        fodder = game.enemies.filter(e => alive(e) && !e.lead)
        for (let e of fodder) e.halt()
        watcher.crushChance = 0
        put(p, game._fightRoomCx, game._fightRoomCy)
        stepN(30)
    }
    // Steps until the lead stops watching, at most a second
    function untilForward() {
        let n = 0
        while (watcher.aiState === "watch" && n < 60) { Clayground.physicsStep(1); n++ }
        return n
    }
    function checkAutoLock() {
        let p = game.player
        check(watcher.aiState === "watch" && !p.lockedOn,
              "the watch duel's lead watches, the knight locked on nothing (" + watcher.aiState + ")")
        fodder[0].die("")
        fodder[1].die("")
        stepN(30)
        check(watcher.aiState === "watch" && !p.lockedOn, "with one of its fodder standing no lock")
        fodder[2].die("")
        let n = untilForward()
        check(watcher.aiState !== "watch" && p.lockTarget === watcher && p.duelFocus,
              "as the last falls the lead steps forward (" + n + " steps) and the knight locks on it, at duel pace")
        watcher.halt()
        below(watcher, 4)
        let m = walkKey(Qt.Key_S, 10, 0, -1)
        check(m.held && near(m.speed, f.walk, 0.05),
              "it walks " + r2(m.speed) + " wu/s, locked by itself, " + m.where)
        below(watcher, 4)
        hold(Qt.Key_S)
        stepN(2)
        press(Qt.Key_F)
        let v = nextStep()
        release(Qt.Key_S)
        check(!p.lockedOn && near(v, p.maxSpeed, 0.05),
              "F lets go of it as ever, from the step after at " + r2(v) + " wu/s")
        // Farther than the lock holds: no lock
        let c = centre(watcher), at = centre(p)
        put(p, c.x, c.y - game.lockBreak - 1)
        game.leadSteppedForward(watcher)
        let far = p.lockedOn
        put(p, at.x, at.y)
        check(!far, "a knight " + (game.lockBreak + 1) + " wu from a lead stepping forward does not lock on it")
    }
    function checkOtherLock() {
        let p = game.player
        // A blow wakes a second lead watching the fodder standing: the
        // knight, locked on nothing, locks on it
        game.spawnEnemy(p.xWu + 5, p.yWu, 2, "grunt")
        let woken = game.enemies[game.enemies.length - 1]
        woken.crushChance = 0
        stepN(30)
        let watched = woken.aiState === "watch"
        woken.takeDamage(p.atk, p.xWu, p.yWu, false)
        check(watched && woken.aiState !== "watch" && p.lockTarget === woken && fodder.every(alive),
              "a blow wakes a watching lead, its fodder standing, and the knight locks on it (watched "
              + watched + ", " + woken.aiState + ")")
        p.lockTarget = null
        woken.halt()
        woken.die("")
        stepN(2)
        let c = centre(p)
        game.spawnEnemy(c.x, c.y - 4, 1, "grunt", undefined, "1,1")
        let creature = game.enemies[game.enemies.length - 1]
        creature.halt()
        p.lockTarget = creature
        stepN(5)
        for (let e of fodder) e.die("")
        let n = untilForward()
        check(watcher.aiState !== "watch" && p.lockTarget === creature,
              "a knight locked on a spawn hole's creature stays on it as the lead steps forward (" + n
              + " steps, " + watcher.aiState + ")")
        p.lockTarget = null
    }

    // ---- a guardian lead at the Swift pace ----
    function checkGuardian() {
        let p = game.player
        tough(p)
        let g = game.enemies.find(e => alive(e) && e.lead && e.enemyType === "guardian")
        g.halt()
        put(g, game._fightRoomCx, game._fightRoomCy)
        below(g, 2)
        p.lockTarget = g
        let turn = Balance.enemy.shieldTurnSpeed / 1.3
        check(game.playedDuelPace === "Swift" && near(g.shieldRotSpeed, turn, 0.01) && g.shieldRotSpeed < f.circle,
              "at Swift a guardian lead turns its shield at " + r2(g.shieldRotSpeed) + " degrees a second, below "
              + f.circle)
        // Its shield faces the knight, then turns after it each step
        let face = () => {
            let k = centre(p), e = centre(g)
            return Qt.point(k.x - e.x, k.y - e.y)
        }
        let d = face()
        g.facingAngle = Math.atan2(d.y, d.x) * 180 / Math.PI
        let before = g._isShieldFacing(p.xWu, p.yWu)
        // D held; W too while the knight drifted past 2.1 wu, as a player
        // keeps close
        hold(Qt.Key_D)
        let held = game.gameController.axisX === 1
        let n = 0, limit = Math.round(15 / dt()), closing = false, far = 0
        while (g._isShieldFacing(p.xWu, p.yWu) && n < limit) {
            let r = gap(p, g)
            far = Math.max(far, r)
            if (r > 2.1 && !closing) { hold(Qt.Key_W); closing = true }
            else if (r <= 2.1 && closing) { release(Qt.Key_W); closing = false }
            Clayground.physicsStep(1)
            d = face()
            g._lerpFacing(d.y, d.x, dt())
            n++
        }
        if (closing) release(Qt.Key_W)
        release(Qt.Key_D)
        check(before && held && n < limit && p.lockedOn,
              "locked on it 2 wu off, D held and W whenever it drifts past 2.1 wu, the knight walks round "
              + "its shield in " + r2(n * dt()) + " s and stands where it stops no blow (at most " + r2(far)
              + " wu off, the shield faced it at first " + before + ")")
        p.lockTarget = null
        game.setDuelPace(Balance.pace.standard)
    }

    // ---- the Warden ----
    function checkWarden() {
        let p = game.player
        tough(p)
        let w = game.enemies.find(e => alive(e) && e.boss)
        w.halt()
        p.lockTarget = w
        below(w, 6)
        stepN(2)
        below(w, 6)
        let m = walkKey(Qt.Key_S, 20, 0, -1)
        check(p.lockedOn && p.duelFocus && m.held && near(m.speed, f.walk, 0.05),
              "locked on the Warden the knight walks at the duel's pace: " + r2(m.speed) + " wu/s (" + f.walk
              + ", " + r2(p.maxSpeed) + " unlocked), " + m.where)
        below(w, 2)
        m = walkKey(Qt.Key_D, 60, 1, 0)
        check(m.held && near(m.turn, f.circle, 2),
              "2 wu off the Warden it circles " + r2(m.turn) + " degrees a second, " + r2(m.speed) + " wu/s, "
              + m.where)
        p.lockTarget = null
    }

    function inRoom(kind) {
        return game.player && game.fightRoomActive
            && game.enemies.some(e => alive(e) && (kind === "boss" ? e.boss : e.lead
                                                    && (kind !== "guardian" || e.enemyType === "guardian")))
    }
    property var steps: [
        [() => game.screen === "title", () => game.applyScenario("duel")],
        [() => inRoom("lead"), () => { Clayground.paused = true; checkDuel() }],
        [60, () => checkPad()],
        [60, () => checkWeak()],
        [60, () => { Clayground.paused = false; game.applyScenario("watchduel") }],
        [() => inRoom("lead") && game.enemies.filter(e => alive(e)).length === 4, () => {
            Clayground.paused = true
            freshWatch()
            checkAutoLock()
            Clayground.paused = false
            game.applyScenario("watchduel")
        }],
        [() => inRoom("lead") && game.enemies.filter(e => alive(e)).length === 4, () => {
            Clayground.paused = true
            freshWatch()
            checkOtherLock()
            Clayground.paused = false
            game.setDuelPace("Swift")
            game.applyScenario("guardianduel")
        }],
        [() => inRoom("guardian"), () => {
            Clayground.paused = true
            checkGuardian()
            Clayground.paused = false
            game.applyScenario("boss", 2)
        }],
        [() => inRoom("boss"), () => { Clayground.paused = true; checkWarden() }],
        [100, () => { Clayground.paused = false; game.destroy(); game = null }],
        [300, () => {
            console.log("[LockOn] done,", failures, "failed")
            Qt.exit(failures)
        }]
    ]

    Timer {
        id: script
        property int i: 0
        property real waitedMs: 0
        // The knight and its physics steps as the last step left them
        property var knight: null
        property int stepsAt: 0
        // A step under way: TestEvent's key and mouse events run the event
        // loop, and a tick in them must not start the next step inside it
        property bool busy: false
        interval: 20
        repeat: true
        onTriggered: {
            if (busy) return
            let step = bench.steps[i]
            waitedMs += interval
            let ready = typeof step[0] === "number" ? waitedMs >= step[0] : step[0]()
            if (!ready) {
                if (waitedMs > 20000) {
                    console.log("[LockOn] FAIL step", i, "timed out")
                    Qt.exit(failures + 100)
                    stop()
                }
                return
            }
            let p = bench.game ? bench.game.player : null
            if (Clayground.paused && p && p === knight && p._steps !== stepsAt)
                console.log("[LockOn] note: the world stepped", p._steps - stepsAt,
                            "times in the wait before step", i, "while paused")
            waitedMs = 0
            i++
            if (i >= bench.steps.length) stop()
            busy = true
            try {
                step[1]()
            } finally {
                busy = false
            }
            knight = bench.game ? bench.game.player : null
            stepsAt = knight ? knight._steps : 0
        }
    }
}
