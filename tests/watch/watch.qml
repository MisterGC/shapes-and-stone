// Watch bench - an elite watches until its room's other enemies are down
// (issue #366, Balance.lead.watch).
//
// Starts the fight room's "watchduel" (Balance.pacing.watchDuel: a grunt
// lead and fodder) paused (Clayground.paused) and single-steps it
// (Clayground.physicsStep), the music followed on the steps and the sounds
// logged, muted. The fodder is halted, the knight standing in the room:
// - the lead spots the knight and watches: for 6 s it neither comes for it
//   nor winds up a blow, never growls, and the song stays in its flow part
//   (the music does not count it as after the knight); a knight walking
//   within lead.watch.keep of it, it backs away;
// - a spitter lead and a slinger lead watching hold their fire: no wind-up,
//   no shot in 6 s;
// - with one of its fodder still standing it watches on; when the last
//   falls it steps forward - into the chase on the next think -, growls
//   once, and the song moves to its duel part;
// - a blow of the knight's on a watching lead wakes it at once, its fodder
//   still standing, with its growl; so does a shot sent back (Enemy.
//   takeShot); a stun, a shove of the shield, a knight beside it holding a
//   charge for 3 s, or the knight swinging next to it without landing wake
//   it not; once woken it does not watch again;
// - a lead alone in its room goes for the knight as before, with its
//   growl, never watching; a spawn hole's creature in its room keeps no
//   lead watching;
// - the Hollow Warden never watches: in its phase 2, its adds standing in
//   its room, it fights on;
// - in a session, a host and a joiner joined over LAN in one process: a
//   host's lead in a dungeon room with other enemies watches on both
//   screens - the joiner shows the host's watch, no growl, no duel song -,
//   and when the host's last fodder of that room falls both screens show
//   it step forward, each growls once, each song moves to its duel part,
//   and each knight, locked on nothing, locks on it by itself (issue #367).
// Prints one PASS or FAIL line per check and exits with the number of
// failures.
//
//   QT_QPA_PLATFORM=offscreen qml -I <build>/bin/qml tests/watch/watch.qml

import QtQuick
import QtQuick.Window
import Clayground.Common
import Clayground.Network
import "../../src"

Window {
    id: bench
    width: 1000
    height: 500
    visible: true
    color: "#1a1a2e"

    property var game: null
    property var host: null
    property var joiner: null
    property var hostNet: null
    property var joinNet: null
    property var gameComp: null
    property int failures: 0

    function check(ok, what) {
        console.log("[Watch]", ok ? "PASS" : "FAIL", what)
        if (!ok) failures++
    }

    Component.onCompleted: {
        gameComp = Qt.createComponent(Qt.resolvedUrl("../../src/Game.qml"))
        if (gameComp.status !== Component.Ready) {
            console.log("[Watch] FAIL", gameComp.errorString())
            Qt.exit(1)
            return
        }
        game = gameComp.createObject(bench.contentItem, {width: 1000, height: 500, muted: true,
                                                         recordStoreName: "ShapesAndStoneWatchBench"})
        script.start()
    }

    function alive(e) { return !!e && e.destroyed === false }
    function r2(x) { return Math.round(x * 100) / 100 }
    function centre(o) { return Qt.point(o.xWu + o.widthWu / 2, o.yWu - o.heightWu / 2) }
    function dist(a, b) { let p = centre(a), q = centre(b); return Math.hypot(p.x - q.x, p.y - q.y) }
    function put(o, x, y) { o.xWu = x - o.widthWu / 2; o.yWu = y + o.heightWu / 2 }
    function stepN(n) { for (let i = 0; i < n; i++) Clayground.physicsStep(1) }
    function growls(g) { return g.soundLog.filter(s => s.cue === "sfx/lead_growl" && s.what === "growl").length }
    readonly property var blows: ["telegraph", "crush", "lunge", "shoot"]

    // The fight room's watch duel anew: its lead, its fodder halted, the
    // knight in the room's middle, out of harm's way, the log cleared
    property var lead: null
    property var fodder: []
    function freshRoom() {
        let p = game.player
        p.maxHp = 100000
        p.hp = 100000
        p.knockback = 0
        lead = game.enemies.find(e => alive(e) && e.lead)
        fodder = game.enemies.filter(e => alive(e) && !e.lead)
        for (let e of fodder) e.halt()
        game.clearSoundLog()
    }
    // A lead of type tier 2 spawned dx, dy off the knight, in the room
    function spawnLead(type, dx, dy) {
        let p = game.player
        game.spawnEnemy(p.xWu + dx, p.yWu + dy, 2, type)
        return game.enemies[game.enemies.length - 1]
    }
    // Steps n, telling whether lead e stayed watching, and the nearest it
    // came to the knight, the states it was in
    function watchFor(e, n) {
        let p = game.player, seen = {}, closest = dist(e, p), d0 = closest
        for (let i = 0; i < n; i++) {
            Clayground.physicsStep(1)
            seen[e.aiState] = true
            closest = Math.min(closest, dist(e, p))
        }
        return { states: Object.keys(seen), closest: closest, d0: d0 }
    }

    function checkWatching() {
        let p = game.player, e = lead
        check(!!e && e.watcher && fodder.length === 3 && e.roomIndex === 0
              && fodder.every(f => f.roomIndex === 0) && game.roomFellows(e) === 3,
              "the watch duel holds a grunt lead and 3 of its room's fodder (fellows "
              + (e ? game.roomFellows(e) : "-") + ")")
        stepN(30)
        check(e.aiState === "watch" && e.watching,
              "the lead spots the knight " + r2(dist(e, p)) + " wu off and watches (" + e.aiState + ")")
        let w = watchFor(e, 360)
        check(w.states.length === 1 && w.states[0] === "watch" && w.closest >= w.d0 - 0.05,
              "for 6 s it neither comes for the knight nor winds up a blow (states " + w.states.join(", ")
              + ", nearest " + r2(w.closest) + " wu of " + r2(w.d0) + ")")
        check(growls(game) === 0 && !game.duelEngaged && game.fightersNear === 0,
              "it never growls, the song stays in its flow part, the music counts it after no knight ("
              + growls(game) + " growls, duel " + game.duelEngaged + ", " + game.fightersNear + " near)")
        // The knight walks up to it: it backs away
        let keep = Balance.lead.watch.keep
        let c = centre(e)
        put(p, c.x, c.y - (keep - 1.5))
        let d0 = dist(e, p)
        stepN(60)
        check(e.aiState === "watch" && dist(e, p) > d0 + 0.3,
              "a knight walking within " + keep + " wu of it, it backs away (" + r2(d0) + " to "
              + r2(dist(e, p)) + " wu), watching on")
    }

    function checkRanged() {
        let p = game.player
        let sp = spawnLead("spitter", 4, -5), sl = spawnLead("slinger", -4, -5)
        let shots0 = game.room.children.filter(o => o.objectName === "projectile" || o.objectName === "ball").length
        let seen = new Set()
        for (let i = 0; i < 360; i++) {
            Clayground.physicsStep(1)
            seen.add(sp.aiState)
            seen.add(sl.aiState)
        }
        let shots = game.room.children.filter(o => (o.objectName === "projectile" || o.objectName === "ball")
                                              && o.destroyed === false).length
        check(sp.aiState === "watch" && sl.aiState === "watch" && !blows.some(b => seen.has(b))
              && shots === shots0 && sp.windUps === 0 && sl.windUps === 0,
              "a spitter lead and a slinger lead watching hold their fire for 6 s (states "
              + Array.from(seen).join(", ") + ", " + (shots - shots0) + " shots)")
        sp.halt(); sp.die("")
        sl.halt(); sl.die("")
    }

    function checkEntrance() {
        let p = game.player, e = lead
        // Back where it watches from, the knight in the middle
        put(p, game._fightRoomCx, game._fightRoomCy)
        stepN(30)
        game.clearSoundLog()
        fodder[0].die("")
        fodder[1].die("")
        stepN(60)
        check(e.aiState === "watch" && game.roomFellows(e) === 1,
              "with one of its fodder still standing it watches on (" + e.aiState + ")")
        fodder[2].die("")
        let n = 0
        while (e.aiState === "watch" && n < 60) { Clayground.physicsStep(1); n++ }
        let thinks = Math.ceil(Balance.enemy.thinkInterval * 60) + 1
        check(e.aiState !== "watch" && n <= thinks && growls(game) === 1,
              "when the last falls it steps forward within a think (" + n + " steps, into " + e.aiState
              + ") and growls once (" + growls(game) + ")")
        stepN(15)
        check(game.duelEngaged && game.duelLead === e,
              "the song moves to its duel part (duel engaged " + game.duelEngaged + ")")
        let w = watchFor(e, 240)
        check(w.states.indexOf("watch") < 0 && w.states.some(s => blows.indexOf(s) >= 0),
              "it fights the knight from then on, never watching again (states " + w.states.join(", ") + ")")
    }

    // A watching lead w, the room's fodder f standing
    function watchingLead(dx, dy) {
        let p = game.player
        put(p, game._fightRoomCx, game._fightRoomCy)
        let w = spawnLead("grunt", dx, dy)
        w.crushChance = 0
        stepN(30)
        return w
    }
    function checkWake() {
        let p = game.player
        // Fodder standing in the room, halted
        let f = game.enemies.filter(e => alive(e) && !e.lead)
        check(f.length >= 1, "fodder stands for the wake checks (" + f.length + ")")
        let w = watchingLead(5, 0)
        check(w.aiState === "watch", "a new lead watches its room's fodder (" + w.aiState + ")")
        // A stun, a shove, a charge held beside it, a swing that misses
        let stunned = w.stun()
        stepN(10)
        w.shove(1, 0, 6)
        stepN(10)
        let c = centre(w)
        put(p, c.x - 1.6, c.y)
        p.facingAngle = 0
        p.pressSwing()
        stepN(180)
        p.releaseSwing()
        stepN(30)
        put(p, c.x - 3.5, c.y)
        p.facingAngle = 180
        p.attack()
        stepN(40)
        check(w.aiState === "watch" && stunned === "" && growls(game) === 0,
              "a stun (" + (stunned || "nothing") + "), a shove, a charge held beside it for 3 s and a swing "
              + "away from it wake it not (" + w.aiState + ")")
        // The knight's blow wakes it, the fodder standing
        game.clearSoundLog()
        put(p, game._fightRoomCx, game._fightRoomCy)
        let hp0 = w.hp
        w.takeDamage(p.atk, p.xWu, p.yWu, false)
        check(w.hp < hp0 && w.aiState !== "watch" && f.every(alive),
              "a blow on it wakes it at once, its fodder still standing (" + w.aiState + ", " + (hp0 - w.hp) + " HP)")
        check(growls(game) === 1, "it steps forward with its growl (" + growls(game) + ")")
        // Woken for good: back in its patrol, it spots the knight again and
        // goes for it, no watch
        w.halt()
        w.halted = false
        w.target = p
        w.aiState = "patrol"
        let again = new Set()
        for (let i = 0; i < 120; i++) { Clayground.physicsStep(1); again.add(w.aiState) }
        check(!again.has("watch") && again.has("chase") && w._awake && f.every(alive),
              "once woken it watches no more: from its patrol it goes for the knight again, its fodder "
              + "standing (states " + Array.from(again).join(", ") + ")")
        w.halt(); w.die("")
        // A shot sent back wakes another, opening it
        let s = watchingLead(-5, 0)
        check(s.aiState === "watch", "another lead watches (" + s.aiState + ")")
        game.clearSoundLog()
        s.takeShot(10, p.xWu, p.yWu, "shot")
        check(s.aiState !== "watch" && s.opening && growls(game) === 1,
              "a shot sent back wakes it at once, and opens it (" + s.aiState + ", opening " + s.opening
              + ", " + growls(game) + " growl)")
        s.halt(); s.die("")
        // A spawn hole's creature of its room keeps no lead watching
        // standing in the room, out of a hole from the start, before the
        // lead first sees the knight
        for (let o of f) o.die("")
        put(p, game._fightRoomCx, game._fightRoomCy)
        game.spawnEnemy(p.xWu, p.yWu - 4, 1, "grunt", undefined, "1,1")
        let x = game.enemies[game.enemies.length - 1]
        x.halt()
        game.spawnEnemy(p.xWu, p.yWu + 5, 2, "grunt")
        let h = game.enemies[game.enemies.length - 1]
        h.crushChance = 0
        let seenH = new Set()
        for (let i = 0; i < 30; i++) { Clayground.physicsStep(1); seenH.add(h.aiState) }
        check(alive(x) && x.fromHole === "1,1" && !x.lead && x.roomIndex === h.roomIndex
              && !seenH.has("watch") && seenH.has("chase"),
              "a spawn hole's creature standing in its room keeps no lead watching: it spots the knight and "
              + "goes for it (states " + Array.from(seenH).join(", ") + ")")
        h.halt(); h.die("")
        x.die("")
    }

    function checkAlone() {
        let p = game.player
        let e = game.enemies.find(o => alive(o) && o.lead)
        game.clearSoundLog()
        let seen = new Set()
        for (let i = 0; i < 120; i++) { Clayground.physicsStep(1); seen.add(e.aiState) }
        check(!!e && game.roomFellows(e) === 0 && !seen.has("watch") && e.aiState !== "patrol"
              && growls(game) === 1,
              "a lead alone in its room goes for the knight as before, with its growl, never watching (states "
              + Array.from(seen).join(", ") + ", " + growls(game) + " growl)")
    }

    function checkWarden() {
        let p = game.player
        let w = game.enemies.find(e => alive(e) && e.boss)
        // The arena's fight begins on a step
        stepN(5)
        w.halted = false
        w.dormant = false
        w.hp = Math.floor(w.maxHp * Balance.boss.phaseAt) + 5
        w.takeDamage(1000, p.xWu, p.yWu, false)
        stepN(2)
        let adds = game.enemies.filter(e => alive(e) && !e.boss)
        for (let a of adds) a.halt()
        let seen = new Set()
        for (let i = 0; i < 240; i++) { Clayground.physicsStep(1); seen.add(w.aiState) }
        check(w.phase === 2 && adds.length > 0 && game.roomFellows(w) === adds.length && !w.watcher
              && !seen.has("watch"),
              "the Hollow Warden never watches: in its phase 2 (" + game.bossFight.stage + "), " + adds.length
              + " adds standing in its room, it fights on (states " + Array.from(seen).join(", ") + ")")
    }

    // ---- a session ----
    function session(g) {
        for (let i = 0; i < g.data.length; i++)
            if (typeof g.data[i].sendImpact === "function") return g.data[i]
        return null
    }
    function network(g) {
        let s = session(g)
        if (!s) return null
        for (let i = 0; i < s.data.length; i++)
            if (typeof s.data[i].join === "function" && s.data[i].signalingMode !== undefined)
                return s.data[i]
        return null
    }
    function byId(g) {
        let m = {}
        for (let e of g.enemies) if (alive(e)) m[e.objectId] = e
        return m
    }
    function startSession() {
        host = gameComp.createObject(bench.contentItem, {width: 500, height: 500, muted: true,
                                                         recordStoreName: "ShapesAndStoneWatchBench"})
        joiner = gameComp.createObject(bench.contentItem, {x: 500, width: 500, height: 500, muted: true,
                                                           recordStoreName: "ShapesAndStoneWatchBench"})
        host.logSounds = true
        joiner.logSounds = true
        hostNet = network(host)
        joinNet = network(joiner)
        hostNet.signalingMode = Network.SignalingMode.Local
        hostNet.host()
    }
    property string leadId: ""
    property var fellowIds: []
    // The host's lead watching, seen on both screens: since when on the
    // joiner's
    property bool joinerWatched: false
    property bool joinerDuelWhileWatching: false
    function setUpSessionLead() {
        let h = byId(host)
        for (let id in h) h[id].halt()
        // A room with a lead and other enemies, or one made so
        let byRoom = {}
        for (let id in h) {
            let e = h[id]
            if (e.boss || e.roomIndex < 0 || e.fromHole !== "") continue
            ;(byRoom[e.roomIndex] = byRoom[e.roomIndex] || []).push(id)
        }
        let room = Object.keys(byRoom).find(r => byRoom[r].length >= 2)
        check(room !== undefined, "the host's dungeon has a room with two enemies or more")
        if (room === undefined) return false
        let ids = byRoom[room]
        leadId = ids.find(id => h[id].lead) || ids[0]
        fellowIds = ids.filter(id => id !== leadId)
        let l = h[leadId]
        for (let id of fellowIds) { h[id].lead = false; h[id].tier = 1 }
        l.lead = true
        l.maxHp = 100000
        l.hp = 100000
        l.crushChance = 0
        let r = host.rooms[parseInt(room)], cs = host.cellSize
        let cx = (r.x + r.w / 2) * cs, cy = (r.y + r.h / 2) * cs
        for (let k of [host.player, joiner.player]) {
            k.maxHp = 100000
            k.hp = 100000
            k.graceLeft = 1e6
        }
        put(host.player, cx - 1, cy)
        put(joiner.player, cx + 1, cy)
        put(l, cx, cy + 5)
        host.clearSoundLog()
        joiner.clearSoundLog()
        l.halted = false
        l.aiState = "patrol"
        return true
    }

    property var steps: [
        [() => game.screen === "title", () => game.applyScenario("watchduel")],
        [() => game.player && game.fightRoomActive && game.enemies.some(e => alive(e) && e.lead), () => {
            Clayground.paused = true
            game.logSounds = true
            game.followFightOnSteps = true
            freshRoom()
            checkWatching()
            checkRanged()
            checkEntrance()
            Clayground.paused = false
            game.applyScenario("watchduel")
        }],
        [() => game.player && game.fightRoomActive && game.enemies.filter(e => alive(e)).length === 4, () => {
            Clayground.paused = true
            freshRoom()
            lead.halt()
            lead.die("")
            checkWake()
            Clayground.paused = false
            game.applyScenario("duel")
        }],
        [() => game.player && game.fightRoomActive && game.enemies.some(e => alive(e) && e.lead), () => {
            Clayground.paused = true
            checkAlone()
            Clayground.paused = false
            game.applyScenario("boss", 2)
        }],
        [() => game.player && game.fightRoomActive && game.enemies.some(e => alive(e) && e.boss), () => {
            Clayground.paused = true
            game.player.maxHp = 100000
            game.player.hp = 100000
            checkWarden()
            Clayground.paused = false
        }],
        [100, () => { game.destroy(); game = null }],
        [300, () => startSession()],
        [() => hostNet.networkId !== "", () => joinNet.join(hostNet.networkId)],
        [() => hostNet.connected && joinNet.connected && hostNet.nodeCount >= 2, () => {
            host.masterSeed = 424242
            host._startMultiplayerGame()
        }],
        [() => host.player && joiner.player && host.screen === "game" && joiner.screen === "game"
               && host.enemies.length >= 2 && joiner.enemies.length === host.enemies.length, () => {
            if (!setUpSessionLead()) leadId = ""
        }],
        [() => leadId === "" || (byId(host)[leadId] && byId(host)[leadId].aiState === "watch"
                                 && byId(joiner)[leadId] && byId(joiner)[leadId].aiState === "watch"), () => {}],
        [1500, () => {
            if (leadId === "") return
            let l = byId(host)[leadId], j = byId(joiner)[leadId]
            check(l.aiState === "watch" && !!j && j.remote && j.aiState === "watch"
                  && growls(host) === 0 && growls(joiner) === 0 && !host.duelEngaged && !joiner.duelEngaged,
                  "in a session the host's lead watches on both screens, neither growls nor plays the duel "
                  + "song (host " + l.aiState + ", joiner " + (j ? j.aiState : "-") + ", growls "
                  + growls(host) + "/" + growls(joiner) + ")")
            for (let id of fellowIds) { let f = byId(host)[id]; if (f) f.die("") }
        }],
        [() => leadId === "" || (byId(host)[leadId] && byId(host)[leadId].aiState !== "watch"
                                 && byId(joiner)[leadId] && byId(joiner)[leadId].aiState !== "watch"), () => {}],
        [600, () => {
            if (leadId === "") return
            let l = byId(host)[leadId], j = byId(joiner)[leadId]
            check(l.aiState !== "watch" && j.aiState !== "watch" && growls(host) === 1 && growls(joiner) === 1
                  && host.duelEngaged && joiner.duelEngaged,
                  "when the host's last fodder of that room falls both screens show it step forward, each "
                  + "growls once and plays the duel song (host " + l.aiState + ", joiner " + j.aiState
                  + ", growls " + growls(host) + "/" + growls(joiner) + ", duel " + host.duelEngaged + "/"
                  + joiner.duelEngaged + ")")
            check(host.player.lockTarget === l && joiner.player.lockTarget === j
                  && host.player.duelFocus && joiner.player.duelFocus,
                  "each knight, locked on nothing, locks on it by itself, on its own screen (host "
                  + host.player.lockedOn + ", joiner " + joiner.player.lockedOn + ")")
            hostNet.leave()
            joinNet.leave()
        }],
        // Torn down before quitting: the game crashes when Qt quits with it
        // still up, and the crash's exit code would hide the result
        [300, () => { host.destroy(); joiner.destroy() }],
        [300, () => {
            console.log("[Watch] done,", failures, "failed")
            Qt.exit(failures)
        }]
    ]

    Timer {
        id: script
        property int i: 0
        property real waitedMs: 0
        interval: 20
        repeat: true
        onTriggered: {
            let step = bench.steps[i]
            waitedMs += interval
            let ready = typeof step[0] === "number" ? waitedMs >= step[0] : step[0]()
            if (!ready) {
                if (waitedMs > 20000) {
                    console.log("[Watch] FAIL step", i, "timed out")
                    Qt.exit(failures + 100)
                    stop()
                }
                return
            }
            waitedMs = 0
            i++
            if (i >= bench.steps.length) stop()
            step[1]()
        }
    }
}
