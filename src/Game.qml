import QtQuick
import Box2D
import Clayground.Common
import Clayground.Algorithm
import Clayground.World
import Clayground.Physics
import Clayground.GameController
import Clayground.Sound
import Clayground.Storage

ClayWorld2d {
    id: world

    // World configuration (fit world to viewport)
    pixelPerUnit: 55
    gravity: Qt.point(0, 0)  // Top-down, no gravity
    timeStep: 1/60.0
    anchors.fill: parent
    focus: true

    camera: ClayWorld2dCamera {
        id: gameCamera
        mode: ClayWorld2dCamera.LookAhead
        lookAheadFactor: 0.2
        smoothing: 3.0
    }

    // Dark background behind the world
    Rectangle { parent: world; anchors.fill: parent; color: "#1a1a2e"; z: -1 }

    // Global mute, toggled with M. The dojo starts silent so reloads while
    // developing stay quiet; a native or browser start plays.
    property bool muted: Clayground.runsInSandbox
    // The player's Music and Sound settings from the Esc menu, 0..1 in
    // steps of a tenth: every track and sound plays at its own volume
    // times one of them. Kept with the record (keys "musicVolume" and
    // "soundVolume"); M still mutes both
    property real musicVolume: 1
    property real soundVolume: 1
    function setVolume(which, value) {
        let v = Math.round(Math.max(0, Math.min(1, value)) * 10) / 10
        if (which === "music") {
            musicVolume = v
            records.set("musicVolume", String(v))
        } else {
            soundVolume = v
            records.set("soundVolume", String(v))
            // Heard at the new share, so the setting can be judged by ear
            volumeTick.play()
        }
    }
    // --- What a player would hear (issue #267) ---
    // With logSounds on, every sound the game plays in the world goes into
    // soundLog, muted or not, as {t, cue, what, pitch, dist, gain}: t the
    // seconds on the physics clock (physicsSeconds), cue the sound
    // factory's cue it plays (sound/cues.json, "sfx/punch_hitting"), what
    // the moment that sounds ("hit", "heavySwing", "scream"), pitch the
    // semitones off the cue's own, dist the wu from this knight to where it
    // sounds (0 for this knight's own, for another's the distance its gain
    // fades by, remoteGain()) and gain its share 0..1 before the volume
    // settings. musicTrace follows the songs the same way, {t, song, state,
    // segment, intensity, playing}: a row when the song, its state, its
    // segment or whether it plays changes, or its intensity has moved
    // musicTraceStep or reached 0 or 1. The menus' ticks are not in it.
    // A bench or the dojo reads both; clearSoundLog() starts them over
    property bool logSounds: false
    property var soundLog: []
    property var musicTrace: []
    readonly property real musicTraceStep: 0.05
    // Simulated seconds since the game started, or since a bench set it
    // to 0: a pause or a hit stop holds it
    property real physicsSeconds: 0
    function clearSoundLog() {
        soundLog = []
        musicTrace = []
        _traced = null
    }
    function logSound(cue, what, pitch, dist, gain) {
        if (!logSounds) return
        let r3 = v => Math.round(v * 1000) / 1000
        soundLog.push({ t: r3(physicsSeconds), cue: cue, what: what, pitch: pitch || 0,
                        dist: r3(Math.max(0, dist || 0)), gain: r3(gain === undefined ? 1 : gain) })
    }
    // The cue a player's source is, "../sound/sfx/dash.sfx.json" is
    // "sfx/dash"
    function cueOf(source) {
        let s = String(source)
        let i = s.lastIndexOf("sound/")
        return (i < 0 ? s : s.slice(i + 6)).replace(/\.sfx\.json$|\.song\.json$|\.wav$/, "")
    }
    // How far this knight is from x, y, and how far another knight is
    // whose sound plays at gain (remoteGain); 0 for this knight's own
    function _distTo(xWu, yWu) {
        return player && xWu !== undefined ? Math.hypot(xWu - player.xWu, yWu - player.yWu) : 0
    }
    function _gainDist(gain) {
        return gain === undefined || gain >= remoteMaxGain ? 0
            : (1 - gain / remoteMaxGain) * remoteHearingWu
    }
    property var _traced: null
    function _traceMusic() {
        if (!logSounds) return
        let song = levelType === "dungeon" ? (bossSong ? bossMusic : dungeonMusic) : villageMusic
        let row = { song: cueOf(song.source), state: song.state, segment: song.segment,
                    intensity: Math.round(song.intensity * 1000) / 1000, playing: song.playing }
        let was = _traced
        if (was && was.song === row.song && was.state === row.state && was.segment === row.segment
                && was.playing === row.playing
                && Math.abs(was.intensity - row.intensity) < musicTraceStep
                && !(row.intensity !== was.intensity && (row.intensity === 0 || row.intensity === 1)))
            return
        _traced = row
        row = Object.assign({ t: Math.round(physicsSeconds * 1000) / 1000 }, row)
        musicTrace.push(row)
    }
    function _loadVolumes() {
        let read = key => {
            let v = parseFloat(records.get(key, "1"))
            return isNaN(v) ? 1 : Math.max(0, Math.min(1, v))
        }
        musicVolume = read("musicVolume")
        soundVolume = read("soundVolume")
    }

    // Atmosphere layer (lighting, procedural ground, screen effects).
    // V toggles it for a before/after comparison.
    property bool fx: true

    // Audio — switches based on levelType. The music and the ambience
    // are the sound factory's cues (sound/cues.json), played live: the
    // songs by SongPlayer, the beds as recipes that cross into themselves
    AmbienceBed {
        id: dungeonAmbience
        source: "../sound/ambience/dungeon.sfx.json"
        level: muted ? 0 : 0.4 * musicVolume
    }

    // The dungeon's song follows the fight: its intensity is fightIntensity,
    // and while a room's lead is engaged it plays its duel part
    // (Balance.duel)
    SongMusic {
        id: dungeonMusic
        source: "../sound/music/dungeon.song.json"
        level: muted ? 0 : 0.3 * musicVolume
        intensity: world.fightIntensity
        state: world.duelEngaged ? "duel" : "flow"
    }

    // The Hollow Warden's song (issue #274) plays from the moment its
    // room shuts until it falls, in place of the dungeon's: its part one,
    // and two from the Warden's phase 2 on, moving on the next bar
    SongMusic {
        id: bossMusic
        source: "../sound/music/boss.song.json"
        level: muted ? 0 : 0.25 * musicVolume
        state: bossFight.phase === 2 ? "two" : "one"
    }
    readonly property bool bossSong: bossFight.fighting && levelType === "dungeon"
    onBossSongChanged: {
        if (bossSong) {
            dungeonMusic.halt()
            bossMusic.start()
        } else {
            bossMusic.halt()
            if (levelType === "dungeon" && screen === "game") dungeonMusic.start()
        }
    }
    // The songs' players, for a bench
    function bossSongPlayer() { return bossMusic }
    function dungeonMusicWanted() { return dungeonMusic.wanted }
    // Its phase 2's light
    readonly property bool bossLit: bossFight.fighting && bossFight.phase === 2

    AmbienceBed {
        id: villageAmbience
        source: "../sound/ambience/village.sfx.json"
        level: muted ? 0 : 0.4 * musicVolume
    }

    SongMusic {
        id: villageMusic
        source: "../sound/music/village.song.json"
        level: muted ? 0 : 0.35 * musicVolume * campSounds.musicShare
    }

    // --- The fight's intensity (Balance.music) ---
    // fightersNear counts the enemies within reach of this knight that
    // are after a knight, from their replicated aiState, so a joined
    // knight hears its own fight; fightIntensity eases towards
    // fightersNear / fullAt, up at rise and down at fall per second, and
    // is 0 out of a dungeon. It follows on the wall clock; with
    // followFightOnSteps on the physics steps instead, which a bench that
    // steps the world sets, so the same steps give the same music
    property int fightersNear: 0
    property real fightIntensity: 0
    // The room's lead in this knight's duel (Balance.duel): within reach
    // and after a knight - not patrolling, not halted, not watching its
    // room's other enemies fight (Balance.lead.watch) - from its
    // replicated lead and aiState, so a joined knight hears its own duel;
    // null when there is none
    property var duelLead: null
    readonly property bool duelEngaged: duelLead !== null
    // The duel pace a room's lead plays at (Balance.pace, issue #361): this
    // machine's, one of its steps by name, which the menu's "Duel pace"
    // row sets (setDuelPace, issue #362). playedDuelPace is the one the
    // leads play: in a session the host's on every screen
    // (session.hostDuelPace), else this machine's; duelPaceFactor is its
    // step's factor - 1 for a name it does not have
    property string duelPace: Balance.pace.standard
    readonly property string playedDuelPace: session.connected && !session.isHost
                                             && session.hostDuelPace !== ""
                                             ? session.hostDuelPace : duelPace
    readonly property real duelPaceFactor: {
        let s = Balance.pace.steps.find(p => p.name === playedDuelPace)
        return s ? s.factor : 1
    }
    // Whether this machine's duel pace is read from the record at the
    // start and kept there when the menu sets it (key "duelPace"): the
    // game's window does (Main.qml). A bench or the dojo plays at
    // Balance.pace.standard unless it sets the pace itself, and leaves the
    // pace stored on the machine as it was
    property bool keepsDuelPace: false
    // The menu's row: a step Balance.pace has, kept with the record when
    // keepsDuelPace; a joiner's menu plays the host's and sets nothing
    function setDuelPace(name) {
        if (session.connected && !session.isHost) return
        if (!Balance.pace.steps.some(p => p.name === name) || name === duelPace) return
        duelPace = name
        if (keepsDuelPace) records.set("duelPace", name)
        console.log("[Game] Duel pace:", name + (keepsDuelPace ? ", kept" : ""))
    }
    function _loadDuelPace() {
        if (!keepsDuelPace) return
        let name = records.get("duelPace", Balance.pace.standard)
        duelPace = Balance.pace.steps.some(p => p.name === name) ? name : Balance.pace.standard
        console.log("[Game] Duel pace kept:", duelPace)
    }
    // The host's pace is the party's: published as it hosts and on every
    // change
    onDuelPaceChanged: if (session.connected && session.isHost) session.publishDuelPace(duelPace)
    property bool followFightOnSteps: false
    readonly property bool _followingFight: levelType === "dungeon" && player !== null
    Timer {
        id: fightTimer
        interval: 100
        repeat: true
        running: world._followingFight && !world.followFightOnSteps
        onTriggered: world._followFight(interval / 1000)
        onRunningChanged: if (!running && !world.followFightOnSteps) world._stopFollowingFight()
    }
    function _stopFollowingFight() {
        fightersNear = 0
        fightIntensity = 0
        duelLead = null
    }
    function _followFight(dt) {
        let cfg = Balance.music, near = 0, lead = null
        if (player) {
            for (let e of enemies) {
                if (!e || e.destroyed) continue
                if (Math.hypot(e.xWu - player.xWu, e.yWu - player.yWu) > cfg.reach) continue
                if (cfg.engaged.indexOf(e.aiState) >= 0) near++
                if (e.lead && !lead && e.aiState !== "patrol" && e.aiState !== "idle"
                        && e.aiState !== "watch") lead = e
            }
        }
        fightersNear = near
        if (duelLead !== lead) duelLead = lead
        let goal = Math.min(1, near / cfg.fullAt)
        let step = (goal > fightIntensity ? cfg.rise : cfg.fall) * dt
        fightIntensity = goal > fightIntensity ? Math.min(goal, fightIntensity + step)
                                               : Math.max(goal, fightIntensity - step)
    }

    // The camp's near sounds, each at its source, and the music stepping
    // back while every knight rests (issue #147)
    CampSounds { id: campAudio; game: world; party: session }
    readonly property alias campSounds: campAudio

    onLevelTypeChanged: {
        if (levelType === "village") {
            dungeonAmbience.halt()
            dungeonMusic.halt()
            villageAmbience.start()
            villageMusic.start()
        } else {
            villageAmbience.halt()
            villageMusic.halt()
            dungeonAmbience.start()
            dungeonMusic.start()
        }
    }



    // The knight's and the creatures' sounds are the sound factory's cues
    // (sound/cues.json): a live cue plays from its recipe through an
    // SfxPlayer, transposed per play where it is pitched; a rendered one,
    // whose noise a transposition would not move, plays its render
    // through a Sound pitched as before
    SfxPlayer {
        id: impactSound
        source: "../sound/sfx/punch_hitting.sfx.json"
        volume: muted ? 0 : 0.7 * soundVolume
    }

    SfxPlayer {
        id: dashSound
        source: "../sound/sfx/dash.sfx.json"
        volume: muted ? 0 : 0.6 * soundVolume
    }

    // gain (0..1) is for sounds of another player's knight, see remoteGain()
    function playImpact(gain) {
        impactSound.play(gain === undefined ? 1 : gain)
        logSound("sfx/punch_hitting", "hit", 0, _gainDist(gain), gain)
    }

    SfxPlayer {
        id: deathBurstSound
        source: "../sound/sfx/burst.sfx.json"
        volume: muted ? 0 : 0.7 * soundVolume
    }

    Sound {
        id: swordSwingSound
        source: "../sound/sfx/sword_swing.wav"
        volume: muted ? 0 : 0.5 * soundVolume
    }

    function playDash(gain) {
        dashSound.play(gain === undefined ? 1 : gain)
        logSound("sfx/dash", "dash", 0, _gainDist(gain), gain)
    }

    // The shield's own sound: a metal clang, so a block never sounds like
    // a hit, and a perfect block brighter
    SfxPlayer {
        id: shieldClangSound
        source: "../sound/sfx/shield_clang.sfx.json"
        volume: muted ? 0 : 0.7 * soundVolume
    }
    function playBlock(gain, perfect) {
        let pitch = perfect ? Balance.perfectBlock.pitch : Balance.block.pitch
        shieldClangSound.play(gain === undefined ? 1 : gain, pitch)
        logSound("sfx/shield_clang", perfect ? "perfectBlock" : "block", pitch, _gainDist(gain), gain)
    }
    // A riposte landed (Balance.lead.riposte, issue #365): the shield's
    // clang, higher, on a player of its own so it rings over the block's
    SfxPlayer {
        id: riposteSound
        source: "../sound/sfx/shield_clang.sfx.json"
        volume: muted ? 0 : Balance.lead.riposte.volume * soundVolume
    }
    function playRiposte(gain) {
        let pitch = Balance.lead.riposte.pitch
        riposteSound.play(gain === undefined ? 1 : gain, pitch)
        logSound("sfx/shield_clang", "riposte", pitch, _gainDist(gain), gain)
    }

    function playSwordSwing(gain) {
        swordSwingSound.triggerOneShot(gain === undefined ? 1 : gain)
        logSound("sfx/sword_swing", "swing", 0, _gainDist(gain), gain)
    }
    // The charged swing: the swing sample pitched down, heavier
    function playHeavySwing(gain) {
        swordSwingSound.triggerNote(swordSwingSound.rootNote + Balance.heavy.swingPitch,
                                    gain === undefined ? 1 : gain)
        logSound("sfx/sword_swing", "heavySwing", Balance.heavy.swingPitch, _gainDist(gain), gain)
    }
    // The whirlwind: the swing sample pitched further down, a long spin,
    // The knight's footsteps (Balance.steps), only this node's own
    Sound {
        id: footstepSound
        source: "../sound/sfx/footstep.wav"
        volume: muted ? 0 : Balance.steps.volume * soundVolume
    }
    property int _foot: 0
    function playStep() {
        let p = Balance.steps.pitches
        let pitch = p[_foot++ % p.length]
        footstepSound.triggerNote(footstepSound.rootNote + pitch, 1)
        logSound("sfx/footstep", "step", pitch, 0, 1)
    }
    // and the knight's shout of a special move, a voiced line
    Sound {
        id: whirlShoutSound
        source: "../sound/voice/knight/whirl_shout.wav"
        volume: muted ? 0 : Balance.whirl.shoutVolume * soundVolume
    }
    function playWhirlwind(gain) {
        swordSwingSound.triggerNote(swordSwingSound.rootNote + Balance.whirl.swingPitch,
                                    gain === undefined ? 1 : gain)
        whirlShoutSound.triggerNote(whirlShoutSound.rootNote + Balance.whirl.shoutPitch,
                                    gain === undefined ? 1 : gain)
        logSound("sfx/sword_swing", "whirlwind", Balance.whirl.swingPitch, _gainDist(gain), gain)
        logSound("voice/knight/whirl_shout", "whirlShout", Balance.whirl.shoutPitch, _gainDist(gain), gain)
    }
    // The stun (Balance.stun, issue #318): the shield's bash, a cue of its
    // own
    SfxPlayer {
        id: stunSound
        source: "../sound/sfx/stun_bash.sfx.json"
        volume: muted ? 0 : Balance.stun.volume * soundVolume
    }
    function playStun(gain) {
        stunSound.play(gain === undefined ? 1 : gain)
        logSound("sfx/stun_bash", "stun", 0, _gainDist(gain), gain)
    }
    // The bolt (Balance.bolt, issue #319): its shot as it leaves the
    // knight, and its hit where it meets an enemy or, quieter, a wall
    SfxPlayer {
        id: boltShotSound
        source: "../sound/sfx/bolt_shot.sfx.json"
        volume: muted ? 0 : Balance.bolt.shotVolume * soundVolume
    }
    SfxPlayer {
        id: boltHitSound
        source: "../sound/sfx/bolt_hit.sfx.json"
        volume: muted ? 0 : Balance.bolt.hitVolume * soundVolume
    }
    function playBoltShot(gain) {
        boltShotSound.play(gain === undefined ? 1 : gain)
        logSound("sfx/bolt_shot", "boltShot", 0, _gainDist(gain), gain)
    }
    // At (xWu, yWu), gain as the hit's own
    function playBoltHit(gain, xWu, yWu) {
        boltHitSound.play(gain === undefined ? 1 : gain)
        logSound("sfx/bolt_hit", "boltHit", 0, _distTo(xWu, yWu), gain)
    }
    // A special's stronger version (Balance.combo, issue #320): a swell
    // over the special's own sound
    SfxPlayer {
        id: surgeSound
        source: "../sound/sfx/special_surge.sfx.json"
        volume: muted ? 0 : Balance.combo.volume * soundVolume
    }
    function playSurge(gain) {
        surgeSound.play(gain === undefined ? 1 : gain)
        logSound("sfx/special_surge", "surge", 0, _gainDist(gain), gain)
    }
    // The charge is full: a high tick
    SfxPlayer {
        id: chargeTickSound
        source: "../sound/sfx/menu_change.sfx.json"
        volume: muted ? 0 : 0.6 * soundVolume
    }
    function playChargeFull(gain) {
        chargeTickSound.play(gain === undefined ? 1 : gain, Balance.heavy.tickPitch)
        logSound("sfx/menu_change", "chargeFull", Balance.heavy.tickPitch, _gainDist(gain), gain)
    }

    // A Sound step in the Esc menu: the menu's tick at the new share
    SfxPlayer {
        id: volumeTick
        source: "../sound/sfx/menu_change.sfx.json"
        volume: muted ? 0 : 0.6 * soundVolume
    }
    // Gold picked up: a coin's clink, once however many drops it was
    SfxPlayer {
        id: coinSound
        source: "../sound/sfx/coin_pickup.sfx.json"
        volume: muted ? 0 : 0.5 * soundVolume
    }
    function _clink() {
        coinSound.play()
        logSound("sfx/coin_pickup", "gold", 0, 0, 1)
    }

    // The knight's own hurt: a low thud, never the punch of a sword
    SfxPlayer {
        id: hurtSound
        source: "../sound/sfx/knight_hurt.sfx.json"
        volume: muted ? 0 : 0.8 * soundVolume
    }
    function playHurt(gain) {
        hurtSound.play(gain === undefined ? 1 : gain)
        logSound("sfx/knight_hurt", "hurt", 0, _gainDist(gain), gain)
    }

    // The shield breaking at 0 mana, and the right button with no mana
    SfxPlayer {
        id: shieldBreakSound
        source: "../sound/sfx/shield_break.sfx.json"
        volume: muted ? 0 : 0.7 * soundVolume
    }
    function playShieldBreak(gain) {
        shieldBreakSound.play(gain === undefined ? 1 : gain)
        logSound("sfx/shield_break", "shieldBreak", 0, _gainDist(gain), gain)
    }
    SfxPlayer {
        id: shieldEmptySound
        source: "../sound/sfx/shield_empty.sfx.json"
        volume: muted ? 0 : 0.6 * soundVolume
    }
    function playShieldEmpty() {
        shieldEmptySound.play(1)
        logSound("sfx/shield_empty", "shieldEmpty", 0, 0, 1)
    }
    // A spike plate: its click is the menu's tick pitched down, its
    // spikes the swing pitched up (Balance.dungeon.spike...Pitch)
    function playPlateClick() {
        chargeTickSound.play(1, Balance.dungeon.spikeClickPitch)
        logSound("sfx/menu_change", "plateClick", Balance.dungeon.spikeClickPitch, 0, 1)
    }
    function playSpikesRise() {
        swordSwingSound.triggerNote(swordSwingSound.rootNote + Balance.dungeon.spikeRisePitch, 1)
        logSound("sfx/sword_swing", "spikesRise", Balance.dungeon.spikeRisePitch, 0, 1)
    }
    // A vein (Balance.deep): the pickaxe's chink on the stone, a clean
    // strike's tink, the stone's crumble as it splits and the gem's chime,
    // the tink once for each of its notes. veinSounds lists the last
    // veinSoundsKept of them as they play, "chink", "tink+4" or
    // "crumble", muted too, and veinSoundCount counts them all, for the
    // benches; a new level starts the list over. They are the sound
    // factory's cues (sound/cues.json), played live from their recipes,
    // the chink and the tink transposed per play
    SfxPlayer {
        id: chinkSound
        source: "../sound/sfx/deep_chink.sfx.json"
        volume: muted ? 0 : Balance.deep.chinkVolume * soundVolume
    }
    SfxPlayer {
        id: tinkSound
        source: "../sound/sfx/deep_tink.sfx.json"
        volume: muted ? 0 : Balance.deep.tinkVolume * soundVolume
    }
    SfxPlayer {
        id: crumbleSound
        source: "../sound/sfx/deep_crumble.sfx.json"
        volume: muted ? 0 : Balance.deep.crumbleVolume * soundVolume
    }
    property var veinSounds: []
    property int veinSoundCount: 0
    readonly property int veinSoundsKept: 12
    function _heard(name) {
        veinSounds = veinSounds.slice(1 - veinSoundsKept).concat([name])
        veinSoundCount++
    }
    function playChink(pitch) {
        chinkSound.play(1, pitch)
        logSound("sfx/deep_chink", "chink", pitch, 0, 1)
        _heard("chink" + (pitch ? (pitch > 0 ? "+" : "") + pitch : ""))
    }
    function playTink(pitch, gain) {
        tinkSound.play(gain === undefined ? 1 : gain, pitch)
        logSound("sfx/deep_tink", "tink", pitch, 0, gain)
        _heard("tink+" + pitch)
    }
    // gain 1 when left out; the last one played is crumbleGain
    property real crumbleGain: 0
    function playCrumble(gain) {
        crumbleGain = gain === undefined ? 1 : gain
        crumbleSound.play(crumbleGain)
        logSound("sfx/deep_crumble", "crumble", 0, 0, crumbleGain)
        _heard("crumble")
    }
    property var _chimeLeft: []
    function playChime() {
        _chimeLeft = Balance.deep.chime.slice()
        _chimeNext()
        chimeTimer.restart()
    }
    function _chimeNext() {
        if (_chimeLeft.length === 0) chimeTimer.stop()
        else playTink(_chimeLeft.shift())
    }
    Timer {
        id: chimeTimer
        interval: Balance.deep.chimeGap * 1000
        repeat: true
        onTriggered: world._chimeNext()
    }
    // A spawn hole (Balance.deep.hole): the rumble as it wakes and as a
    // creature crawls out, the groan as its eyes open, the crumble as it
    // closes, quieter the further it is from the knight. holeSounds lists
    // the last veinSoundsKept of them as they play, "rumble", "groan" or
    // "crumble", muted too, and holeSoundCount counts them all, for the
    // benches; a new level starts the list over. All three play live from
    // their recipes (sound/cues.json)
    SfxPlayer {
        id: rumbleSound
        source: "../sound/sfx/deep_rumble.sfx.json"
        volume: muted ? 0 : Balance.deep.hole.rumbleVolume * soundVolume
    }
    SfxPlayer {
        id: groanSound
        source: "../sound/sfx/deep_groan.sfx.json"
        volume: muted ? 0 : Balance.deep.hole.groanVolume * soundVolume
    }
    property var holeSounds: []
    property int holeSoundCount: 0
    function playHoleSound(name, h) {
        let cfg = Balance.deep.hole, gain = 1, dist = 0
        if (player && h) {
            let c = _knightCentre()
            dist = Math.hypot(h.mouthXWu - c.x, h.mouthYWu - c.y)
            gain = Math.max(cfg.quietest, 1 - dist / cfg.hearReach)
        }
        if (name === "rumble") rumbleSound.play(gain)
        else if (name === "groan") groanSound.play(gain)
        else crumbleSound.play(gain)
        logSound(name === "rumble" ? "sfx/deep_rumble" : name === "groan" ? "sfx/deep_groan"
                 : "sfx/deep_crumble", "hole" + name[0].toUpperCase() + name.slice(1), 0, dist, gain)
        holeSounds = holeSounds.slice(1 - veinSoundsKept).concat([name])
        holeSoundCount++
    }

    // How loud another knight is at xWu/yWu: never as loud as your own
    // knight, and fading to silence about a screen away from you
    readonly property real remoteMaxGain: 0.5
    readonly property real remoteHearingWu: 14
    function remoteGain(xWu, yWu) {
        if (!player) return remoteMaxGain
        let dx = xWu - player.xWu, dy = yWu - player.yWu
        let d = Math.sqrt(dx * dx + dy * dy)
        return remoteMaxGain * Math.max(0, 1 - d / remoteHearingWu)
    }

    // xWu, yWu: where it sounds, the knight's own place when left out;
    // pitch: semitones off the burst's own, a kill chain's step
    function playDeathBurst(xWu, yWu, pitch) {
        deathBurstSound.play(1, pitch || 0)
        logSound("sfx/burst", "death", pitch || 0, _distTo(xWu, yWu), 1)
    }

    Sound {
        id: spitterSound
        source: "../sound/sfx/spitter.wav"
        volume: muted ? 0 : 0.6 * soundVolume
    }

    function playSpitShot(xWu, yWu) {
        spitterSound.play()
        logSound("sfx/spitter", "shot", 0, _distTo(xWu, yWu), 1)
    }

    // A slinger's metal ball (Balance.ball, issue #322): its shot as it
    // leaves, a clank for every wall it bounces off, and the same clank
    // lower where it falls; each fading with the distance from this knight
    SfxPlayer {
        id: ballShotSound
        source: "../sound/sfx/ball_shot.sfx.json"
        volume: muted ? 0 : Balance.ball.shotVolume * soundVolume
    }
    SfxPlayer {
        id: ballBounceSound
        source: "../sound/sfx/ball_bounce.sfx.json"
        volume: muted ? 0 : Balance.ball.bounceVolume * soundVolume
    }
    function _gainAt(xWu, yWu) {
        if (!player || xWu === undefined) return 1
        return Math.max(0, 1 - _distTo(xWu, yWu) / remoteHearingWu)
    }
    function playBallShot(xWu, yWu) {
        let gain = _gainAt(xWu, yWu)
        if (gain <= 0) return
        ballShotSound.play(gain)
        logSound("sfx/ball_shot", "ballShot", 0, _distTo(xWu, yWu), gain)
    }
    // what: "bounce" off a wall, "fall" where it falls (Balance.ball.fallPitch)
    function playBallBounce(xWu, yWu, what) {
        let gain = _gainAt(xWu, yWu)
        if (gain <= 0) return
        let pitch = what === "fall" ? Balance.ball.fallPitch : 0
        gain *= what === "fall" ? 0.7 : 1
        ballBounceSound.play(gain, pitch)
        logSound("sfx/ball_bounce", what || "bounce", pitch, _distTo(xWu, yWu), gain)
    }

    // A critter squashed under a knight's foot (Balance.critters, issue
    // #324): a crunch, pitched by its kind, fading with the distance from
    // this knight
    SfxPlayer {
        id: critterSquashSound
        source: "../sound/sfx/critter_squash.sfx.json"
        volume: muted ? 0 : Balance.critters.squashVolume * soundVolume
    }
    function playCritterSquash(xWu, yWu, kind) {
        let gain = _gainAt(xWu, yWu)
        if (gain <= 0) return
        let k = Balance.critters.kinds[kind]
        let pitch = k ? k.pitch : 0
        critterSquashSound.play(gain, pitch)
        logSound("sfx/critter_squash", kind || "squash", pitch, _distTo(xWu, yWu), gain)
    }

    // A tough enemy winds up a crushing blow: a low growl, the spitter's
    // sample pitched down, fading with the distance from this knight
    Sound {
        id: growlSound
        source: "../sound/sfx/spitter.wav"
        volume: muted ? 0 : 0.8 * soundVolume
    }
    function playCrushGrowl(xWu, yWu) {
        let gain = 1
        if (player) {
            let dx = xWu - player.xWu, dy = yWu - player.yWu
            gain = Math.max(0, 1 - Math.sqrt(dx * dx + dy * dy) / remoteHearingWu)
        }
        if (gain > 0) {
            growlSound.triggerNote(growlSound.rootNote + Balance.crush.growlPitch, gain)
            logSound("sfx/spitter", "growl", Balance.crush.growlPitch, _distTo(xWu, yWu), gain)
        }
    }

    // A grunt or a guardian winds up its lunge: a goblin's scream, pitched
    // by its tier (Balance.scream), fading as the growl does
    SfxPlayer {
        id: screamSound
        source: "../sound/sfx/goblin_scream.sfx.json"
        volume: muted ? 0 : Balance.scream.volume * soundVolume
    }
    function playScream(xWu, yWu, tier) {
        let gain = 1
        if (player) {
            let dx = xWu - player.xWu, dy = yWu - player.yWu
            gain = Math.max(0, 1 - Math.sqrt(dx * dx + dy * dy) / remoteHearingWu)
        }
        let pitch = Balance.scream.tierPitch[Math.max(0, Math.min(2, tier))] || 0
        if (gain > 0) {
            screamSound.play(gain, pitch)
            logSound("sfx/goblin_scream", "scream", pitch, _distTo(xWu, yWu), gain)
        }
    }

    // The Hollow Warden winds up ("windUp") or strikes ("strike"): its own
    // toll, pitched by Balance.boss.toll, fading as the scream does
    SfxPlayer {
        id: wardenTollSound
        source: "../sound/sfx/warden_toll.sfx.json"
        volume: muted ? 0 : Balance.boss.toll.volume * soundVolume
    }
    function playWardenToll(xWu, yWu, what) {
        let gain = 1
        if (player) {
            let dx = xWu - player.xWu, dy = yWu - player.yWu
            gain = Math.max(0, 1 - Math.sqrt(dx * dx + dy * dy) / remoteHearingWu)
        }
        let pitch = what === "strike" ? Balance.boss.toll.strike : Balance.boss.toll.windUp
        if (gain > 0) {
            wardenTollSound.play(gain, pitch)
            logSound("sfx/warden_toll", what, pitch, _distTo(xWu, yWu), gain)
        }
    }

    // A room's lead spots the knight: its growl, fading as the scream does
    // (Balance.duel)
    SfxPlayer {
        id: leadGrowlSound
        source: "../sound/sfx/lead_growl.sfx.json"
        volume: muted ? 0 : Balance.duel.growlVolume * soundVolume
    }
    function playLeadGrowl(xWu, yWu) {
        let gain = 1
        if (player) {
            let dx = xWu - player.xWu, dy = yWu - player.yWu
            gain = Math.max(0, 1 - Math.sqrt(dx * dx + dy * dy) / remoteHearingWu)
        }
        if (gain > 0) {
            leadGrowlSound.play(gain)
            logSound("sfx/lead_growl", "growl", 0, _distTo(xWu, yWu), gain)
        }
    }
    // A room's lead retreats after its string: its growl, higher and
    // softer (Balance.lead.retreat), fading as the growl does
    SfxPlayer {
        id: leadRetreatSound
        source: "../sound/sfx/lead_growl.sfx.json"
        volume: muted ? 0 : Balance.lead.retreat.volume * soundVolume
    }
    function playLeadRetreat(xWu, yWu) {
        let gain = _gainAt(xWu, yWu)
        if (gain <= 0) return
        let pitch = Balance.lead.retreat.pitch
        leadRetreatSound.play(gain, pitch)
        logSound("sfx/lead_growl", "retreat", pitch, _distTo(xWu, yWu), gain)
    }

    // The dungeon song's sting (Balance.duel): for a parry or a perfect
    // block of this knight in a duel, and an opening of a lead within its
    // reach; on the song's next beat, one in stingGap seconds of the
    // physics clock, so a parry that opens the lead stings once
    property real _stungAt: -1
    function playSting() {
        if (!dungeonMusic.playing) return
        if (_stungAt >= 0 && physicsSeconds - _stungAt < Balance.duel.stingGap
                && physicsSeconds >= _stungAt) return
        _stungAt = physicsSeconds
        dungeonMusic.playStinger("sting")
        logSound("music/dungeon", "sting", 0, 0, 1)
    }
    // A lead opened, on this screen (Enemy.opening): within this knight's
    // reach the sting and the slow motion
    function leadOpened(enemy) {
        if (!player || !enemy) return
        if (Math.hypot(enemy.xWu - player.xWu, enemy.yWu - player.yWu) > Balance.music.reach) return
        playSting()
        // ClayWorld2d's slow motion counts the physics clock, so a pause
        // holds it and a bench that steps the world sees it end on the same
        // step every run. In a session (hitStopMode "view") it slows the
        // picture, not the simulation the others share
        slowMotion(Balance.duel.slowTime * 1000, Balance.duel.slowScale)
    }

    // The NPCs' greetings are voiced lines of the sound factory
    // (sound/voice/npc_greetings.voice.json), each a cue of
    // sound/cues.json: an NPC's greetingSound names it,
    // "voice/npc_greetings/innkeeper_greeting". Its render plays and the
    // dialogue panel moves the speaker's mouth from the line's viseme cues
    // beside the render
    Sound {
        id: innkeeperGreeting
        source: "../sound/voice/npc_greetings/innkeeper_greeting.wav"
        volume: muted ? 0 : 0.8 * soundVolume
    }
    Sound {
        id: blacksmithGreeting
        source: "../sound/voice/npc_greetings/blacksmith_greeting.wav"
        volume: muted ? 0 : 0.8 * soundVolume
    }
    Sound {
        id: witchGreeting
        source: "../sound/voice/npc_greetings/witch_greeting.wav"
        volume: muted ? 0 : 0.8 * soundVolume
    }
    readonly property var _greetings: ({
        "voice/npc_greetings/innkeeper_greeting": innkeeperGreeting,
        "voice/npc_greetings/blacksmith_greeting": blacksmithGreeting,
        "voice/npc_greetings/witch_greeting": witchGreeting
    })

    function playNpcGreeting(cue) {
        let greeting = _greetings[cue]
        if (!greeting) return
        greeting.play()
        logSound(cue, "greeting", 0, 0, 1)
        dialoguePanel.lipSync(Qt.resolvedUrl("../sound/" + cue + ".visemes.json"))
    }

    // The Hollow Warden's words (Balance.boss.lines, issue #323): voiced
    // lines of the sound factory (sound/voice/warden.voice.json), each a
    // cue "voice/warden/<id>" of sound/cues.json. It has no mouth, so
    // nothing reads their viseme cues
    Sound {
        id: wardenGates1
        source: "../sound/voice/warden/gates_1.wav"
        volume: muted ? 0 : Balance.boss.lineVolume * soundVolume
    }
    Sound {
        id: wardenFall1
        source: "../sound/voice/warden/fall_1.wav"
        volume: muted ? 0 : Balance.boss.lineVolume * soundVolume
    }
    Sound {
        id: wardenGates2
        source: "../sound/voice/warden/gates_2.wav"
        volume: muted ? 0 : Balance.boss.lineVolume * soundVolume
    }
    Sound {
        id: wardenFall2
        source: "../sound/voice/warden/fall_2.wav"
        volume: muted ? 0 : Balance.boss.lineVolume * soundVolume
    }
    Sound {
        id: wardenGates3
        source: "../sound/voice/warden/gates_3.wav"
        volume: muted ? 0 : Balance.boss.lineVolume * soundVolume
    }
    Sound {
        id: wardenFall3
        source: "../sound/voice/warden/fall_3.wav"
        volume: muted ? 0 : Balance.boss.lineVolume * soundVolume
    }
    Sound {
        id: wardenGatesLater
        source: "../sound/voice/warden/gates_later.wav"
        volume: muted ? 0 : Balance.boss.lineVolume * soundVolume
    }
    Sound {
        id: wardenFallLater
        source: "../sound/voice/warden/fall_later.wav"
        volume: muted ? 0 : Balance.boss.lineVolume * soundVolume
    }
    readonly property var _wardenLines: ({
        "gates_1": wardenGates1, "fall_1": wardenFall1,
        "gates_2": wardenGates2, "fall_2": wardenFall2,
        "gates_3": wardenGates3, "fall_3": wardenFall3,
        "gates_later": wardenGatesLater, "fall_later": wardenFallLater
    })
    // The line of the Warden's appearance n (0 at the first boss depth)
    // for when, "gates" or "fall": {id, text}; past the table's last pair
    // the last one
    function wardenLine(n, when) {
        let lines = Balance.boss.lines
        return lines[Math.max(0, Math.min(lines.length - 1, n))][when]
    }
    // The Warden says its line id: every screen plays its own
    function playWardenLine(id) {
        let line = _wardenLines[id]
        if (!line) return
        line.play()
        logSound("voice/warden/" + id, "wardenLine", 0, 0, 1)
    }

    // Apply screen shake via transform on room
    transform: Translate { x: _shakeOffsetX; y: _shakeOffsetY }

    // World bounds (in world units) - portrait orientation
    xWuMax: 100
    yWuMax: 100

    // Debug visualization
    debugPhysics: false
    property bool debugBehavior: false
    property bool debugMechanics: false
    property bool fightRoomActive: false
    property real _fightRoomCx: 0
    property real _fightRoomCy: 0

    canvas.showDebugInfo: false

    // Screen shake
    property real _shakeIntensity: 0
    property real _shakeOffsetX: 0
    property real _shakeOffsetY: 0

    Timer {
        id: shakeTimer
        interval: 30
        repeat: true
        running: _shakeIntensity > 0.5
        onTriggered: {
            _shakeOffsetX = (Math.random() * 2 - 1) * _shakeIntensity
            _shakeOffsetY = (Math.random() * 2 - 1) * _shakeIntensity
            _shakeIntensity *= 0.7
            if (_shakeIntensity <= 0.5) {
                _shakeOffsetX = 0
                _shakeOffsetY = 0
                _shakeIntensity = 0
            }
        }
    }

    function shake(intensity) {
        _shakeIntensity = Math.max(_shakeIntensity, intensity)
    }

    // --- Impact feedback --------------------------------------------------
    // Every hit in the game reports here, so how a fight feels is tuned in
    // one place. With fx off it falls back to the original shake only.
    //   kind: enemyHit, heavyHit, enemyBlocked, enemyDeath, chainKill (a death
    //         that chains, killLanded), playerHit, playerBlocked,
    //         perfectBlock, crushBlow, parry, whirlwind, stun (the
    //         knight's shield bash, Balance.stun, at its centre),
    //         projectileHit, projectileDeflected, projectileBurst
    //   (x, y): where it happened; (dx, dy): direction the blow travelled
    //   color: the struck thing's colour (shards and stains)
    //   local: false for another player's hit (default true)
    //   links: a chainKill's links, its burst's size (Balance.chain)
    // Its world part (sparks, shards, rings, stains) belongs to the place
    // of the hit and shows on every screen; its screen part (shake, kick,
    // hit-stop, flash) only on the screen of whoever hit or was hit. A local
    // hit goes out to the others, who draw its world part only.
    function impact(kind, x, y, dx, dy, color, local, links) {
        let len = Math.sqrt(dx * dx + dy * dy)
        let nx = len > 0.001 ? dx / len : 0
        let ny = len > 0.001 ? dy / len : 0
        _impactWorld(kind, x, y, nx, ny, color, links)
        if (local === false) return
        _impactScreen(kind, nx, ny)
        session.sendImpact(kind, x, y, dx, dy, color, links)
    }

    // The particles of a kill's burst, its chain's links-th: one link (or
    // none given) is a kill's own, each link past it adds to it
    // (Balance.chain.burstLinks, burstShards, burstSparks, burstRing)
    // The last kill's burst this screen drew, for a bench
    property var lastDeathBurst: null
    function deathBurst(links) {
        let c = Balance.chain
        let past = Math.max(0, Math.min(links || 1, c.burstLinks) - 1)
        return { shards: 12 + past * c.burstShards, sparks: 10 + past * c.burstSparks,
                 ring: 1.6 + past * c.burstRing }
    }

    function _impactWorld(kind, x, y, nx, ny, color, links) {
        if (!fx) {
            if (kind === "enemyDeath" || kind === "chainKill") spawnDeathParticles(x, y)
            else if (kind === "parry") spawnParryEffect(x, y)
            else if (kind === "projectileDeflected") spawnDeflectParticles(x, y)
            else if (kind === "projectileBurst") spawnSpitParticles(x, y)
            return
        }
        switch (kind) {
        case "enemyHit":
            spawnSparks(x - nx * 0.3, y - ny * 0.3, nx, ny, 7, "#FFE6A0")
            spawnShards(x, y, nx, ny, 4, color, 0.2)
            break
        case "heavyHit":
            spawnSparks(x - nx * 0.3, y - ny * 0.3, nx, ny, Balance.heavy.sparks, Balance.heavy.glow)
            spawnShards(x, y, nx, ny, 6, color, 0.24)
            spawnRing(x, y, Balance.heavy.glow)
            break
        case "enemyBlocked":
            spawnSparks(x - nx * 0.45, y - ny * 0.45, -nx, -ny, 9, "#FFB060")
            break
        case "enemyDeath":
        case "chainKill": {
            let burst = deathBurst(kind === "chainKill" ? links : 1)
            lastDeathBurst = burst
            spawnShards(x, y, nx, ny, burst.shards, color, 0.3)
            spawnSparks(x, y, nx, ny, burst.sparks, Qt.lighter(color, 1.6))
            spawnRing(x, y, Qt.lighter(color, 1.4), burst.ring)
            spawnStain(x, y, color)
            break
        }
        case "playerHit":
            spawnShards(x, y, nx, ny, 5, "#7AB8D4", 0.18)
            break
        case "playerBlocked":
            spawnSparks(x, y, -nx, -ny, Balance.block.sparks, "#CFEFFF")
            break
        case "perfectBlock":
            spawnSparks(x, y, -nx, -ny, Balance.perfectBlock.sparks, "#FFFFFF")
            spawnRing(x, y, "#BFE6FF")
            break
        case "crushBlow":
            // The held shield broken: sparks and its shards along the blow
            spawnSparks(x, y, nx, ny, Balance.crush.sparks, Balance.crush.glow)
            spawnShards(x, y, nx, ny, 6, "#9AA4AC", 0.2)
            break
        case "parry":
            spawnSparks(x, y, nx, ny, 14, "#FFE066")
            spawnRing(x, y, "#FFD700")
            break
        case "whirlwind":
            // The spin starts: a ring round the knight, sparks along the dash
            spawnSparks(x, y, nx, ny, Balance.whirl.sparks, Balance.whirl.glow)
            spawnRing(x, y, Balance.whirl.glow)
            break
        case "stun":
            // The shield's bash (Balance.stun): from the knight's centre a
            // ring out to the stun's reach and sparks all round
            for (let k = 0; k < 4; k++)
                spawnSparks(x, y, Math.cos(k * Math.PI / 2), Math.sin(k * Math.PI / 2),
                            Math.ceil(Balance.stun.sparks / 4), Balance.stun.rimColor)
            spawnRing(x, y, Balance.stun.color, Balance.stun.reach)
            spawnRing(x, y, Balance.stun.rimColor)
            break
        case "stunStrong":
            // The stronger stun (Balance.combo.stun): out to its reach, in
            // the combo's colour, with a ring of the stun's own inside it
            for (let k = 0; k < 8; k++)
                spawnSparks(x, y, Math.cos(k * Math.PI / 4), Math.sin(k * Math.PI / 4),
                            Math.ceil(Balance.stun.sparks / 4), Balance.stun.rimColor)
            spawnRing(x, y, Balance.combo.color, Balance.combo.stun.reach)
            spawnRing(x, y, Balance.stun.color, Balance.stun.reach)
            spawnRing(x, y, Balance.stun.rimColor)
            break
        case "surge":
            // A special's stronger version went off (Balance.combo): a ring
            // and sparks all round the knight
            for (let k = 0; k < 6; k++)
                spawnSparks(x, y, Math.cos(k * Math.PI / 3), Math.sin(k * Math.PI / 3),
                            Math.ceil(Balance.combo.sparks / 6), Balance.combo.color)
            spawnRing(x, y, Balance.combo.color, Balance.combo.ring)
            break
        case "projectileHit":
        case "projectileBurst":
            spawnShards(x, y, nx, ny, 5, "#8EBB5A", 0.1)
            break
        case "projectileDeflected":
            spawnSparks(x, y, -nx, -ny, 8, "#A0D8F0")
            break
        }
    }

    function _impactScreen(kind, nx, ny) {
        if (!fx) {
            let legacyShake = {enemyHit: 1.5, heavyHit: 2, enemyBlocked: 0.5, playerHit: 3,
                               playerBlocked: 1, perfectBlock: 1, crushBlow: 3, whirlwind: 1.5, stun: 1,
                               stunStrong: 1.5, surge: 0.5,
                               projectileHit: 1, projectileDeflected: 0.5}[kind] || 0
            if (legacyShake > 0) shake(legacyShake)
            return
        }
        switch (kind) {
        case "enemyHit":
            _trauma(0.22); _kick(nx * 0.12, ny * 0.12); _freeze(55)
            break
        case "heavyHit":
            _trauma(Balance.heavy.trauma)
            _kick(nx * Balance.heavy.kick, ny * Balance.heavy.kick)
            _freeze(Balance.heavy.freeze * 1000)
            break
        case "enemyBlocked":
            _trauma(0.12); _freeze(30)
            break
        case "enemyDeath":
            _trauma(0.4); _kick(nx * 0.2, ny * 0.2); _freeze(90)
            break
        case "chainKill":
            // A kill chained to the last one: crunchier, longer the longer
            // the chain (Balance.chain)
            _trauma(Balance.chain.trauma); _kick(nx * 0.2, ny * 0.2)
            _freeze(chainFreeze(chainLinks) * 1000, Balance.chain.freezeScale)
            chainStops++
            break
        case "playerHit":
            _trauma(0.5); _kick(nx * 0.25, ny * 0.25); _freeze(75)
            if (screenFx) screenFx.hurt()
            break
        case "playerBlocked":
            // A block is a success: a short freeze and a kick sell that the
            // shield took it, still well below a hit's
            _trauma(Balance.block.trauma)
            _kick(nx * Balance.block.kick, ny * Balance.block.kick)
            _freeze(Balance.block.freeze * 1000)
            break
        case "perfectBlock":
            _trauma(Balance.perfectBlock.trauma)
            _freeze(Balance.perfectBlock.freeze * 1000, Balance.perfectBlock.freezeScale)
            if (screenFx) screenFx.perfectBlock()
            break
        case "crushBlow":
            // Worse than a hit: the shield is gone with it
            _trauma(Balance.crush.trauma)
            _kick(nx * Balance.crush.kick, ny * Balance.crush.kick)
            _freeze(Balance.crush.freeze * 1000)
            if (screenFx) screenFx.hurt()
            break
        case "parry":
            _trauma(0.3); _freeze(140, 0.12)
            if (screenFx) screenFx.parry()
            break
        case "whirlwind":
            _trauma(Balance.whirl.trauma)
            _kick(nx * Balance.whirl.kick, ny * Balance.whirl.kick)
            break
        case "stun":
            _trauma(Balance.stun.trauma)
            break
        case "stunStrong":
            _trauma(Balance.combo.trauma)
            break
        case "projectileDeflected":
            _trauma(0.12)
            break
        // projectileHit: the player's own playerHit carries the shake
        }
    }


    function _trauma(t) {
        if (gameCamera.addTrauma) gameCamera.addTrauma(t)
        else shake(t * 6)
    }
    function _kick(dxWu, dyWu) {
        if (gameCamera.kick) gameCamera.kick(dxWu, dyWu)
    }
    function _freeze(ms, scale) {
        if (world.hitStop) world.hitStop(ms, scale === undefined ? 0 : scale)
    }

    Component { id: fxParticleComp; FxParticle {} }
    Component { id: stainComp; Stain {} }

    // Fragments of the struck shape, thrown along the blow
    function spawnShards(x, y, nx, ny, count, color, sizeWu) {
        for (let i = 0; i < count; i++) {
            let a = Math.atan2(ny, nx) + (Math.random() - 0.5) * 2.2
            let speed = 3 + Math.random() * 5
            fxParticleComp.createObject(world.room, {
                xWu: x, yWu: y,
                velX: Math.cos(a) * speed, velY: Math.sin(a) * speed,
                sizeWu: sizeWu * (0.6 + Math.random() * 0.8),
                color: Qt.darker(color, 0.9 + Math.random() * 0.5),
                lifetime: 420 + Math.random() * 300,
                spin: (Math.random() - 0.5) * 720,
                pixelPerUnit: world.pixelPerUnit
            })
        }
    }

    // Bright streaks flying off the point of contact
    function spawnSparks(x, y, nx, ny, count, color) {
        for (let i = 0; i < count; i++) {
            let a = Math.atan2(ny, nx) + (Math.random() - 0.5) * 2.6
            let speed = 6 + Math.random() * 7
            fxParticleComp.createObject(glowParent(), {
                xWu: x, yWu: y,
                velX: Math.cos(a) * speed, velY: Math.sin(a) * speed,
                sizeWu: 0.08, stretch: 4 + Math.random() * 4,
                color: color, lifetime: 180 + Math.random() * 160,
                shrinkTo: 0.1, z: 5,
                pixelPerUnit: world.pixelPerUnit
            })
        }
    }

    Component {
        id: ringComp
        Rectangle {
            id: _ring
            property real pixelPerUnit: 1
            property real xWu: 0
            property real yWu: 0
            property real rWu: 0.2
            // The radius it grows to
            property real toWu: 1.6
            width: rWu * 2 * pixelPerUnit
            height: width
            radius: width / 2
            x: xWu * pixelPerUnit - width / 2
            y: (parent ? parent.height : 0) - yWu * pixelPerUnit - height / 2
            color: "transparent"
            border.width: Math.max(1, 0.08 * pixelPerUnit * (1 - opacity * 0.3))
            z: 5
            ParallelAnimation {
                running: true
                NumberAnimation { target: _ring; property: "rWu"; to: _ring.toWu; duration: 280; easing.type: Easing.OutCubic }
                NumberAnimation { target: _ring; property: "opacity"; from: 0.9; to: 0; duration: 280 }
                onFinished: _ring.destroy()
            }
        }
    }
    // A ring growing from (x, y) to toWu wu, 1.6 without it
    function spawnRing(x, y, color, toWu) {
        let r = ringComp.createObject(glowParent(), {
            xWu: x, yWu: y, pixelPerUnit: world.pixelPerUnit, toWu: toWu === undefined ? 1.6 : toWu
        })
        if (r) r.border.color = color
    }

    // Stains persist for the level; the oldest go once there are many
    property var stains: []
    function spawnStain(x, y, color) {
        let s = stainComp.createObject(world.room, {
            xWu: x, yWu: y,
            color: Qt.darker(color, 1.7),
            sizeWu: 0.8 + Math.random() * 0.5,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            visible: Qt.binding(() => world.fx)
        })
        stains.push(s)
        dungeonObjects.push(s)
        while (stains.length > 60) {
            let old = stains.shift()
            try { if (old) old.destroy() } catch (err) {}
        }
    }

    // Screen state: "title", "lobby", "game"
    property string screen: "title"
    // Why the title is up, when it was not the player's choice (the host
    // was lost); gone once the title is left
    property string titleMessage: ""

    // Co-op: the connection, the lobby and the remote players
    Session {
        id: session
        z: 5000
        world: world
        player: world.player
        inGame: screen === "game"
        showLobby: screen === "lobby"
        muted: world.muted
        soundVolume: world.soundVolume
        playerName: world.playerName
        recordLine: world.recordLine
        // The host's run, from its start or, on a node that joins late,
        // at the level the host plays
        onStarted: (seed, level, position, next, knights, dm) => {
            world._takeRun(session.runOf(seed, level, position, next, knights, dm))
            screen = "game"
        }
        onLevelChanged: (newIndex, position, next, knights, dm) =>
            _applyLevelChange(newIndex, {pos: position, next: next, knights: knights, master: dm || null})
        onWentAgain: (seed, position, knights, dm) => _startRun(seed, position, knights, dm)
        onLiftReceived: (fromId) => _rise("lift")
        onRecordBroken: (banner) => _hostRecordBroken(banner)
        onNameEdited: (name) => world.playerName = name
        onAdvanceRequested: _hostAdvanceLevel()
        onArrivalReported: (fromId, seed, level, picked) => _introArrival(fromId, seed, level, picked)
        onLobbyStartRequested: _startMultiplayerGame()
        onLobbyLeft: screen = "title"
        onImpactReceived: (kind, x, y, dx, dy, color, links) => {
            if (screen === "game") impact(kind, x, y, dx, dy, color, false, links)
        }
        onEnemySpawned: (objectId, props) => _makeEnemy(props, objectId)
        onEnemyDespawned: (objectId) => _dropEnemy(objectId)
        onEnemyBlowReceived: (fromId, blow) => {
            let e = _enemyById[blow.id]
            if (!e || e.destroyed) return
            if (blow.kind === "damage")
                e.takeRemoteBlow(blow.amount, blow.x, blow.y, fromId, blow.heavy === true, blow.opens || "",
                                 blow.spare === true, blow.whole === true)
            else if (blow.kind === "stagger") e.stagger(blow.seconds)
            else if (blow.kind === "open") e.open(blow.cause)
            else if (blow.kind === "met") e.strikeMet(blow.result)
            else if (blow.kind === "push") e.shove(blow.dx, blow.dy, blow.speed)
            else if (blow.kind === "stun") e.stun(blow.seconds)
        }
        onKnightBlowReceived: (blow) => _holdKnightBlow(blow)
        onPartyChanged: _checkPartyDown()
        onRunEnded: _endPartyRun()
        onPlayerLeft: (nodeId) => _dropKnight(nodeId)
        onHostLost: (message) => {
            console.log("[Game]", message, "- back to the title")
            backToTitle()
            titleMessage = message
        }
        onEnemyKillReceived: (kill) => {
            let e = _enemyById[kill.id]
            if (e) e.destroyed = true
            killLanded(kill.x, kill.y, kill.dx, kill.dy, kill.color)
        }
        onGoldSpawned: (objectId, props) => goldClaims.make(props, objectId)
        onGoldDespawned: (objectId) => goldClaims.remove(objectId)
        onGoldClaimed: (fromId, objectId) => goldClaims.give(fromId, objectId)
        onGoldGranted: (grant) => _collectGold(grant.amount, grant.x, grant.y)
        onBreakReported: (level, cell) => _hostBreak(level, cell)
        onSpringReported: (level, cell, riseAt) => _hostSpring(level, cell, riseAt)
        onDoorReported: (level, cell, open) => _hostDoor(level, cell, open)
        onSecretReported: (level, cell) => _hostSecret(level, cell)
        onCutReported: (fromId, level, cell, clean) => _hostCut(fromId, level, cell, clean)
        onTalkReported: (fromId, level, cell) => _hostTalk(fromId, level, cell)
        onTalkRefused: (cell) => _talkRefused(cell)
        onGemGranted: (gem) => _gemWon(gem.cell, gem)
        onGemRefused: (cell) => _gemLost(cell)
        onPouchDropped: (fromId, props) => _hostDropPouch(fromId, props)
        onPouchDropAnswered: (ok) => _pouchDropAnswered(ok)
        onPouchSpawned: (objectId, props) => pouchClaims.make(props, objectId)
        onPouchDespawned: (objectId) => pouchClaims.remove(objectId)
        onPouchClaimed: (fromId, objectId) => pouchClaims.give(fromId, objectId)
        onPouchGranted: (grant) => _takePouch(grant.gems)
        onBoltReceived: (fromId, bolt) => {
            if (screen === "game") _flyBolt(bolt.id, bolt.x, bolt.y, bolt.dx, bolt.dy, 0, false, bolt.strong === true)
        }
        onBoltEndReceived: (fromId, bolt) => _boltEndReported(bolt)
        onShotReceived: (shot) => {
            if (screen !== "game" || _shotsBack[shot.id]) return
            _flyShot(shot.id, shot.x, shot.y, shot.dx, shot.dy, shot.damage, shot.pf)
            _shotBy(shot.id, _enemyById[shot.by])
            playSpitShot(shot.x, shot.y)
        }
        onBallReceived: (b) => {
            if (screen !== "game" || _ballsDone[b.id] || _ballById[b.id]) return
            _flyBall(b.id, b.x, b.y, b.dx, b.dy, b.damage, b.pf)
            _shotBy(b.id, _enemyById[b.by])
            playBallShot(b.x, b.y)
        }
        onStruckReported: (fromId, report) => {
            if (report.source === "shot") _shotReported(report)
            else if (report.source === "ball") _ballReported(report)
            else if (report.source === "arrow") _arrowReported(report)
            world.struckReported(fromId, report.source, report.id, report.result)
        }
    }

    // --- Enemies in a session (issue #13) ---
    // The host runs every enemy: it spawns them as replicated objects,
    // runs their AI and sends their state; every other node makes a
    // remote enemy per object that shows the host's and passes its own
    // knight's blows to the host. Without a session the game runs its
    // enemies itself, as it always did.
    property var _enemyById: ({})
    // In a session an enemy goes for the nearest knight still standing;
    // alone it keeps the target it was given
    readonly property bool enemiesChooseTarget: session.connected
    // The nearest knight at (x, y) that has not fallen, this node's or
    // another player's, or null
    function nearestKnight(x, y) {
        let knights = [player]
        for (let id in session.remotePlayers) knights.push(session.remotePlayers[id])
        let best = null, bestD = Infinity
        for (let k of knights) {
            if (!k || (k === player ? player.fallen : !k.known || k.remoteHp <= 0)) continue
            let dx = k.xWu - x, dy = k.yWu - y
            let d = dx * dx + dy * dy
            if (d < bestD) { bestD = d; best = k }
        }
        return best
    }
    // The knights on this screen, this node's and the other players',
    // that have not fallen: { knight, x, y, seated }, x and y its centre
    // in wu. The camp's creatures watch them
    function knightsHere() {
        let knights = [player]
        for (let id in session.remotePlayers) knights.push(session.remotePlayers[id])
        let here = []
        for (let k of knights) {
            if (!k || (k === player ? player.fallen : !k.known || k.remoteHp <= 0)) continue
            here.push({ knight: k, x: k.xWu + 0.5, y: k.yWu - 0.5, seated: !!k.seated })
        }
        return here
    }
    // The node a knight belongs to
    function knightIdOf(knight) {
        if (!knight) return ""
        return knight === player ? session.nodeId : knight.nodeId
    }
    // Joiner: this node's knight struck an enemy the host runs
    function strikeEnemy(enemy, blow) {
        if (session.connected && enemy.objectId !== "") session.strikeEnemy(enemy.objectId, blow)
    }
    // Host: an enemy lunged at another node's knight
    function strikeKnight(knight, enemy, atk, x, y) {
        if (session.connected)
            session.strikeKnight(knight.nodeId, {id: enemy.objectId, atk: atk, x: x, y: y,
                                                 size: enemy.widthWu, crush: enemy.crushing,
                                                 dx: enemy._dirToTargetX, dy: enemy._dirToTargetY,
                                                 ax: enemy.aimXWu, ay: enemy.aimYWu,
                                                 reach: Balance.enemy.lungeHitRange + enemy.bulk,
                                                 pf: enemy.perfectFrames, pw: enemy.parryFrames})
    }
    // A host's enemy struck this knight: the blow lands when this screen
    // shows the lunge land, the enemy's render delay after it arrived. A
    // parry of that enemy from its last parry window before the blow arrived
    // until then answers that lunge, and the blow is dropped. Without the
    // hold, a parry in the window's last render delay on this screen came
    // after the blow of the lunge it parried. The window is counted in
    // physics steps, as the enemy's attack runs (issue #35); the hold is
    // wall clock, as this screen renders the enemy. The windows are the
    // host's enemy's, which a lead's duel pace widens (Balance.pace): its
    // parry window pw and its perfect-block window pf, in steps.
    // knightStruck says what became of each blow: "hit", "blocked",
    // "perfect", "crushed", "dodged", "ignored", "out of reach" or
    // "parried"; a crushing blow is never parried. This
    // screen judges it by its knight's own state, and reports it to the
    // others (issue #18).
    signal knightStruck(string enemyId, string result)
    // Another node's knight met a host's enemy's attack and its node judged
    // it: source "lunge" (id: the enemy's) or "shot" (id: the shot's)
    signal struckReported(string nodeId, string source, string id, string result)
    function _struck(enemyId, result) {
        knightStruck(enemyId, result)
        if (session.connected) session.reportStruck({source: "lunge", id: enemyId, result: result})
    }
    // The physics steps since the game came up, the clock of the parry window
    property int _physicsSteps: 0
    property var _parriedAt: ({})
    property var _heldBlows: []
    // This node's knight parried a host's enemy
    function parried(enemy) {
        if (enemy.remote) _parriedAt[enemy.objectId] = _physicsSteps
    }
    function _holdKnightBlow(blow) {
        let e = _enemyById[blow.id]
        let hold = e ? e.renderDelayMs : 0
        _heldBlows.push(Object.assign({due: Date.now() + hold, arrived: _physicsSteps}, blow))
        _heldBlowTimer.start()
    }
    Timer {
        id: _heldBlowTimer
        interval: 5
        repeat: true
        onTriggered: {
            let now = Date.now()
            let due = world._heldBlows.filter(b => b.due <= now)
            world._heldBlows = world._heldBlows.filter(b => b.due > now)
            if (world._heldBlows.length === 0) stop()
            for (let b of due) world._landKnightBlow(b)
        }
    }
    function _landKnightBlow(blow) {
        // The reach is checked here, against where this knight really is
        if (!player) return
        let crush = blow.crush === true
        let at = _parriedAt[blow.id]
        let pw = blow.pw > 0 ? blow.pw : Balance.enemy.parryFrames
        if (!crush && at !== undefined && at >= blow.arrived - pw) {
            _struck(blow.id, "parried")
            return
        }
        // A dash that carried the knight past the enemy dodged it all the same
        // From where a common enemy at its centre would stand, and as far
        // as its blow reaches (Enemy.bulk)
        let dx = player.xWu - (blow.ax !== undefined ? blow.ax : blow.x)
        let dy = player.yWu - (blow.ay !== undefined ? blow.ay : blow.y)
        if (Math.sqrt(dx * dx + dy * dy) >= (blow.reach || Balance.enemy.lungeHitRange)) {
            _struck(blow.id, player.isDashing ? "dodged" : "out of reach")
            return
        }
        // A blow sounds the shield's own block or the knight's hurt, in
        // takeDamage
        let result = player.takeDamage(blow.atk, blow.x, blow.y, blow.size, crush, blow.dx, blow.dy, blow.pf)
        // A blocked one throws the host's enemy back off the shield; a
        // perfect block staggers it, as it does an enemy of this node's,
        // a crushing blow's for the full stagger, and opens a lead; a
        // block wears a lead's stance, a hit steadies it (issue #364)
        let e = _enemyById[blow.id]
        if (result === "blocked" && e && !e.destroyed) e.recoil(player)
        if (result === "perfect" && e && !e.destroyed) {
            if (e.lead) e.open("perfect")
            else e.stagger(crush ? Balance.enemy.stagger : Balance.knight.perfectBlockStagger)
        }
        if (e && !e.destroyed) e.strikeMet(result)
        // A lead's blow the held shield stopped: a riposte's window opens
        // (Balance.lead.riposte, issue #365)
        if (result === "blocked" && e && !e.destroyed) player.riposteOpen(e)
        _struck(blow.id, result)
    }
    // Host: another node's knight killed an enemy
    function reportKill(nodeId, enemy, dx, dy, color) {
        if (session.connected)
            session.reportKill(nodeId, {id: enemy.objectId, x: enemy.xWu, y: enemy.yWu,
                                        dx: dx, dy: dy, color: color})
    }
    // Host: a replicated enemy goes on every node, its item with it; false
    // when it is not one
    function despawnEnemy(enemy) {
        if (!session.connected || !session.isHost || enemy.objectId === "") return false
        session.despawnEnemy(enemy.objectId)
        return true
    }
    // Host: a player left, its knight is gone; no enemy goes for it any more
    function _dropKnight(nodeId) {
        if (!session.isHost) return
        for (let e of enemies) {
            if (e && !e.destroyed && !e.remote && e.targetId === nodeId) e.dropTarget()
        }
    }
    function _dropEnemy(objectId) {
        let e = _enemyById[objectId]
        if (!e) return
        delete _enemyById[objectId]
        enemies = enemies.filter(x => x !== e)
        e.destroyed = true
        try { e.destroy() } catch (err) {}
        minimap.requestPaint()
    }

    // --- Gold (issue #38) ---
    // A killed enemy drops gold where it fell; the first knight to reach it
    // picks it up, whoever dealt the killing blow. In a session the host
    // owns every drop as it owns the enemies: it spawns them as replicated
    // objects, each node claims the drops its own knight reaches, and the
    // host gives a drop to the first claim it gets and despawns it, so a
    // drop is picked up once, by one knight. Each knight's gold is its own
    // node's.
    FloorClaims {
        id: goldClaims
        component: goldDropComponent
        room: world.room
        link: session
        extra: props => ({ pixelPerUnit: Qt.binding(() => world.pixelPerUnit) })
        grantOf: drop => ({ amount: drop.amount, x: drop.xWu, y: drop.yWu })
        take: grant => _collectGold(grant.amount, grant.x, grant.y)
        claimOf: objectId => session.claimGold(objectId)
        despawnOf: objectId => session.despawnGold(objectId)
        grantTo: (nodeId, grant) => session.grantGold(nodeId, grant)
    }
    readonly property var goldDrops: goldClaims.drops
    // Where an enemy died: gold for its tier, none in the fight room
    function dropGold(x, y, tier) {
        if (fightRoomActive) return
        _spawnGold(x, y, Balance.loot.goldByTier[tier] || 0)
    }
    // amount gold at (x, y): this node's own alone, the host's in a session
    function _spawnGold(x, y, amount) {
        if (amount <= 0) return
        let props = {xWu: x, yWu: y, amount: amount}
        if (!session.connected)
            goldClaims.make(props)
        else if (session.isHost)
            session.spawnGold(props)
    }
    // Each step: the drops this node's knight stands on are its, or
    // claimed from the host in a session
    function _pickUpGold() {
        if (!player || player.fallen || goldDrops.length === 0) return
        goldClaims.claimNear(player.xWu, player.yWu, Balance.loot.pickupRange)
    }
    function _collectGold(amount, x, y) {
        if (!player) return
        player.gold += amount
        spawnDamageNumber(x, y, "+" + amount, "#E8B83A")
        Qt.callLater(_clink)
    }

    // In a session every node simulates something the others see (the host
    // the world, each player its own knight): the hit stop holds the picture
    // and lets the simulation run on, so a hit never stalls the others
    hitStopMode: session.connected ? "view" : "physics"

    // Game state
    property var player: null
    property var enemies: []
    property var dungeonObjects: []
    property int entranceGridX: 0
    property int exitGridX: 0
    property int masterSeed: -1   // -1 = random on first run
    property int levelIndex: 0
    property string levelType: "dungeon"  // "dungeon" or "village"
    property var rng: null
    // The run played now as the session's host describes it (Session
    // .runOf): its seed, the level, the danger's positions, the knights
    // the level was built for and the dungeon master's overrides
    function runNow() {
        return session.runOf(masterSeed, levelIndex, dangerPosition, nextPosition, partyKnights, master)
    }
    // The run run describes is the one played: a joiner takes the host's
    // so, and a reload in the dojo the one it kept (issue #385)
    function _takeRun(run) {
        masterSeed = run.seed
        levelIndex = run.level
        levelType = levelTypeOf(run.level)
        master = levelType === "dungeon" ? run.dm || null : null
        _setDanger(run.pos, run.next)
        _setKnights(run.knights)
    }
    // How deep the run got: the dungeons behind the knight, 0 for the first
    readonly property int depth: depthOf(levelIndex)
    // Two levels make one depth: the dungeon at depth d is level 2d, the
    // village after it level 2d + 1. The rule lives only here, so the depth
    // shown and kept comes from the same rule as the level entered.
    function depthOf(index) { return Math.floor(index / 2) }
    function levelTypeOf(index) { return index % 2 === 1 ? "village" : "dungeon" }
    function levelIndexOf(d, type) { return 2 * d + (type === "village" ? 1 : 0) }

    // --- Danger (issue #96) ---
    // A dungeon's danger is its depth plus a position in [0, 1) in that
    // depth's range, and drives what Balance.depth adds: the more the
    // knights kept of their HP in the last dungeon, the higher the next
    // one stands in its range (Balance.danger). In a village
    // dangerPosition is still the dungeon's just left and nextPosition
    // the next one's, fixed at the exit; in a dungeon nextPosition is what
    // the next one would get were the party to leave now. After the run
    // has ended in a fall, nextPosition is where the next run starts
    property real dangerPosition: Balance.danger.start
    property real nextPosition: Balance.danger.start
    // The overrides the dungeon played now is built with (issue #142):
    // {seed, rooms, enemies, depth, and per feature row its key}, each
    // left out for the game's own, null for a dungeon wholly the game's
    // and for a village. dangerDepth is the depth its danger counts from:
    // the base depth set there, else depth
    property var master: null
    readonly property int dangerDepth: master && master.depth !== undefined ? master.depth : depth
    readonly property real danger: dangerDepth + dangerPosition
    // 0 low, 1 middle, 2 high
    function dangerBand(position) {
        return position < Balance.danger.low ? 0 : position < Balance.danger.high ? 1 : 2
    }
    // The position of the next dungeon: pull of the way from position
    // toward what the last one earned, 1 less the knights' average share
    // of max HP lost, or 0 if any knight fell. records: [{lost, fell}]
    function settleDanger(position, records) {
        if (records.length === 0) return position
        let fell = false, lost = 0
        for (let r of records) {
            fell = fell || r.fell === true
            lost += Math.min(1, Math.max(0, r.lost)) / records.length
        }
        let earned = fell ? 0 : 1 - lost
        let next = position + (earned - position) * Balance.danger.pull
        return Math.max(0, Math.min(Balance.danger.top, next))
    }
    // This knight's record of the level: the share of its max HP it lost -
    // a potion's heal does not take it back - and whether it fell
    function levelRecord() {
        let maxHp = player ? player.maxHp : Balance.knight.hp
        return { lost: Math.min(1, fightRecord.damageTaken / maxHp), fell: fightRecord.deaths > 0 }
    }
    // Every knight's record of the level: this node's and, in a session,
    // each other node's from the last state it sent in this level
    function partyRecords() {
        let out = [levelRecord()]
        for (let id in session.remotePlayers) {
            let st = session.lastStates[id]
            if (st && st.lv === levelIndex && st.l !== undefined)
                out.push({ lost: st.l, fell: st.f === 1 })
        }
        return out
    }
    // The positions the level newIndex is entered at and the knights it is
    // built for: out of a dungeon the next one's position is settled from
    // the party's records, out of a village the next dungeon stands where
    // the exit fixed it
    function _dangerFor(newIndex) {
        if (levelTypeOf(newIndex) === "village")
            return { pos: dangerPosition, next: settleDanger(dangerPosition, partyRecords()),
                     knights: knightsNow() }
        return { pos: nextPosition, next: nextPosition, knights: knightsNow() }
    }
    // Where the next run starts after this one ended in a fall: a fall
    // earns the bottom of the range
    function _dangerAfterFall() {
        let from = levelType === "village" ? nextPosition : dangerPosition
        return settleDanger(from, [{ lost: 1, fell: true }])
    }
    // What a dungeon looks like at its danger: Balance.danger.looks of
    // its band. The village and the fight room keep their own look
    readonly property bool dangerLook: levelType === "dungeon" && !fightRoomActive
    readonly property var look: Balance.danger.looks[dangerBand(dangerPosition)]
    // What the camp looks like at its depth (issue #146): the last of
    // Balance.camp.looks it is deep enough for - a mossy grotto, a miners'
    // hall, an ember camp. The fight room keeps its own look
    readonly property bool campStyled: levelType === "village" && !fightRoomActive
    readonly property var campLook: campLookAt(depth)
    function campLookAt(d) {
        let looks = Balance.camp.looks
        for (let i = looks.length - 1; i > 0; i--)
            if (d >= looks[i].from) return looks[i]
        return looks[0]
    }
    function _setDanger(position, next) {
        if (position === undefined || isNaN(position)) return
        dangerPosition = position
        nextPosition = next === undefined || isNaN(next) ? position : next
        console.log("[Game] Danger", danger.toFixed(3), "next position", nextPosition.toFixed(3))
    }
    // --- The party's size (issue #102) ---
    // The knights the level was built for: a dungeon's enemies grow with
    // them (Balance.party). It is fixed as the level is entered - in a
    // session by the host, sent with the level - so a knight joining or
    // leaving changes the next dungeon, not this one
    property int partyKnights: 1
    // The dojo's knights for the next level, 0 to count the session's:
    // eval knightsOverride = 4, then eval applyScenario("dungeon", 2.5),
    // builds that dungeon for four knights
    property int knightsOverride: 0
    function knightsNow() { return knightsOverride > 0 ? knightsOverride : session.knights }
    function _setKnights(knights) {
        partyKnights = Math.max(1, knights || 1)
        console.log("[Game] Built for", partyKnights, partyKnights === 1 ? "knight" : "knights")
    }
    // --- The witch reads the next dungeon (issue #98) ---
    // What the dungeon at level index holds, read off its seed the way
    // generateDungeon builds it: its depth, its position's band in the
    // depth's range, its enemies counted by tier and type and its secret
    // rooms (secretsOf). Left out,
    // the dungeon is the next one, at nextPosition, for the knights the
    // party has now. In a session every node reads the same: the seed,
    // the position and the knights are the host's
    function foretell(index, position, knights) {
        if (index === undefined) index = levelTypeOf(levelIndex) === "village" ? levelIndex + 1
                                                                                : levelIndex + 2
        if (position === undefined) position = nextPosition
        if (knights === undefined) knights = knightsNow()
        let rand = createRng(deriveSeed(masterSeed, index))
        let rms = planRooms(Balance.spawn.roomsMin, Balance.spawn.roomsMax, Balance.spawn.roomSizeMin, Balance.spawn.roomSizeMax, rand)
        let enemies = rollEnemies(rms, spawnRolls(depthOf(index) + position, knights), rand,
                                  isBossDepth(depthOf(index)))
        let out = { depth: depthOf(index), band: dangerBand(position), enemies: enemies.length,
                    weak: 0, normal: 0, tough: 0, grunt: 0, guardian: 0, spitter: 0, slinger: 0, warden: 0,
                    secrets: secretsOf(index, position) }
        for (let e of enemies) {
            out[["weak", "normal", "tough"][e.tier]]++
            out[e.type]++
        }
        return out
    }
    // How many secret rooms the dungeon at level index and position holds:
    // carved off its seed by carveDungeon, as generateDungeon carves it,
    // and the level played now put back as it was
    function secretsOf(index, position) {
        let kept = _keepCarved()
        let levelSeed = deriveSeed(masterSeed, index)
        let band = dangerBand(position)
        let n = 0
        try {
            let spec = Object.assign(dungeonSpec(position, null), { boss: isBossDepth(depthOf(index)) })
            n = carveDungeon(levelSeed, band, false, createRng(levelSeed), spec).secrets.length
        } finally {
            _putCarved(kept)
        }
        return n
    }
    // What carveDungeon carves on the live grid, kept to put back after a
    // dungeon is carved only to be read
    function _keepCarved() {
        return { grid: grid, rooms: rooms, entranceGridX: entranceGridX, exitGridX: exitGridX,
                 loopCorridors: loopCorridors, bossRoom: bossRoom }
    }
    function _putCarved(kept) {
        grid = kept.grid
        rooms = kept.rooms
        entranceGridX = kept.entranceGridX
        exitGridX = kept.exitGridX
        loopCorridors = kept.loopCorridors
        bossRoom = kept.bossRoom
    }
    // The witch's reading of the next dungeon, one line per press of E:
    // where it sits in its depth's range, what lives there and, when it
    // hides one, that a chamber lies behind its stones and how to find it
    function witchReading() {
        let f = foretell()
        let lines = ["Depth " + f.depth + " waits below. It sits "
                     + ["low in its range - the last one cost you dearly",
                        "in the middle of its range",
                        "high in its range - you came through whole, it will not be kind"][f.band]
                     + "."]
        let tiers = [f.tough > 0 ? f.tough + " of them hulking" : "",
                     f.weak > 0 ? f.weak + " feeble" : ""].filter(t => t !== "")
        lines.push("I see " + f.enemies + " shapes in the dark"
                   + (tiers.length > 0 ? ", " + tiers.join(", ") : "") + ".")
        let kinds = [f.guardian > 0 ? f.guardian + " behind shields" : "",
                     f.spitter > 0 ? f.spitter + (f.spitter === 1 ? " that spits" : " that spit")
                                     + " from afar" : "",
                     f.slinger > 0 ? f.slinger + (f.slinger === 1 ? " of iron that slings" : " of iron that sling")
                                     + " balls off the walls" : ""].filter(t => t !== "")
        lines.push(kinds.length > 0 ? "Among them " + kinds.join(" and ") + "."
                                    : "No shields, nothing that spits - only teeth.")
        if (f.secrets > 0)
            lines.push("And a hidden chamber lies below, behind the stones. Where a wall is cracked "
                       + "and breathes dust, throw yourself at it.")
        lines.push("Return to me... if you survive.")
        return lines
    }

    // --- Dungeon master (issue #142) ---
    // Ticked on the title (kept, key "dungeonMaster"): before each
    // dungeon the host, or a solo player, sees the panel with
    // Balance.dungeonMaster's settings at the values the game would use.
    // A setting turned is set (masterPinned, kept as JSON under
    // "dungeonMasterSettings") for that dungeon and the ones after, until
    // Backspace gives it back to the game. Generate shows the dungeon Go
    // enters, again a new one; Go builds it with the settings as its
    // master. In a session only the host has the panel, and the master
    // goes with the level, so every knight plays the host's dungeon
    property bool dungeonMaster: false
    property var masterPinned: ({})
    // The dungeon the panel is up for: {index, pos, knights, seed (the
    // run's), go(m, pos)}; null while it is not up
    property var masterAsk: null
    // The level seed Generate rolled for it, -1 for the run's own
    property int masterSeedRoll: -1
    // What the panel shows: planDungeon's, null before Generate
    property var masterPreview: null
    property string masterNote: ""
    readonly property bool masterOpen: masterAsk !== null

    function setDungeonMaster(on) {
        dungeonMaster = on
        records.set("dungeonMaster", on ? "1" : "0")
    }
    function _loadMaster() {
        dungeonMaster = records.get("dungeonMaster", "0") === "1"
        let pinned = {}
        try { pinned = JSON.parse(records.get("dungeonMasterSettings", "{}")) } catch (err) {}
        masterPinned = _masterRead(pinned) || {}
    }
    function _keepMaster() { records.set("dungeonMasterSettings", JSON.stringify(masterPinned)) }
    // The settings in o that the table has, each in its range; null when
    // o is no object
    function _masterRead(o) {
        if (!o || typeof o !== "object" || Array.isArray(o)) return null
        let out = {}
        for (let row of Balance.dungeonMaster.settings) {
            let v = Number(o[row.key])
            if (o[row.key] === undefined || o[row.key] === null || isNaN(v)) continue
            out[row.key] = _masterClamp(row, v)
        }
        return out
    }
    function _masterClamp(row, v) {
        let f = Math.pow(10, row.decimals)
        return Math.max(row.min, Math.min(row.max, Math.round(v * f) / f))
    }
    // Whether this node asks the dungeon master before a dungeon
    function _masterAsks() { return dungeonMaster && (!session.connected || session.isHost) }

    // The panel up for ask; the knight lets go of what it holds, as
    // under the Esc menu
    function openMaster(ask) {
        if (player) {
            player.lowerShield()
            player.dropSwing()
        }
        masterSeedRoll = -1
        masterPreview = null
        masterNote = ""
        masterAsk = ask
        session.setMastering(true)
        console.log("[Game] Dungeon master: the panel is up for level", ask.index)
    }
    // The level seed of the panel's dungeon
    function _masterSeed() {
        return masterSeedRoll >= 0 ? masterSeedRoll : deriveSeed(masterAsk.seed, masterAsk.index)
    }
    // The overrides the panel's dungeon is built with: the settings set,
    // the seed Generate rolled; null when it is the game's own
    function masterOverrides() {
        let m = {}
        for (let k in masterPinned) if (k !== "position") m[k] = masterPinned[k]
        if (masterSeedRoll >= 0) m.seed = masterSeedRoll
        return Object.keys(m).length > 0 ? m : null
    }
    function _masterPosition() {
        return masterPinned.position !== undefined ? masterPinned.position : masterAsk.pos
    }
    // What the game would use for each setting of the panel's dungeon,
    // with its seed and the depth, position and rooms set: {key: value}
    function masterGameValues() {
        let a = masterAsk
        let pos = _masterPosition()
        let d = masterPinned.depth !== undefined ? masterPinned.depth : depthOf(a.index)
        let rand = createRng(_masterSeed())
        let sb = Balance.spawn
        let rmin = masterPinned.rooms !== undefined ? masterPinned.rooms : sb.roomsMin
        let rmax = masterPinned.rooms !== undefined ? masterPinned.rooms : sb.roomsMax
        let rms = planRooms(rmin, rmax, sb.roomSizeMin, sb.roomSizeMax, rand)
        let foes = rollEnemies(rms, spawnRolls(d + pos, a.knights), rand, isBossDepth(d))
        let band = dangerBand(pos)
        let out = { enemies: rms.length > 1 ? foes.length / (rms.length - 1) : 0,
                    leads: spawnRolls(d + pos, a.knights).leadShare,
                    rooms: rms.length, depth: depthOf(a.index), position: a.pos }
        for (let row of Balance.dungeonMaster.settings)
            if (row.kinds)
                out[row.key] = row.kinds.reduce((t, k) => t + Balance.dungeon.kinds[k].perRoom[band], 0)
        return out
    }
    // The panel's rows: [{key, label, value, set, text}]
    function masterRows() {
        if (!masterAsk) return []
        let game = masterGameValues()
        return Balance.dungeonMaster.settings.map(row => {
            let set = masterPinned[row.key] !== undefined
            let v = set ? masterPinned[row.key] : game[row.key]
            let text = Number(v).toFixed(row.decimals)
            if (row.key === "position") text += " " + ["low", "middle", "high"][dangerBand(v)]
            return { key: row.key, label: row.label, value: v, set: set, text: text }
        })
    }
    // A setting turned by steps of its row: set from what it shows
    function masterTurn(key, steps) {
        let row = Balance.dungeonMaster.settings.find(r => r.key === key)
        if (!row || !masterAsk) return
        let shown = masterRows().find(r => r.key === key).value
        let p = Object.assign({}, masterPinned)
        p[key] = _masterClamp(row, shown + steps * row.step)
        masterPinned = p
        _keepMaster()
        if (masterPreview) _masterShow()
    }
    // A setting given back to the game
    function masterUnset(key) {
        if (masterPinned[key] === undefined) return
        let p = Object.assign({}, masterPinned)
        delete p[key]
        masterPinned = p
        _keepMaster()
        if (masterPreview) _masterShow()
    }
    // Generate: the dungeon Go enters; once one is shown, a new one on a
    // new seed
    function masterGenerate() {
        if (!masterAsk) return
        if (masterPreview) {
            let seed
            do { seed = Math.floor(Math.random() * 2147483647) } while (seed === _masterSeed())
            masterSeedRoll = seed
        }
        _masterShow()
    }
    function _masterShow() {
        masterPreview = planDungeon(masterAsk.index, _masterPosition(), masterAsk.knights,
                                    masterOverrides(), masterAsk.seed)
    }
    // Go: the panel's dungeon is entered, built with its overrides
    function masterGo() {
        if (!masterAsk) return
        let a = masterAsk, m = masterOverrides(), pos = _masterPosition()
        masterAsk = null
        masterPreview = null
        session.setMastering(false)
        console.log("[Game] Dungeon master: go,", JSON.stringify(m), "at position", pos.toFixed(3))
        a.go(m, pos)
    }
    // Copy settings: the settings set, as JSON; Paste settings sets
    // exactly those of a copied text, false when it holds none
    function masterSettingsJson() { return JSON.stringify(masterPinned) }
    function masterPaste(text) {
        let o = null
        try { o = _masterRead(JSON.parse(text)) } catch (err) {}
        if (!o) {
            masterNote = "The clipboard holds no settings"
            return false
        }
        masterPinned = o
        _keepMaster()
        masterNote = "Settings pasted"
        if (masterPreview) _masterShow()
        return true
    }
    // The dungeon at level index and position, for knights, with the
    // overrides m (null for the game's own) on the run's seed: carved and
    // its enemies rolled as generateDungeon does, without touching the
    // world, the level played now put back as it was. {seed, band, depth,
    // grid, rooms, features, doors, secrets, enemies, entranceGridX,
    // exitGridX}
    function planDungeon(index, position, knights, m, runSeed) {
        let kept = _keepCarved()
        try {
            let levelSeed = m && m.seed !== undefined ? m.seed
                                                       : deriveSeed(runSeed === undefined ? masterSeed : runSeed, index)
            let spec = dungeonSpec(position, m)
            let d = m && m.depth !== undefined ? m.depth : depthOf(index)
            spec.boss = isBossDepth(d)
            let rand = createRng(levelSeed)
            let plan = carveDungeon(levelSeed, spec.band, false, rand, spec)
            let foes = rollEnemies(rooms, spec.rolls(d + position, knights), rand, spec.boss)
            return { seed: levelSeed, band: spec.band, depth: d, position: position, grid: grid,
                     rooms: rooms, features: plan.features, doors: plan.doors, secrets: plan.secrets,
                     enemies: foes, entranceGridX: entranceGridX, exitGridX: exitGridX }
        } finally {
            _putCarved(kept)
        }
    }
    // The knight is at 0 HP: the enemies stand still and the fallen screen
    // offers a new run or the title
    property bool fallen: false
    // A session's run ended with every knight down: the session stays, the
    // fallen screen shows the run's summary, and the host's Enter starts
    // the next run for everyone
    property bool partyFallen: false
    // Esc opened the menu (Resume, Title). Alone the world is paused under
    // it; in a session it runs on, since a pause would stop every other
    // player's enemies, and only this knight stops taking input.
    property bool menuOpen: false
    // C opened the knight panel: stats, pack and the smith's upgrades. It
    // only shows, nothing pauses and the knight keeps the keys
    property bool knightPanelOpen: false
    readonly property bool gamePaused: menuOpen && !session.connected
    // The title, the lobby, the pause menu and the fallen screen each take
    // the keys while they are up; when the last of them closes the game
    // takes them back, so the knight answers the keys without a click
    readonly property bool overlayUp: screen !== "game" || menuOpen || fallen
    onOverlayUpChanged: if (!overlayUp) world.forceActiveFocus()
    // Paused by stopping the world: the first step after resuming is one
    // frame long, not the whole pause (clayground#338), so no cooldown or
    // AI timer runs out on it. The descent intro holds the world the same
    // way, in a session too: there every screen holds until the same
    // moment
    Binding {
        target: world.physics
        property: "running"
        value: false
        when: world.gamePaused || world.introHeld
        restoreMode: Binding.RestoreBindingOrValue
    }
    components: []

    // The run so far, for the fallen screen: the enemies killed and the
    // simulated seconds since it started (a pause holds them)
    property int runKills: 0
    property real runSeconds: 0
    // The secret rooms the party opened this run
    property int runSecrets: 0
    // The record of the deepest descent on this machine: the depth (-1
    // before the first), the knights' names and the date, kept with
    // Clayground.Storage as soon as a run gets deeper (key "record", and
    // its depth alone under "bestDepth"). A joiner keeps the party's
    // descent in its own record too
    property var ownRecord: ({depth: -1, names: [], date: ""})
    readonly property int bestDepth: ownRecord.depth
    // The record every screen shows: alone this machine's, in a session
    // the host's, the party's
    readonly property var record: session.connected && !session.isHost
                                  ? (session.hostRecord || {depth: -1, names: [], date: ""})
                                  : ownRecord
    readonly property string recordLine: record.depth < 0 ? ""
        : "Record " + record.depth + (record.names && record.names.length > 0
                                      ? "  •  " + record.names.join(", ") : "")
          + (record.date ? "  •  " + record.date : "")
    // This machine's record's depth when this run started, and whether
    // the run went deeper: alone and on the host the first dungeon deeper
    // than it raises the banner, on a joiner the host's word does
    property int runStartRecord: -1
    property bool recordPassed: false
    // The banner was raised: once per run, on the step the depth passes
    // the record, on every screen of a session
    signal recordBanner(int depth)
    // This session's runs, newest first ({depth, seconds}): alone since
    // the game started, in a session the host's since it was hosted
    property var ownRuns: []
    readonly property var sessionRuns: session.connected && !session.isHost ? session.hostRuns : ownRuns
    // The lobby's name of this machine's knight, kept with the record
    property string playerName: "Knight"
    // A bench keeps its record apart from the player's with its own name
    property string recordStoreName: "ShapesAndStone"
    KeyValueStore { id: records; name: world.recordStoreName }
    // Every control of the knight, kept with the record under "controls"
    // (issue #218): the key handler, the MouseArea, the pad and the hints
    // read it
    // The hint names the chosen special for the special's button
    ControlTable { id: controlTable; store: records; specialName: world.specialName.toLowerCase() }
    readonly property alias controls: controlTable
    // What action is bound to on the device in use, for a hint: "E", "LMB",
    // or the pad's button while a pad is in use
    function controlName(action) {
        return controlTable.name(action, knightPad.inUse, b => knightPad.label(b))
    }
    function _startRunRecord() {
        campFreed.startRun()
        runKills = 0
        runSeconds = 0
        runSecrets = 0
        runStartRecord = ownRecord.depth
        recordPassed = false
        _recordWaits = false
    }
    function _today() { return Qt.formatDate(new Date(), "yyyy-MM-dd") }
    // The knights of this run: alone this one, in a session every node's
    function _partyNames() { return session.connected ? session.partyNames() : [playerName] }
    // The run is at a new depth or has ended: deeper than this machine's
    // record, it is kept at once with the knights' names. Alone and on the
    // host, the run went deeper than the record it started with: in the
    // dungeon the banner goes up, once, on every screen; at the run's end
    // (atEnd) the fallen screen says so without it
    function _keepRecord(atEnd) {
        if (screen !== "game" && !atEnd) return
        if (depth > ownRecord.depth) {
            ownRecord = {depth: depth, names: _partyNames(), date: _today()}
            records.set("record", JSON.stringify(ownRecord))
            records.set("bestDepth", String(depth))
            if (session.connected && session.isHost) session.publishRecord(ownRecord)
        }
        if (session.connected && !session.isHost) return
        if (recordPassed || depth <= runStartRecord) return
        recordPassed = true
        console.log("[Game] New record: depth", depth)
        if (session.connected) session.announceRecord(!atEnd)
        if (!atEnd) _raiseRecordBanner()
    }
    onDepthChanged: _keepRecord(false)
    // Joiner: the host's party went deeper than the host's record
    function _hostRecordBroken(banner) {
        if (recordPassed) return
        recordPassed = true
        if (banner && screen === "game") _raiseRecordBanner()
    }
    // A record passed while a level is built or its descent intro holds
    // waits for its Go, or, in a level without an intro, for the level to
    // stand (_recordAfterIntro). now raises it whatever
    property bool _recordWaits: false
    function _raiseRecordBanner(now) {
        if (!now && (resetting || _building || introHeld)) {
            _recordWaits = true
            return
        }
        recordBannerShow.restart()
        recordChime.step = 0
        recordChime.restart()
        recordBanner(depth)
    }
    // A run is over: the first of this session's runs on the fallen screen
    function _countRun() {
        ownRuns = [{depth: depth, seconds: Math.round(runSeconds * 10) / 10}].concat(ownRuns)
        if (session.connected && session.isHost) session.publishRuns(ownRuns)
    }
    function _loadRecord() {
        let r = null
        try { r = JSON.parse(records.get("record", "null")) } catch (err) { r = null }
        if (!r || typeof r.depth !== "number")
            r = {depth: parseInt(records.get("bestDepth", "-1")), names: [], date: ""}
        if (isNaN(r.depth)) r.depth = -1
        ownRecord = {depth: r.depth, names: Array.isArray(r.names) ? r.names : [],
                     date: r.date ? String(r.date) : ""}
        playerName = records.get("playerName", "Knight")
    }
    onPlayerNameChanged: records.set("playerName", playerName)
    // A session hosted, joined or left starts its own list of runs; the
    // host's record is the party's from the start
    Connections {
        target: session
        function onConnectedChanged() {
            world.ownRuns = []
            campFreed.startEvening()
            // Later: a host can set no session property before its
            // connectedChanged is over
            if (session.connected) Qt.callLater(() => {
                if (!session.connected || !session.isHost) return
                session.publishRecord(world.ownRecord)
                session.publishDuelPace(world.duelPace)
                campFreed.publish()
            })
        }
    }

    // Collision categories
    readonly property int catWall: Box.Category1
    readonly property int catPlayer: Box.Category2
    readonly property int catEnemy: Box.Category3
    readonly property int catProjectile: Box.Category4
    // The breakables: they stop the knights and the enemies, not the shots
    readonly property int catProp: Box.Category5

    Component.onCompleted: {
        console.log("[Game] Component.onCompleted - width:", width, "height:", height)
        canvas.transform = [_viewZoomScale]
        // The grade draws a texture of the canvas, which leaves its
        // transform out: it scales the same
        screenFxItem.transform = [_viewZoomScale]
        _loadRecord()
        campFreed.load()
        _loadVolumes()
        _loadDuelPace()
        controlTable.load()
        _loadMaster()
        runStartRecord = ownRecord.depth
        console.log("[Game] Record so far:", recordLine === "" ? "none" : recordLine)
        forceActiveFocus()
    }

    // Wait for valid size + game screen before generating dungeon
    onWidthChanged: _tryStartGame()
    onScreenChanged: {
        if (screen !== "title") titleMessage = ""
        _tryStartGame()
    }
    function _tryStartGame() {
        if (screen === "game" && width > 0 && height > 0 && !player && !masterOpen) {
            console.log("[Game] Starting game - width:", width, "height:", height)
            console.log("[Game] pixelPerUnit:", pixelPerUnit)
            if (!session.connected) _setKnights(knightsNow())
            // A node that joins a session late may start in a village
            if (levelType === "village") {
                generateVillage()
                return
            }
            let go = () => {
                dungeonAmbience.start()
                dungeonMusic.start()
                generateDungeon()
                _beginIntro()
            }
            // Alone the dungeon master sets the first dungeon here, in a
            // session the host did before the start
            if (session.connected || !_masterAsks()) {
                go()
                return
            }
            if (masterSeed < 0)
                masterSeed = Math.floor(Math.random() * 2147483647)
            openMaster({ index: levelIndex, pos: dangerPosition, knights: partyKnights, seed: masterSeed,
                         go: (m, pos) => {
                             master = m
                             _setDanger(pos, pos)
                             go()
                         } })
        }
    }

    function _startMultiplayerGame() {
        if (masterOpen) return
        if (masterSeed < 0)
            masterSeed = Math.floor(Math.random() * 2147483647)
        let knights = knightsNow()
        let go = (m, pos) => session.start(masterSeed, pos, knights, m)
        if (!_masterAsks()) go(null, dangerPosition)
        else openMaster({ index: 0, pos: dangerPosition, knights: knights, seed: masterSeed, go: go })
    }

    // Mouse input: aiming, and each button the action it is bound to in
    // the control table (also handles WASM focus)
    MouseArea {
        id: mouseInput
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | controlTable.bindableMouseButtons

        // The mouse aims again as soon as it moves (knightPad)
        onPositionChanged: knightPad.mouseUsed()

        onPressed: (mouse) => {
            world.forceActiveFocus()
            knightPad.mouseUsed()
            if (!player) return
            world._control(controlTable.actionOfMouse(mouse.button), true, mouse)
        }

        onReleased: (mouse) => {
            if (!player) return
            world._control(controlTable.actionOfMouse(mouse.button), false, mouse)
        }
        onCanceled: if (player) {
            _picking = false
            _fishingPress = false
            fishing.release()
            player.dropSwing()
            player.lowerShield()
        }
    }

    // The left button, or a pad's R1 (knightPad, no mouse event): it
    // strikes with the pickaxe while it aims at a vein in reach
    // (pressPick), else swings on release, or charges while held
    function strikePress(mouse) {
        if (!player) return
        // At a camp's pond it fishes (Fishing)
        _fishingPress = fishing.press()
        if (_fishingPress) return
        _picking = pressPick()
        if (!_picking) player.pressSwing(mouse)
    }
    function strikeRelease(mouse) {
        if (!player) return
        if (_fishingPress) {
            fishing.release()
            _fishingPress = false
        } else if (!_picking) player.releaseSwing(mouse)
    }

    // Target lock: F or the middle button locks the knight's facing on
    // the standing enemy nearest the way the mouse points, within lockReach
    // wu; again, or that enemy falling or lockBreak wu away, lets go
    readonly property real lockReach: 10
    readonly property real lockBreak: 14
    function toggleLock() {
        if (!player) return
        if (player.lockedOn) { player.lockTarget = null; return }
        player.lockTarget = _pickLockTarget()
        lockCandidate = null
    }
    // A watching lead stepped forward (Enemy, Balance.lead.watch): the
    // knight, locked on nothing, standing and within lockBreak wu of it,
    // locks on it (Balance.focus, issue #367); the lock's key lets go
    function leadSteppedForward(e) {
        if (!player || player.lockedOn || player.fallen || screen !== "game") return
        let dx = e.centreXWu - (player.xWu + player.widthWu / 2)
        let dy = e.centreYWu - (player.yWu - player.heightWu / 2)
        if (dx * dx + dy * dy > lockBreak * lockBreak) return
        player.lockTarget = e
        lockCandidate = null
    }
    // The enemy F would lock on now, shown faintly (Enemy.lockPreview)
    property var lockCandidate: null
    Timer {
        interval: 100; repeat: true
        running: !!player && !player.lockedOn && screen === "game"
        onTriggered: lockCandidate = _pickLockTarget()
        onRunningChanged: if (!running) lockCandidate = null
    }
    function _pickLockTarget() {
        let px = player.xWu + player.widthWu / 2, py = player.yWu - player.heightWu / 2
        let aim = knightPad.aiming ? knightPad.aimAngle * Math.PI / 180
            : Math.atan2(playerScreenY - mouseInput.mouseY, mouseInput.mouseX - playerScreenX)
        let best = null, bestScore = Infinity
        for (let e of enemies) {
            if (!e || e.destroyed !== false) continue
            let dx = e.centreXWu - px, dy = e.centreYWu - py
            let d = Math.sqrt(dx * dx + dy * dy)
            if (d > lockReach) continue
            let da = Math.abs(Math.atan2(dy, dx) - aim)
            if (da > Math.PI) da = 2 * Math.PI - da
            let score = da * 4 + d / lockReach
            if (score < bestScore) { bestScore = score; best = e }
        }
        return best
    }
    Timer {
        interval: 100; repeat: true
        running: !!player && player.lockedOn
        onTriggered: {
            let e = player.lockTarget
            let dx = e.centreXWu - (player.xWu + player.widthWu / 2)
            let dy = e.centreYWu - (player.yWu - player.heightWu / 2)
            if (dx * dx + dy * dy > lockBreak * lockBreak) player.lockTarget = null
        }
    }

    // Fishing at a camp's pond: the rod, the line, the bobber and the fish
    // (Balance.fishing); the left button's press it took swings nothing
    Fishing {
        id: fishing
        parent: world.room
        game: world
    }
    property bool _fishingPress: false

    // The left button's press struck with the pickaxe: its release swings
    // nothing
    property bool _picking: false

    // The view closes in on a locked-on lead (Balance.duel): the canvas -
    // the room with its lights - and the grade drawn from it scale by
    // viewZoom round the knight, so the knight stays where it is on screen and every aim
    // from it points where it did; the HUD beside it keeps its size. The
    // world's pixelPerUnit stays: a change of it would recreate every
    // body's fixtures on every frame of the zoom
    readonly property bool _zoomWanted: !!player && player.lockedOn && player.lockTarget.lead === true
    property real viewZoom: _zoomWanted ? Balance.duel.zoom : 1
    Behavior on viewZoom {
        NumberAnimation { duration: Balance.duel.zoomTime * 1000; easing.type: Easing.InOutQuad }
    }
    property Scale _viewZoomScale: Scale { xScale: world.viewZoom; yScale: world.viewZoom }
    // The knight's centre in the canvas, before its scale, on every frame
    // the view is zoomed: the camera moves the room under it
    FrameAnimation {
        running: world.viewZoom !== 1 && !!world.player
        onTriggered: {
            let p = world.player
            let at = p.parent.mapToItem(world.canvas, p.x + p.width * 0.5, p.y + p.height * 0.5)
            world._viewZoomScale.origin.x = at.x
            world._viewZoomScale.origin.y = at.y
        }
    }

    // Player center in screen coords (for aiming) - map from player's parent to mouseInput coords
    property var playerScreenPos: player ? player.parent.mapToItem(mouseInput, player.x + player.width * 0.5, player.y + player.height * 0.5) : Qt.point(width/2, height/2)
    property real playerScreenX: playerScreenPos.x
    property real playerScreenY: playerScreenPos.y


    // Input handling: each key does the action it is bound to in the
    // control table; the moves are the controller's (knightPad.keyboardKeys)
    Keys.onPressed: (event) => {
        // The choice of a special takes its keys first (issue #317)
        if (specialChoosing && !overlayUp && !event.isAutoRepeat && _specialKey(event.key)) {
            event.accepted = true
            return
        }
        // 1 to 6 buy what the dialogue panel offers (the smith's gems and
        // five upgrades), whatever they are bound to
        if (event.key >= Qt.Key_1 && event.key <= Qt.Key_6
                && dialoguePanel.visible && dialoguePanel.wares.length > 0) {
            let i = event.key - Qt.Key_1
            if (i < dialoguePanel.wares.length) buyWare(dialoguePanel.wares[i])
            event.accepted = true
            return
        }
        event.accepted = _control(controlTable.actionOfKey(event.key), true, null, event.isAutoRepeat)
    }
    Keys.onReleased: (event) => {
        if (event.isAutoRepeat) return
        let action = controlTable.actionOfKey(event.key)
        if (action === "strike" || action === "shield") event.accepted = _control(action, false, null)
    }
    // A key or mouse button bound to action went down (down) or up; mouse
    // is the button's event, null for a key; repeat: the key's auto repeat.
    // Returns whether the input was the game's. The pad's buttons are
    // knightPad's
    function _control(action, down, mouse, repeat) {
        if (action === "" || action === "aim" || action.startsWith("move")) return false
        // A mouse button is the MouseArea's, under which no menu is open; a
        // key strikes or shields as the pad does, not in a dialogue
        let free = !!mouse || (!overlayUp && !masterOpen && !talking)
        if (action === "strike") {
            if (down && !repeat && player && free) strikePress(mouse)
            else if (!down && player) strikeRelease(mouse)
            return true
        }
        if (action === "shield") {
            if (down && !repeat && player && free) player.raiseShield()
            else if (!down && player) player.lowerShield()
            return true
        }
        if (!down) return false
        // The menu's key closes an open dialogue or the knight panel; only
        // without either it opens the menu
        if (action === "menu") {
            if (talking) dialoguePanel.close()
            else if (knightPanelOpen) knightPanelOpen = false
            else if (screen === "game" && player && !fallen) openMenu()
            return true
        }
        if (action === "lock") {
            if (!player || screen !== "game") return false
            toggleLock()
            return true
        }
        if (action === "mute") {
            muted = !muted
            return true
        }
        if (action === "effects") {
            fx = !fx
            return true
        }
        // The dash, as the pad's: not in a dialogue, nor under a menu, the
        // title or the fallen screen, which let some keys through
        if (action === "dash") {
            if (!repeat && player && !overlayUp && !masterOpen && !talking) player.dash()
            return true
        }
        // The whirlwind, with full momentum
        if (action === "whirlwind") {
            if (!repeat && screen === "game" && player && !fallen && !talking) player.unleash()
            return true
        }
        if (action === "knight") {
            if (screen === "game" && player && !fallen) knightPanelOpen = !knightPanelOpen
            return true
        }
        if (action === "potion") {
            drinkPotion()
            return true
        }
        if (action === "draught") {
            drinkDraught()
            return true
        }
        if (action === "talk") {
            if (dialoguePanel.visible) dialoguePanel.advance()
            else interact()
            return true
        }
        return false
    }
    // E or a pad's A: a nearby NPC to talk to, else the cat, else a
    // traveller of the deep (issue #176), else a door; a vein is the left
    // button's (issue #169)
    function interact() {
        if (!player) return
        let items = world.room.children
        let talked = false
        for (let i = 0; i < items.length; i++) {
            let npc = items[i]
            if ((npc.objectName === "npc" || npc.objectName === "traveller") && npc.nearbyPlayer) {
                npc.interact()
                talked = true
                break
            }
        }
        if (!talked && !fallen) talked = feedCat()
        if (!talked && !fallen) talked = talkToDeepTraveller()
        if (!talked && !fallen)
            useDoor(nearestDoor(player.xWu + player.widthWu / 2, player.yWu - player.heightWu / 2,
                                Balance.dungeon.doorReach))
    }
    // Under a menu, the title or the fallen screen no key reaches the
    // controller: the pad there is the menus' (MenuPad), and Space or Shift
    // let through by the title or the fallen screen must not press its B
    // or A as well. knightPad first: a key press makes the keyboard the
    // controller's source again before the controller reads it
    Keys.forwardTo: overlayUp ? [] : [knightPad, gameCtrl]
    function openMenu() {
        // The menu takes the keys, and the keyboard gamepad lets go of what
        // is held when the focus moves (clayground#413); the shield and the
        // swing are the mouse's, whose release the menu would swallow
        if (player) {
            player.lowerShield()
            player.dropSwing()
        }
        menuOpen = true
    }
    function closeMenu() {
        menuOpen = false
    }
    // The Control Input page (issue #220), over the pause menu or the title;
    // closed, the menu under it has the focus again. It goes when that menu
    // goes: the run resumed, left or ended
    property bool controlInputOpen: false
    readonly property bool _controlInputCan: screen === "title" || (screen === "game" && menuOpen && !fallen)
    on_ControlInputCanChanged: if (!_controlInputCan) controlInputOpen = false
    function openControlInput() {
        if (_controlInputCan) controlInputOpen = true
    }
    // The page waits for the input that rebinds a cell (issue #221): no
    // pad press does its action meanwhile
    readonly property bool rebinding: controlInputOpen && !!controlInputLoader.item
                                      && controlInputLoader.item.capturing !== ""
    function closeControlInput() {
        if (!controlInputOpen) return
        controlInputOpen = false
        let under = screen === "title" ? titleLoader.item : pauseLoader.item
        if (under) under.forceActiveFocus()
    }
    // Where the keys or the touch pad steer the knight, -1..1 on each axis;
    // every level binds its knight to these. While a dialogue is open the
    // knight stands, so it cannot walk off and leave the panel up, and a
    // key still held moves it again once the panel closes. Under the menu
    // the stick is the menu's, so the knight stands there too
    readonly property bool talking: dialoguePanel.visible
    // Locked on an enemy (toggleLock), the keys turn with it: W and S
    // walk towards it and away, A and D circle it
    readonly property real _lockRad: player && player.lockedOn ? player.facingAngle * Math.PI / 180 : 0
    readonly property bool _lockSteer: !!player && player.lockedOn
    readonly property real knightMoveX: talking || menuOpen ? 0 : !_lockSteer ? gameCtrl.axisX
        : gameCtrl.axisY * Math.cos(_lockRad) + gameCtrl.axisX * Math.sin(_lockRad)
    readonly property real knightMoveY: talking || menuOpen ? 0 : !_lockSteer ? -gameCtrl.axisY
        : -gameCtrl.axisY * Math.sin(_lockRad) + gameCtrl.axisX * Math.cos(_lockRad)
    // The one controller of the game: the keys, the touch pad or a
    // gamepad. Full has Start, which pauses; on touch it stays nes, one
    // stick and A/B on the screen
    readonly property alias gameController: gameCtrl
    GameController {
        id: gameCtrl
        anchors.fill: parent
        showDebugOverlay: false
        layout: world.touchControls ? "nes" : "full"

        Component.onCompleted: {
            console.log("[Game] GameController.onCompleted - os:", Qt.platform.os)
            const os = Qt.platform.os
            if (os === "ios" || os === "android") {
                console.log("[Game] Selecting touchscreen gamepad")
                selectTouchscreenGamepad()
            } else {
                console.log("[Game] Selecting keyboard (the moves of the control table)")
                selectKeyboard(knightPad.keyboardKeys)
            }
        }

        // On touch B dashes; elsewhere the dash is the control table's
        // (knightPad, the key handler)
        onButtonBPressedChanged: {
            if (!world.touchControls || !buttonBPressed || !player || world.overlayUp) return
            if (!world.talking) player.dash()
        }
    }
    // The moves rebound: the keyboard walks with the new keys
    Connections {
        target: knightPad
        function onKeyboardKeysChanged() {
            if (gameCtrl.keyboardSelected) gameCtrl.selectKeyboard(knightPad.keyboardKeys)
        }
    }

    // A gamepad plays the knight (issue #200); on touch the controller is
    // the touch pad's alone
    KnightPad {
        id: knightPad
        objectName: "knightPad"
        controller: gameCtrl
        game: world
        dialogue: dialoguePanel
        controls: controlTable
        enabled: !world.touchControls
        onInputPressed: (name) => { if (controlInputLoader.item) controlInputLoader.item.padInput(name) }
    }
    readonly property bool padInUse: knightPad.inUse
    // The key or pad button that talks, for the prompts over NPCs and
    // travellers and the dialogue panel's
    readonly property string talkKey: controlName("talk")
    // The pad's face buttons as printed on it, for the hints of the HUD and
    // the menus while a pad is in use (issue #202)
    readonly property var padLabels: ({ A: knightPad.label("buttonA"), B: knightPad.label("buttonB"),
                                        X: knightPad.label("buttonX"), Y: knightPad.label("buttonY") })

    // A gamepad in the menus (issue #201): the stick or D-pad, A, B, X and
    // Start reach the menu on top - the dungeon master's panel, the title,
    // the lobby, the fallen screen or the pause menu - and in the game
    // Start does what Esc does
    function _padMenu() {
        if (masterOpen) return masterLoader.item
        if (controlInputOpen && controlInputLoader.item) return controlInputLoader.item
        if (screen === "title") return titleLoader.item
        if (screen === "lobby") return session.lobby
        if (screen === "game" && fallen) return fallenLoader.item
        if (screen === "game" && menuOpen) return pauseLoader.item
        if (screen === "game" && specialChoosing) return specialLoader.item
        return null
    }
    MenuPad {
        controller: gameCtrl
        startInput: controlTable.pad("menu")
        onMoved: (dx, dy) => {
            let m = world._padMenu()
            if (m && m.padMove) m.padMove(dx, dy)
        }
        onConfirmed: {
            let m = world._padMenu()
            if (m && m.padConfirm) m.padConfirm()
        }
        onBacked: {
            let m = world._padMenu()
            if (m && m.padBack) m.padBack()
        }
        onExtra: {
            let m = world._padMenu()
            if (m && m.padExtra) m.padExtra()
        }
        onStarted: {
            let m = world._padMenu()
            if (m) {
                // Start resumes from the pause menu and leaves the Control
                // Input page, elsewhere it confirms
                if (m === pauseLoader.item || m === controlInputLoader.item) m.padBack()
                else if (m !== fallenLoader.item && m.padConfirm) m.padConfirm()
            }
            else if (talking) dialoguePanel.close()
            else if (knightPanelOpen) knightPanelOpen = false
            else if (screen === "game" && player && !fallen) openMenu()
        }
    }

    // Locked on (toggleLock), the world narrows: the screen's edges darken
    Canvas {
        id: lockFocus
        anchors.fill: parent
        opacity: player && player.lockedOn ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.OutQuad } }
        visible: opacity > 0.01
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var cx = width / 2, cy = height / 2
            var r = Math.sqrt(cx * cx + cy * cy)
            var g = ctx.createRadialGradient(cx, cy, r * 0.3, cx, cy, r)
            g.addColorStop(0, "rgba(0, 0, 0, 0)")
            g.addColorStop(0.6, "rgba(0, 0, 0, 0.45)")
            g.addColorStop(1, "rgba(0, 0, 0, 0.85)")
            ctx.fillStyle = g
            ctx.fillRect(0, 0, width, height)
        }
    }

    // Low on health: the screen's edge goes blood red, swelling with each
    // heartbeat
    Canvas {
        id: lowHealthEdge
        anchors.fill: parent
        opacity: world.lowHealthLevel * (0.35 + 0.65 * world.heartPulse)
        visible: opacity > 0.01
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var cx = width / 2, cy = height / 2
            var r = Math.sqrt(cx * cx + cy * cy)
            var g = ctx.createRadialGradient(cx, cy, r * 0.4, cx, cy, r)
            g.addColorStop(0, "rgba(120, 0, 0, 0)")
            g.addColorStop(0.55, "rgba(140, 0, 0, 0.35)")
            g.addColorStop(1, "rgba(110, 0, 0, 0.85)")
            ctx.fillStyle = g
            ctx.fillRect(0, 0, width, height)
        }
    }

    // Player Health HUD (fixed position, not following camera)
    Rectangle {
        id: healthHud
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: 10
        width: 200
        height: 24
        color: "#333333"
        radius: 4
        z: 1000  // Above everything

        // The HP the last hit took: a pale chunk past the fill that drains
        // away; only the hurt knight's own screen has it
        Rectangle {
            id: hpChunk
            objectName: "hpChunk"
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.margins: 2
            // The HP the chunk reaches to, never below the knight's. It
            // drains on the physics steps from `from` to the knight's HP
            // over Balance.hurt.chunkDrain seconds, easing in: a pause or
            // the hit stop of the blow holds it
            property real hp: 0
            property real from: 0
            property real age: 0
            function reset() {
                hp = player ? player.hp : 0
                from = hp
                age = Balance.hurt.chunkDrain
            }
            width: player ? (parent.width - 4) * Math.max(0, Math.min(hp, player.maxHp)) / player.maxHp : 0
            radius: 2
            color: "#F4E4D4"
            opacity: 0.85
            Connections {
                target: player
                function onHpChanged() {
                    if (player.hp < hpChunk.hp) {
                        hpChunk.from = hpChunk.hp
                        hpChunk.age = 0
                    } else {
                        hpChunk.reset()
                    }
                }
            }
            Connections {
                target: world.physics
                function onStepped() {
                    let d = Balance.hurt.chunkDrain
                    if (!player || hpChunk.age >= d) return
                    hpChunk.age = Math.min(d, hpChunk.age + world.physics.timeStep)
                    let k = hpChunk.age / d
                    hpChunk.hp = hpChunk.from + (player.hp - hpChunk.from) * k * k
                }
            }
        }
        // A new knight (a level, a run) starts without a chunk, also once
        // it is given the HP it carries from the level before
        Connections {
            target: world
            function onPlayerChanged() { Qt.callLater(hpChunk.reset) }
        }

        Rectangle {
            id: healthFill
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.margins: 2
            width: player ? (parent.width - 4) * (player.hp / player.maxHp) : parent.width - 4
            radius: 2
            color: {
                if (!player) return "#22CC22"
                let ratio = player.hp / player.maxHp
                if (ratio > 0.5) return "#22CC22"
                if (ratio > 0.25) return "#CCCC22"
                return "#CC2222"
            }

            Behavior on width { NumberAnimation { duration: world._healing ? 900 : 100; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: world._healing ? 900 : 200 } }
        }

        Text {
            anchors.centerIn: parent
            text: player ? player.hp + " / " + player.maxHp : ""
            color: "white"
            font.pixelSize: 12
            font.bold: true
        }
    }

    // Player Mana HUD
    Rectangle {
        id: manaHud
        anchors.top: healthHud.bottom
        anchors.left: parent.left
        anchors.margins: 10
        anchors.topMargin: 4
        width: 200
        height: 16
        color: "#333333"
        radius: 4
        z: 1000

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.margins: 2
            width: player ? (parent.width - 4) * (player.mana / player.maxMana) : parent.width - 4
            radius: 2
            color: "#8844AA"
            Behavior on width { NumberAnimation { duration: 100 } }
        }

        // The shield ran dry or a right-click found no mana: the bar
        // flashes red
        Rectangle {
            id: manaFlash
            objectName: "manaFlash"
            anchors.fill: parent
            radius: parent.radius
            color: Balance.shieldBreak.barColor
            // Seconds since the flash began, on the physics steps: on for
            // the first half of each of its barFlashes
            property real age: Balance.shieldBreak.barFlashes * Balance.shieldBreak.barFlash
            readonly property bool running: age < Balance.shieldBreak.barFlashes * Balance.shieldBreak.barFlash
            opacity: running && (age % Balance.shieldBreak.barFlash) < Balance.shieldBreak.barFlash / 2 ? 0.85 : 0
            Connections {
                target: world.physics
                function onStepped() {
                    if (manaFlash.running) manaFlash.age += world.physics.timeStep
                }
            }
        }

        Text {
            anchors.centerIn: parent
            text: player ? Math.ceil(player.mana) + " / " + player.maxMana : ""
            color: "white"
            font.pixelSize: 12
            font.bold: true
        }
    }

    // The chosen special (issue #317), right of the mana bar: its name and
    // its mana, then, for one that needs it, momentum (Balance.momentum):
    // a pip for each one earned; full, they glow and the special's button
    // is named. The button short of them flashes them for momentum.flash
    // seconds
    Row {
        id: momentumHud
        objectName: "momentumHud"
        anchors.left: manaHud.right
        anchors.leftMargin: 8
        anchors.verticalCenter: manaHud.verticalCenter
        spacing: 4
        z: 1000
        visible: player !== null
        readonly property int have: player ? player.momentum : 0
        readonly property bool full: have >= Balance.momentum.max
        readonly property bool needs: !!player && !!Balance.specials[player.special]
                                      && Balance.specials[player.special].momentum === true
        Text {
            objectName: "specialHud"
            anchors.verticalCenter: parent.verticalCenter
            text: player ? world.specialName + " " + player.specialMana : ""
            color: "#DDDDDD"
            style: Text.Outline
            styleColor: "#000000"
            font.pixelSize: 12
            font.bold: true
        }
        property bool flashing: false
        Timer {
            id: momentumFlash
            interval: Balance.momentum.flash * 1000
            onTriggered: momentumHud.flashing = false
        }
        Connections {
            target: player
            function onMomentumShort() {
                momentumHud.flashing = true
                momentumFlash.restart()
            }
        }
        Repeater {
            model: momentumHud.needs ? Balance.momentum.max : 0
            Rectangle {
                required property int index
                anchors.verticalCenter: parent.verticalCenter
                width: 10; height: 10
                rotation: 45
                color: index >= momentumHud.have ? "#2A2A2A"
                    : momentumHud.full ? Qt.lighter(Balance.momentum.color, 1.15 + 0.15 * Math.sin(world._momentumT * 8))
                    : Balance.momentum.color
                border.color: momentumHud.flashing ? Balance.shieldBreak.barColor
                    : index < momentumHud.have ? "#FFF2C0" : "#666666"
                border.width: momentumHud.flashing ? 2 : 1
            }
        }
        Text {
            objectName: "specialKey"
            anchors.verticalCenter: parent.verticalCenter
            visible: momentumHud.full || !momentumHud.needs
            // The special's key or pad button, from the control table
            text: world.controlName("whirlwind")
            color: Balance.momentum.color
            style: Text.Outline
            styleColor: "#000000"
            font.pixelSize: 12
            font.bold: true
        }
        // The kill chain's bonus to the knight's blows while it holds
        // (Balance.chain.bonusShare, issue #321): "CHAIN +15%"
        Text {
            objectName: "chainBonusHud"
            anchors.verticalCenter: parent.verticalCenter
            visible: world.chainBonus > 0
            text: "CHAIN +" + Math.round(world.chainBonus * 100) + "%"
            color: Balance.chain.bonusColor
            style: Text.Outline
            styleColor: "#000000"
            font.pixelSize: 12
            font.bold: true
        }
    }
    property real _momentumT: 0
    NumberAnimation on _momentumT {
        running: momentumHud.full
        from: 0; to: 1000; duration: 1000000
        loops: Animation.Infinite
    }

    // The mana bar's red flash, on this screen only
    function flashManaBar() { manaFlash.age = 0 }
    readonly property bool manaBarFlashing: manaFlash.running

    // The knight's gold, under the bars
    Text {
        id: hudGold
        objectName: "hudGold"
        anchors.top: manaHud.bottom
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.topMargin: 6
        z: 1000
        visible: player !== null
        text: "Gold " + (player ? player.gold : 0)
        color: "#E8B83A"
        style: Text.Outline
        styleColor: "#000000"
        font.pixelSize: 14
        font.bold: true
        font.letterSpacing: 1
    }

    // The knight's pouch beside its gold: a gem of each shape it holds
    // and how many (issue #156), a gem won counted once it dropped into
    // the pouch; then its shape's count bumps, bigger and white a moment
    // (issue #169)
    property string _bumpShape: ""
    property real _bumpScale: 1
    property int pouchBumps: 0
    NumberAnimation {
        id: pouchBump
        target: world
        property: "_bumpScale"
        from: 1.7
        to: 1
        duration: 500
        easing.type: Easing.OutQuad
    }
    // The pouch without the gems won still on their way into it
    function _pouchShown() {
        let out = player ? player.pouch.slice() : []
        for (let shape of _gemsFlying) {
            for (let i = out.length - 1; i >= 0; i--)
                if (out[i].shape === shape) {
                    out.splice(i, 1)
                    break
                }
        }
        return out
    }
    Row {
        id: hudPouch
        objectName: "hudPouch"
        anchors.left: hudGold.right
        anchors.leftMargin: 12
        anchors.verticalCenter: hudGold.verticalCenter
        z: 1000
        spacing: 8
        readonly property var shown: player ? _pouchShown() : []
        visible: shown.length > 0
        readonly property var counts: pouchCounts(shown)
        // "cube 2, tetrahedron 1", for the benches
        readonly property string summary: counts.map(c => c.shape + " " + c.count).join(", ")
        Repeater {
            model: hudPouch.counts
            Row {
                required property var modelData
                readonly property bool bumped: modelData.shape === world._bumpShape && world._bumpScale > 1
                spacing: 3
                transformOrigin: Item.Left
                scale: bumped ? world._bumpScale : 1
                Gem {
                    width: 16
                    height: 16
                    shape: modelData.shape
                    color: modelData.color
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width * 2
                        height: width
                        radius: width / 2
                        z: -1
                        color: modelData.color
                        opacity: parent.parent.bumped ? 0.5 * (world._bumpScale - 1) : 0
                    }
                }
                Text {
                    text: modelData.count
                    color: parent.bumped && world._bumpScale > 1.2 ? "#FFFFFF" : "#E8E0D0"
                    style: Text.Outline
                    styleColor: "#000000"
                    font.pixelSize: 14
                    font.bold: true
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }

    // The knight's potions, and the key that drinks one
    Text {
        objectName: "hudPotions"
        anchors.top: hudGold.bottom
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.topMargin: 2
        z: 1000
        visible: player !== null && player.potions > 0
        text: "Potions " + (player ? player.potions : 0) + "  [" + controlName("potion") + "]"
        color: "#66CC66"
        style: Text.Outline
        styleColor: "#000000"
        font.pixelSize: 14
        font.bold: true
        font.letterSpacing: 1
    }

    // The knight's fish (Fishing), next to the gold
    Text {
        objectName: "hudCreel"
        anchors.top: hudGold.top
        anchors.left: hudGold.right
        anchors.leftMargin: 14
        z: 1000
        visible: player !== null && player.creel.length > 0
        text: "Fish " + (player ? player.creel.length : 0)
        color: "#9FC8C0"
        style: Text.Outline
        styleColor: "#000000"
        font.pixelSize: 14
        font.bold: true
        font.letterSpacing: 1
    }

    // The knight's mana draughts, and the key that drinks one; under the
    // potions, or in their place when it has none
    Text {
        objectName: "hudDraughts"
        anchors.top: hudGold.bottom
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.topMargin: player && player.potions > 0 ? 20 : 2
        z: 1000
        visible: player !== null && player.draughts > 0
        text: "Draughts " + (player ? player.draughts : 0) + "  [" + controlName("draught") + "]"
        color: "#B080E0"
        style: Text.Outline
        styleColor: "#000000"
        font.pixelSize: 14
        font.bold: true
        font.letterSpacing: 1
    }

    // The controls, for a first-time player: shown at depth 0 on a keyboard
    // and mouse, or a pad's while one is in use (knightPad), out of the way
    // of the dialogue panel and the fallen screen
    readonly property bool touchControls: Qt.platform.os === "ios" || Qt.platform.os === "android"
    Text {
        id: controlsHint
        objectName: "controlsHint"
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: 12
        // A narrow window breaks it into lines rather than cut its ends off
        width: Math.min(implicitWidth, parent.width - 24)
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
        z: 1000
        visible: player !== null && depth === 0 && !touchControls && !fallen && !menuOpen
                 && !dialoguePanel.visible
        // Every action from the control table, a pad's buttons while one is
        // in use; each item stays whole on its line
        text: controlTable.hint(knightPad.inUse, b => knightPad.label(b))
        color: "#BBBBBB"
        opacity: 0.85
        style: Text.Outline
        styleColor: "#000000"
        font.pixelSize: 13
        font.letterSpacing: 1
    }

    // Crosshair at mouse position; a pad aims with the knight's facing
    Item {
        id: crosshair
        x: mouseInput.mouseX - 6
        y: mouseInput.mouseY - 6
        width: 12
        height: 12
        z: 1000
        visible: !knightPad.aiming

        // Horizontal line
        Rectangle {
            anchors.centerIn: parent
            width: parent.width
            height: 2
            color: "#7AB8D4"
        }
        // Vertical line
        Rectangle {
            anchors.centerIn: parent
            width: 2
            height: parent.height
            color: "#7AB8D4"
        }
    }

    // Mute indicator (always visible when muted)
    Rectangle {
        id: muteIcon
        objectName: "muteIcon"
        anchors.top: minimap.bottom
        anchors.right: parent.right
        anchors.topMargin: 4
        anchors.rightMargin: 10
        width: 32; height: 32; radius: 6
        z: 1000
        visible: muted
        color: "#AA222222"

        Text {
            anchors.centerIn: parent
            text: "\u266A\u0338"
            color: "#CC6666"
            font.pixelSize: 28
            font.bold: true
        }
    }

    // How deep the knight is, under the minimap; large at the camp
    DepthGauge {
        id: depthGauge
        objectName: "depthGauge"
        anchors.top: muteIcon.bottom
        anchors.right: parent.right
        anchors.topMargin: 8
        anchors.rightMargin: 10
        z: 1000
        visible: player !== null
        depth: world.depth
        camp: levelType === "village" && !fightRoomActive
        record: world.record.depth
    }

    // The party went deeper than the record: a short banner over the
    // dungeon on every screen, and a chime (Balance.record)
    Text {
        id: recordBannerText
        objectName: "recordBanner"
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.22
        z: 1000
        visible: opacity > 0
        opacity: 0
        text: "New record"
        color: "#E8C35A"
        style: Text.Outline
        styleColor: "#000000"
        font.pixelSize: 40
        font.bold: true
        font.letterSpacing: 3

        Text {
            anchors.top: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Depth " + world.depth
            color: "#DDDDDD"
            style: Text.Outline
            styleColor: "#000000"
            font.pixelSize: 18
            font.bold: true
        }
    }
    // The Hollow Warden's fight: its gates, adds and zones, its banners and
    // its HP bar (issue #274)
    readonly property alias bossFight: bossFightItem
    BossFight {
        id: bossFightItem
        objectName: "bossFight"
        anchors.fill: parent
        z: 1000
        game: world
        session: session
    }
    SequentialAnimation {
        id: recordBannerShow
        NumberAnimation { target: recordBannerText; property: "opacity"; to: 1; duration: Balance.record.fade * 1000 }
        PauseAnimation { duration: Math.max(0, Balance.record.banner - 2 * Balance.record.fade) * 1000 }
        NumberAnimation { target: recordBannerText; property: "opacity"; to: 0; duration: Balance.record.fade * 1000 }
    }

    // The descent intro (issue #316): the dungeon's depth and name, under
    // them the count, then Go
    Item {
        id: introPanel
        objectName: "descentIntro"
        anchors.fill: parent
        z: 1000
        visible: world.introOn && (world.introHeld || introGoText.opacity > 0)
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.2
            spacing: 6
            opacity: world.introHeld ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Balance.intro.fade * 1000 } }
            Text {
                objectName: "introDepth"
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Depth " + world.depth
                color: "#DDDDDD"
                style: Text.Outline
                styleColor: "#000000"
                font.pixelSize: 20
                font.bold: true
                font.letterSpacing: 4
            }
            Text {
                objectName: "introName"
                anchors.horizontalCenter: parent.horizontalCenter
                text: world.dungeonName
                color: "#E8C35A"
                style: Text.Outline
                styleColor: "#000000"
                font.pixelSize: 40
                font.bold: true
                font.letterSpacing: 2
            }
            Text {
                objectName: "introWait"
                anchors.horizontalCenter: parent.horizontalCenter
                visible: world.introWaiting && !world.specialChoosing
                         && world.introClock - world.introArrivedAt > Balance.intro.waitNote * 1000
                text: "Waiting for the party"
                color: "#AAAAAA"
                style: Text.Outline
                styleColor: "#000000"
                font.pixelSize: 16
            }
        }
        Text {
            objectName: "introCount"
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.36
            visible: world.introBeat > 0
            text: String(world.introBeat)
            color: "#FFFFFF"
            style: Text.Outline
            styleColor: "#000000"
            font.pixelSize: 72
            font.bold: true
        }
        Text {
            id: introGoText
            objectName: "introGo"
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.36
            opacity: 0
            text: "Go"
            color: "#E8C35A"
            style: Text.Outline
            styleColor: "#000000"
            font.pixelSize: 72
            font.bold: true
        }
    }
    // The choice of a special, under the depth and the name while the
    // intro waits for it (issue #317)
    Loader {
        id: specialLoader
        anchors.fill: parent
        z: 1001
        active: world.specialChoosing
        sourceComponent: Component {
            SpecialChoice {
                cards: world.specialCards
                selected: world.specialSelected
                pad: world.padInUse
                padLabels: world.padLabels
                keysMove: controlTable.keyName(controlTable.key("moveLeft")) + "/"
                          + controlTable.keyName(controlTable.key("moveRight"))
                combo: world.comboHint
                onMoved: (by) => world.moveSpecial(by)
                onPointed: (index) => world.specialSelected = index
                onTaken: (index) => world.chooseSpecial(world.specialOffer[index])
            }
        }
    }
    SequentialAnimation {
        id: introGoShow
        PropertyAction { target: introGoText; property: "opacity"; value: 1 }
        PauseAnimation { duration: Balance.intro.go * 500 }
        NumberAnimation { target: introGoText; property: "opacity"; to: 0; duration: Balance.intro.go * 500 }
    }
    SfxPlayer {
        id: recordChimeSound
        source: "../sound/sfx/menu_confirm.sfx.json"
        volume: muted ? 0 : Balance.record.volume * soundVolume
    }
    Timer {
        id: recordChime
        property int step: 0
        interval: Balance.record.step * 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            recordChimeSound.play(1, Balance.record.chime[step])
            world.logSound("sfx/menu_confirm", "recordChime", Balance.record.chime[step], 0, 1)
            if (++step >= Balance.record.chime.length) stop()
        }
    }

    // DEV menu (sandbox only)
    Column {
        id: devMenu
        objectName: "devMenu"
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.margins: 10
        z: 1000
        visible: Clayground.runsInSandbox
        spacing: 4

        property bool expanded: false

        Rectangle {
            width: devMenu.expanded ? 160 : 36
            height: 24; radius: 4
            color: "#333333CC"

            Text {
                anchors.centerIn: parent
                text: devMenu.expanded ? "DEV [v]" : "DEV"
                color: "#AAAAAA"
                font.pixelSize: 12; font.bold: true
            }

            MouseArea {
                anchors.fill: parent
                onClicked: devMenu.expanded = !devMenu.expanded
            }
        }

        Rectangle {
            visible: devMenu.expanded
            width: 160; height: 24; radius: 4
            color: "#33333380"

            Text {
                anchors.centerIn: parent
                text: "Seed: " + masterSeed
                color: "#AAAAAA"; font.pixelSize: 11
            }
        }

        Rectangle {
            visible: devMenu.expanded
            width: 160; height: 24; radius: 4
            color: world.debugPhysics ? "#4A90A480" : "#33333380"

            Text {
                anchors.centerIn: parent
                text: "Physics: " + (world.debugPhysics ? "ON" : "OFF")
                color: "white"; font.pixelSize: 11
            }

            MouseArea {
                anchors.fill: parent
                onClicked: world.debugPhysics = !world.debugPhysics
            }
        }

        Rectangle {
            visible: devMenu.expanded
            width: 160; height: 24; radius: 4
            color: world.debugBehavior ? "#4A90A480" : "#33333380"

            Text {
                anchors.centerIn: parent
                text: "Behavior: " + (world.debugBehavior ? "ON" : "OFF")
                color: "white"; font.pixelSize: 11
            }

            MouseArea {
                anchors.fill: parent
                onClicked: world.debugBehavior = !world.debugBehavior
            }
        }

        Rectangle {
            visible: devMenu.expanded
            width: 160; height: 24; radius: 4
            color: world.debugMechanics ? "#4A90A480" : "#33333380"

            Text {
                anchors.centerIn: parent
                text: "Mechanics: " + (world.debugMechanics ? "ON" : "OFF")
                color: "white"; font.pixelSize: 11
            }

            MouseArea {
                anchors.fill: parent
                onClicked: world.debugMechanics = !world.debugMechanics
            }
        }

        Rectangle {
            visible: devMenu.expanded
            width: 160; height: 24; radius: 4
            color: fightRoomActive ? "#AA444480" : "#33333380"

            Text {
                anchors.centerIn: parent
                text: fightRoomActive ? "Fight Room: ON" : "Fight Room"
                color: fightRoomActive ? "#FF8888" : "white"
                font.pixelSize: 11
            }

            MouseArea {
                anchors.fill: parent
                onClicked: fightRoomActive ? exitFightRoom() : enterFightRoom()
            }
        }

        Rectangle {
            visible: devMenu.expanded
            width: 160; height: 24; radius: 4
            color: muted ? "#33333380" : "#4A90A480"

            Text {
                anchors.centerIn: parent
                text: muted ? "\u266A\u0338 Sound: OFF" : "\u266A Sound: ON"
                color: muted ? "#AA6666" : "white"
                font.pixelSize: 11
            }

            MouseArea {
                anchors.fill: parent
                onClicked: muted = !muted
            }
        }
    }

    // Reliable events so the other players see swings, dashes, parries and
    // hits crisply, not only when the sampled state catches them
    Connections {
        target: player
        function onActed(action) {
            session.sendAction(action)
            // A hit on a knight lifting an ally up starts the lift over,
            // and breaks its kill chain
            if (action === "hurt") {
                player.reviveProgress = 0
                breakChain()
            }
        }
    }

    Connections {
        target: player
        function onHpChanged() { if (player.hp <= 0) _fall() }
    }

    function _fall() {
        if (fallen || screen !== "game") return
        console.log("[Game] The knight has fallen at depth", depth)
        menuOpen = false
        knightPanelOpen = false
        fallen = true
        _dropPouch()
        _keepRecord(true)
        if (!session.connected) _countRun()
        countFight("fall")
        if (!session.connected) nextPosition = _dangerAfterFall()
        // In a session the enemies go for the knights still standing
        if (session.connected) {
            _checkPartyDown()
            return
        }
        for (let e of enemies) {
            try { if (e && e.halt) e.halt() } catch(err) {}
        }
    }

    // Host: when its own knight and every other knight of the session are
    // down, the run ends for everyone and each screen shows its summary
    function _checkPartyDown() {
        if (!session.connected || !session.isHost || screen !== "game" || !player || !player.fallen)
            return
        for (let id in session.remotePlayers) {
            let rp = session.remotePlayers[id]
            if (rp && rp.remoteHp > 0) return
        }
        console.log("[Game] Every knight is down at depth", depth, "- the run ends")
        session.endRun()
    }

    // The host ended the run: the enemies stop and the fallen screen shows
    // how far the party got; the session stays for the next run
    function _endPartyRun() {
        if (screen !== "game" || partyFallen) return
        console.log("[Game] The party has fallen at depth", depth)
        for (let e of enemies) {
            try { if (e && e.halt) e.halt() } catch(err) {}
        }
        _keepRecord(true)
        if (session.isHost) _countRun()
        nextPosition = _dangerAfterFall()
        partyFallen = true
        fallen = true
    }

    // --- Lifting a fallen knight up (issue #100) ---
    // In a session a knight standing within Balance.party.reviveRange of a
    // fallen ally lifts it up: after reviveTime seconds on the physics
    // clock its node raises it with reviveHp of its max HP. A hit on the
    // lifting knight, a step out of range or a nearer fallen ally starts it
    // over. Each node counts its own knight's lift and sends it with its
    // state, so every screen draws the ring around the fallen knight.
    // Alone there is nobody to lift, except the dojo's fakeDownedAlly()
    function _stepRevive() {
        if (!player) return
        let target = player.fallen || partyFallen ? null : _fallenAllyNear()
        let id = target ? target.nodeId : ""
        if (id !== player.reviveTarget) {
            player.reviveTarget = id
            player.reviveProgress = 0
        }
        if (target) {
            let before = player.reviveProgress
            player.reviveProgress = Math.min(1, before + world.physics.timeStep / Balance.party.reviveTime)
            // Full, the ring stays full until the ally's state says it rose
            if (before < 1 && player.reviveProgress >= 1) {
                console.log("[Game] Lifted up the knight of", id)
                session.liftKnight(id)
                _claimPouchesOf(id)
                countFight("lift")
            }
        }
        player.reviveRing = player.fallen ? session.liftOf(session.nodeId) : 0
        for (let rid in session.remotePlayers) {
            let rp = session.remotePlayers[rid]
            if (!rp) continue
            let own = player.reviveTarget === rid ? player.reviveProgress : 0
            rp.reviveRing = rp.remoteHp <= 0 ? Math.max(own, session.liftOf(rid)) : 0
        }
    }
    // The nearest fallen knight of another node within reviveRange, or null
    function _fallenAllyNear() {
        let r = Balance.party.reviveRange
        let best = null, bestD = r * r
        for (let id in session.remotePlayers) {
            let rp = session.remotePlayers[id]
            if (!rp || !rp.known || rp.remoteHp > 0) continue
            let dx = rp.xWu - player.xWu, dy = rp.yWu - player.yWu
            let d = dx * dx + dy * dy
            if (d <= bestD) { bestD = d; best = rp }
        }
        return best
    }
    // This node's fallen knight rises with Balance.party.reviveHp of its
    // max HP: an ally lifted it up ("lift"), or the party reached the camp
    // ("camp"). Once the party has fallen nobody rises
    function _rise(how) {
        if (!player || !player.fallen || partyFallen || screen !== "game") return
        player.hp = Math.max(1, Math.round(Balance.party.reviveHp * player.maxHp))
        fallen = false
        if (how === "lift") countFight("lifted")
        console.log("[Game] The knight rises (" + how + ") with HP", player.hp)
    }
    // The dojo, alone: a fallen ally beside the knight to try the lift on,
    // eval fakeDownedAlly(); it is gone with the level
    function fakeDownedAlly() {
        if (!player) return null
        return session.fakeDownedAlly(player.xWu + 1, player.yWu)
    }

    // --- Fight record ---
    // How the fight went, counted where it happens: the damage the knight
    // dealt and took, its parries, the attacks its shield stopped, the
    // enemies killed, its falls, and the simulated seconds since the record
    // started and until no enemy stood (-1 while one does). Each new knight
    // starts a fresh record; the fight bench reads it (issue #34).
    readonly property QtObject fightRecord: QtObject {
        property int damageDealt: 0
        property int damageTaken: 0
        property int parries: 0
        property int blocks: 0
        property int perfectBlocks: 0
        // Ripostes that landed on a lead (Balance.lead.riposte, issue #365)
        property int ripostes: 0
        // Crushing blows that broke the held shield
        property int crushed: 0
        // Whirlwinds that hit an enemy, and the enemies they hit
        property int whirlwinds: 0
        property int whirlHits: 0
        // Stuns (Balance.stun), the enemies they froze and the wind-ups of
        // a lead or the Warden they ended
        property int stuns: 0
        property int stunFrozen: 0
        property int stunInterrupted: 0
        // Bolts (Balance.bolt) let loose, and the ones that hit an enemy
        property int bolts: 0
        property int boltHits: 0
        // Specials let loose as their stronger version, by the combo
        // (Balance.combo)
        property int strongSpecials: 0
        // Shots this knight's perfect block sent back, and the ones of them
        // that hit an enemy (Balance.projectile)
        property int shotsBack: 0
        property int shotBackHits: 0
        // Metal balls this knight's shield bounced, the ones of them a
        // perfect block aimed, and the ones that hit an enemy (Balance.ball)
        property int ballsBack: 0
        property int ballsAimed: 0
        property int ballBackHits: 0
        property int kills: 0
        // Kill chains of two links or more (Balance.chain), and the
        // longest one's links
        property int chains: 0
        property int longestChain: 0
        // Blows the chain's bonus made stronger (Balance.chain.bonusShare),
        // the points it added before defense and the highest it went
        property int chainBlows: 0
        property int chainExtra: 0
        property real chainPeak: 0
        property int deaths: 0
        // Fallen allies this knight lifted up, and the times an ally lifted
        // it up (a rise at camp is neither)
        property int lifts: 0
        property int lifted: 0
        property real seconds: 0
        property real clearSeconds: -1
    }
    function resetFightRecord() {
        let r = fightRecord
        r.damageDealt = 0; r.damageTaken = 0; r.parries = 0; r.blocks = 0
        r.perfectBlocks = 0; r.ripostes = 0; r.crushed = 0; r.whirlwinds = 0; r.whirlHits = 0
        r.stuns = 0; r.stunFrozen = 0; r.stunInterrupted = 0
        r.bolts = 0; r.boltHits = 0; r.strongSpecials = 0
        r.shotsBack = 0; r.shotBackHits = 0
        r.ballsBack = 0; r.ballsAimed = 0; r.ballBackHits = 0
        r.kills = 0; r.chains = 0; r.longestChain = 0
        r.chainBlows = 0; r.chainExtra = 0; r.chainPeak = 0
        r.deaths = 0; r.lifts = 0; r.lifted = 0
        r.seconds = 0; r.clearSeconds = -1
        breakChain()
    }
    // what: dealt, taken (with the damage), parry, block, perfectBlock
    // (counted as a block too), crushed (a crushing blow broke the held
    // shield), whirlwind (a whirlwind hit its first enemy), whirlHit (an
    // enemy it hit), stun (a stun went off), stunFrozen and
    // stunInterrupted (with the enemies it froze and the wind-ups it
    // ended), bolt (a bolt let loose), boltHit (one hit an enemy), shotBack (a perfect block sent a shot back),
    // shotBackHit (a shot it sent back hit an enemy), ballBack (its shield
    // bounced a metal ball, amount 1 for a perfect block's), ballBackHit (a
    // ball it bounced hit an enemy), kill, chain (a kill made a chain amount links long),
    // chainBlow (the chain's bonus added amount points to a blow),
    // fall, lift (this knight lifted an ally up) or lifted (an ally lifted
    // it up)
    // --- The kill chain (Balance.chain, issue #270) ---
    // This node's knight's chain: its links so far and the physics time of
    // its last kill. A kill is landed on the killer's node alone - one by
    // this node's knight on an enemy here, or one the host reports - so
    // the chain, its sound and its hit stop are the killer's
    property int chainLinks: 0
    property real _chainAt: 0
    // The chain hit stops this screen made, for a bench
    property int chainStops: 0
    // The pips this chain added, one every pipEvery-th link, and the share
    // of their damage the knight's blows deal on top while it holds
    // (Balance.chain.bonusShare, bonusCap; issue #321): 0 once it breaks
    readonly property int chainPips: Math.floor(chainLinks / Balance.chain.pipEvery)
    readonly property real chainBonus: Math.round(Math.min(Balance.chain.bonusCap,
                                                           chainPips * Balance.chain.bonusShare) * 1000) / 1000
    function killLanded(x, y, dx, dy, color) {
        let c = Balance.chain
        chainLinks = chainLinks > 0 && physicsSeconds - _chainAt <= c.window ? chainLinks + 1 : 1
        _chainAt = physicsSeconds
        impact(chainLinks >= 2 ? "chainKill" : "enemyDeath", x, y, dx, dy, color, true, chainLinks)
        playDeathBurst(x, y, c.pitches[Math.min(chainLinks, c.pitches.length) - 1])
        countFight("kill")
        if (chainLinks >= 2) countFight("chain", chainLinks)
        if (player && chainLinks % c.pipEvery === 0)
            player.momentum = Math.min(Balance.momentum.max, player.momentum + 1)
    }
    // A hit taken or a new fight record: the next kill starts a chain
    function breakChain() { chainLinks = 0 }
    // A chain whose window ran out with no kill is over, on the physics
    // clock as its links are: a kill after it starts a new one
    function _stepChain() {
        if (chainLinks > 0 && physicsSeconds - _chainAt > Balance.chain.window) breakChain()
    }
    // The hit stop of a chain's link-th kill, in seconds
    function chainFreeze(link) {
        let c = Balance.chain
        return Math.min(c.freezeMax, c.freeze + c.freezeStep * Math.max(0, link - 2))
    }

    function countFight(what, amount) {
        let r = fightRecord
        switch (what) {
        case "dealt": r.damageDealt += amount; break
        case "taken": r.damageTaken += amount; break
        case "parry":
            r.parries++
            if (duelEngaged) playSting()
            break
        case "block": r.blocks++; break
        case "perfectBlock":
            r.perfectBlocks++
            if (duelEngaged) playSting()
            break
        case "riposte": r.ripostes++; break
        case "crushed": r.crushed++; break
        case "whirlwind": r.whirlwinds++; break
        case "whirlHit": r.whirlHits++; break
        case "stun": r.stuns++; break
        case "stunFrozen": r.stunFrozen += amount; break
        case "stunInterrupted": r.stunInterrupted += amount; break
        case "bolt": r.bolts++; break
        case "boltHit": r.boltHits++; break
        case "strong": r.strongSpecials++; break
        case "chainBlow":
            r.chainBlows++
            r.chainExtra += amount
            r.chainPeak = Math.max(r.chainPeak, chainBonus)
            break
        case "shotBack": r.shotsBack++; break
        case "shotBackHit": r.shotBackHits++; break
        case "ballBack":
            r.ballsBack++
            if (amount === 1) r.ballsAimed++
            break
        case "ballBackHit": r.ballBackHits++; break
        case "fall": r.deaths++; break
        case "lift": r.lifts++; break
        case "lifted": r.lifted++; break
        case "chain":
            if (amount === 2) r.chains++
            r.longestChain = Math.max(r.longestChain, amount)
            break
        case "kill":
            r.kills++
            runKills++
            if (r.clearSeconds < 0 && !enemies.some(e => e && e.destroyed === false))
                r.clearSeconds = r.seconds
            break
        }
    }
    // The record's clock is the physics: a pause or a hit stop holds it
    Connections {
        target: world.physics
        function onStepped() {
            world._physicsSteps++
            world.physicsSeconds += world.physics.timeStep
            if (world.followFightOnSteps && world._followingFight)
                world._followFight(world.physics.timeStep)
            else if (world.followFightOnSteps && world.fightIntensity > 0)
                world._stopFollowingFight()
            world._traceMusic()
            world._stepChain()
            world._pickUpGold()
            world._pickUpPouches()
            world._stepRevive()
            world._stepPlates()
            world._stepSlits()
            world._stepDoors()
            bossFight.step(world.physics.timeStep)
            world._stepSecrets()
            world._stepVeins()
            world._stepDig()
            fishing.step(world.physics.timeStep)
            world._stepHoles()
            world._stepDeepTravellers()
            world._stepCritters(world.physics.timeStep)
            world._stepFightRoom(world.physics.timeStep)
            world._forecastDanger()
            if (world.player && !world.fallen) {
                world.fightRecord.seconds += world.physics.timeStep
                world.runSeconds += world.physics.timeStep
            }
        }
    }

    // In a dungeon, a few times a second, where the next one would stand
    // were the party to leave now: the exit stairs show it. Once the run
    // has ended nextPosition is the next run's
    function _forecastDanger() {
        if (levelType !== "dungeon" || fightRoomActive || deepRoomActive || !player
            || _physicsSteps % 10 !== 0) return
        if (session.connected ? partyFallen : fallen) return
        nextPosition = settleDanger(dangerPosition, partyRecords())
    }

    // Enter on the fallen screen: a new run from depth 0 on a new seed. In
    // a session only the host starts it, for every knight
    function newRun() {
        if (session.connected && !session.isHost) return
        if (masterOpen) return
        let seed
        do {
            seed = Math.floor(Math.random() * 2147483647)
        } while (seed === masterSeed)
        let knights = knightsNow()
        let go = (m, pos) => _startRun(seed, pos, knights, m)
        if (!_masterAsks()) go(null, nextPosition)
        else openMaster({ index: 0, pos: nextPosition, knights: knights, seed: seed, go: go })
    }
    // The next run on seed, from depth 0 with a fresh knight, its first
    // dungeon at position in its range and built with the overrides m
    // (null for the game's own). The host clears its enemies on every
    // node before it tells the others the seed and spawns the next run's;
    // its first dungeon is built for knights
    function _startRun(seed, position, knights, m) {
        console.log("[Game] New run, seed:", seed)
        clearDungeon()
        masterSeed = seed
        master = m || null
        _setDanger(position, position)
        _setKnights(knights)
        if (session.connected && session.isHost) session.goAgain(seed, dangerPosition, partyKnights, master)
        menuOpen = false
        knightPanelOpen = false
        fallen = false
        partyFallen = false
        resetting = false
        fightRoomActive = false
        levelIndex = 0
        levelType = "dungeon"
        _startRunRecord()
        generateDungeon()
        _beginIntro()
        minimap.requestPaint()
    }

    // Esc on the fallen screen: leave the run (and a session) for the title,
    // where the next start rolls a new seed
    function backToTitle() {
        console.log("[Game] Back to the title")
        // The next game from the title starts where this run left the
        // danger: after a fall or out of a village at the next position
        let position = fallen || levelType === "village" ? nextPosition : dangerPosition
        clearDungeon()
        if (session.connected) session.leave()
        _setDanger(position, position)
        menuOpen = false
        knightPanelOpen = false
        fallen = false
        partyFallen = false
        resetting = false
        fightRoomActive = false
        masterSeed = -1
        master = null
        masterAsk = null
        masterPreview = null
        levelIndex = 0
        levelType = "dungeon"
        _startRunRecord()
        dungeonAmbience.halt()
        dungeonMusic.halt()
        villageAmbience.halt()
        villageMusic.halt()
        screen = "title"
    }

    // Track player movement for minimap exploration
    Connections {
        target: player
        function onXWuChanged() { revealAroundPlayer() }
        function onYWuChanged() { revealAroundPlayer() }
    }

    // Lantern lighting mask anchored to the player — only in the dungeon.
    // outerRadius is set larger than the viewport half-diagonal so the dark
    // edge fades off-screen rather than leaving visible pitch-black areas.
    AnchoredMask {
        world: world
        target: player
        enabled: levelType === "dungeon" && !world.fx
        innerRadius: 4
        outerRadius: 18
        color: "#ffb060"
        darkness: "#000000"
        flicker: 0.15
    }

    // --- Atmosphere: light and screen treatment (fx on) ---------------------
    // Coloured lights with wall shadows replace the single lantern mask. The
    // ambient is how much of an unlit spot still shows: in the dungeon next
    // to nothing, so what lies beyond the lantern and the torches stays
    // unseen but for the enemies' glowing eyes; a moonlit dusk in the village.
    LightLayer2d {
        id: lighting
        world: world
        active: world.fx && screen === "game"
        // The Warden's phase 2 turns its room's light (Balance.boss.light)
        ambient: bossLit ? Balance.boss.light.ambient
                 : fightRoomActive ? "#1a1824" : levelType === "village" ? campLook.grade.ambient : look.ambient
        // Little additive glow: it washes colours towards white-grey; the
        // light should reveal the shapes' own colours, not tint them
        glow: 0.1
        falloff: 1.6
        shadowHardness: 2.5
    }

    ScreenFx2d {
        id: screenFxItem
        world: world
        vignette: world.fx ? (campStyled ? campLook.grade.vignette : 0.55) : 0
        vignetteColor: "#000000"
        // Danger rooms run warm, the camps as their look (README: Atmosphere Toolkit)
        temperature: !world.fx ? 0 : bossLit ? Balance.boss.light.temperature
                     : campStyled ? campLook.grade.temperature
                     : dangerLook ? look.temperature : 0.12
        // A touch more colour than flat: darkness already mutes everything
        // outside the light, the lit shapes should stay vivid
        saturation: !world.fx ? 1 : campStyled ? campLook.grade.saturation : 1.15
        contrast: world.fx ? 1.05 : 1
        // The heartbeat sets in below a quarter of the health and grows
        // gently - a warning, not an alarm
        lowHealth: world.lowHealthLevel
    }
    // Low on health: below lowHealthAt of max HP the heartbeat and the
    // fading colours set in clearly and grow as it falls; a potion lifts
    // them off gently rather than at once
    readonly property real lowHealthAt: 0.35
    property real lowHealthLevel: fx && player && !fallen && player.hp < player.maxHp * lowHealthAt
                                  ? 0.5 + 0.5 * (1 - player.hp / (player.maxHp * lowHealthAt)) : 0
    Behavior on lowHealthLevel { NumberAnimation { duration: 900; easing.type: Easing.OutQuad } }
    // The heartbeat itself, lowHealthLevel above 0: a beat every
    // heartPeriod ms, quicker the lower the health, heard and seen as a
    // red edge round the screen that swells on the lub and the dub
    readonly property int heartPeriod: 1100 - 450 * Math.max(0, lowHealthLevel - 0.5) * 2
    property real heartPulse: 0
    Timer {
        id: heartTimer
        interval: world.heartPeriod; repeat: true; triggeredOnStart: true
        running: world.lowHealthLevel > 0.05 && screen === "game"
        onTriggered: {
            heartSound.play()
            world.logSound("sfx/heartbeat", "heartbeat", 0, 0, 1)
            heartBeatAnim.restart()
        }
    }
    SequentialAnimation {
        id: heartBeatAnim
        NumberAnimation { target: world; property: "heartPulse"; to: 1; duration: 60 }
        NumberAnimation { target: world; property: "heartPulse"; to: 0.35; duration: 110 }
        NumberAnimation { target: world; property: "heartPulse"; to: 0.75; duration: 50 }
        NumberAnimation { target: world; property: "heartPulse"; to: 0; duration: 420; easing.type: Easing.OutQuad }
    }
    // Played live from its recipe (sound/cues.json), as the potion is
    SfxPlayer {
        id: heartSound
        source: "../sound/sfx/heartbeat.sfx.json"
        volume: muted ? 0 : 0.9 * world.lowHealthLevel * soundVolume
    }
    // A potion's heal fills the health bar slowly, so it is seen
    property bool _healing: false
    Timer { id: healingTimer; interval: 1000; onTriggered: world._healing = false }
    // The potion drunk: the cork, three gulps and a breath let out
    SfxPlayer {
        id: drinkSound
        source: "../sound/sfx/potion_drink.sfx.json"
        volume: muted ? 0 : 0.8 * soundVolume
    }

    // Screen-space hit feedback used by impact(); null with fx off
    property var screenFx: world.fx ? screenFxApi : null
    QtObject {
        id: screenFxApi
        function hurt() {
            // A faint tint only: the knight's own white flash and the
            // fringe pulse carry the hit; a full red screen on every spit
            // wears the player out
            screenFxItem.flash("#FF3020", 90, 0.12)
            screenFxItem.pulse(0.4, 200)
        }
        function parry() {
            screenFxItem.flash("#FFF0B0", 80, 0.3)
            screenFxItem.pulse(1.0, 320)
        }
        function perfectBlock() {
            let b = Balance.perfectBlock
            screenFxItem.flash(b.flashColor, b.screenFlash * 1000, b.screenFlashOpacity)
            screenFxItem.pulse(b.pulse, b.pulseTime * 1000)
        }
    }

    // Where things that give off light go: above the darkness with fx on
    function glowParent() {
        return fx && lighting.emissive ? lighting.emissive : world.room
    }

    // Walls cast shadows: the occluder map mirrors the level grid
    function updateOccluders() {
        lighting.setOccluderGrid(gridWidth, gridHeight, cellSize,
                                 (cx, cy) => grid[cy] && grid[cy][cx] === cellWall)
    }

    // Minimap with fog of war
    Canvas {
        id: minimap
        objectName: "minimap"
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 10
        width: 150
        height: 150
        z: 1000

        onPaint: {
            var ctx = getContext("2d")
            ctx.fillStyle = "#111"
            ctx.fillRect(0, 0, width, height)

            var scale = width / gridWidth

            // Draw explored cells
            for (var gy = 0; gy < gridHeight; gy++) {
                for (var gx = 0; gx < gridWidth; gx++) {
                    var shown = mapCell(gx, gy)
                    if (shown !== "") {
                        ctx.fillStyle = shown === "rock" ? "#333" : "#666"
                        ctx.fillRect(gx * scale, (gridHeight - 1 - gy) * scale, scale, scale)
                    }
                }
            }

            // Draw player
            if (player) {
                var px = player.xWu / cellSize * scale
                var py = (gridHeight - player.yWu / cellSize) * scale
                ctx.fillStyle = "#4A90A4"
                ctx.beginPath()
                ctx.arc(px, py, 3, 0, Math.PI * 2)
                ctx.fill()
            }

            // The other knights of a session, in their colours, wherever
            // they are - explored or not. Enemies are not shown: the map
            // tells where you have been, not what waits there
            var others = session.remotePlayers || {}
            for (var id in others) {
                var rp = others[id]
                if (!rp) continue
                ctx.fillStyle = String(rp.playerColor)
                ctx.beginPath()
                ctx.arc(rp.xWu / cellSize * scale, (gridHeight - rp.yWu / cellSize) * scale, 3, 0, Math.PI * 2)
                ctx.fill()
            }
        }
        // Own moves repaint it (revealAroundPlayer); the others' moves this
        Timer {
            interval: 250
            repeat: true
            running: session.connected && screen === "game"
            onTriggered: minimap.requestPaint()
        }
    }

    // Exit trigger sensor
    property var exitSensor: null
    property var exitStairs: null
    Component { id: exitStairsComponent; ExitStairs {} }
    property bool resetting: false

    CollisionTracker {
        fixture: exitSensor ? exitSensor.fixture : null
        onBeginContact: (entity) => {
            if (entity === player && !resetting) {
                console.log("[Game] Player reached the exit!")
                if (!session.connected) {
                    resetting = true
                    Qt.callLater(resetDungeon)
                } else {
                    session.reachExit()
                }
            }
        }
    }

    // Host-authoritative level transitions: without this every client
    // regenerates on its own and the worlds silently diverge.
    // The host settles the next danger from every knight's record and
    // sends it with the level
    function _hostAdvanceLevel() {
        if (resetting || masterOpen) return
        let next = levelIndex + 1
        let d = _dangerFor(next)
        let go = (m, pos) => {
            let dd = m || pos !== d.pos ? { pos: pos, next: pos, knights: d.knights, master: m } : d
            session.announceLevel(next, dd.pos, dd.next, dd.knights, m)
            _applyLevelChange(next, dd)
        }
        if (levelTypeOf(next) !== "dungeon" || !_masterAsks()) go(null, d.pos)
        else openMaster({ index: next, pos: d.pos, knights: d.knights, seed: masterSeed, go: go })
    }

    // d: the danger's positions the level is entered at and the knights it
    // is built for ({pos, next, knights})
    function _applyLevelChange(newIndex, d) {
        if (resetting || newIndex === levelIndex) return
        resetting = true
        Qt.callLater(() => {
            _enterLevel(newIndex, d)
            resetting = false
        })
    }

    // The one way to the next level: what the knight carries (its HP, mana,
    // gold, potions, draughts and the smith's upgrades) goes with it, a village follows each dungeon.
    // In a session a knight down rises at the village's camp. d is the
    // danger's positions it is entered at and the knights it is built
    // for, the host's in a session; alone they are settled here, before
    // the knight and its record are gone. d.master is the dungeon's
    // overrides, the dungeon master's
    // True while _enterLevel builds the next level
    property bool _building: false
    // What the knight carries from one level to the next: its HP, mana,
    // gold, pouch, potions, draughts, creel, momentum, the smith's levels
    // and its special; a fresh knight's without one. A reload in the dojo
    // keeps it too (issue #385)
    function knightCarries() {
        return player ? { hp: player.hp, mana: player.mana, gold: player.gold, pouch: player.pouch,
                          potions: player.potions, draughts: player.draughts, creel: player.creel,
                          momentum: player.momentum, levels: smithLevels(player), special: player.special }
                      : { hp: Balance.knight.hp, mana: Balance.knight.mana, gold: 0, pouch: [],
                          potions: 0, draughts: 0, creel: [], momentum: 0, levels: smithLevels(null),
                          special: Balance.specials.order[0] }
    }
    // The knight carries what carried says, as knightCarries() has it
    function _giveKnight(carried) {
        if (!player) return
        for (let line of smithLines) player[line + "Level"] = carried.levels[line]
        player.hp = carried.hp
        player.mana = carried.mana
        player.gold = carried.gold
        player.pouch = carried.pouch
        player.potions = carried.potions
        player.draughts = carried.draughts
        player.creel = carried.creel
        player.momentum = carried.momentum
        player.special = carried.special
    }
    function _enterLevel(newIndex, d) {
        _building = true
        d = d || _dangerFor(newIndex)
        let carried = knightCarries()
        console.log("[Game] Level", newIndex, "carrying HP:", carried.hp, "mana:", carried.mana,
                    "gold:", carried.gold, "gems:", carried.pouch.length, "potions:", carried.potions, "draughts:", carried.draughts,
                    "smith:", JSON.stringify(carried.levels))
        clearDungeon()
        levelIndex = newIndex
        levelType = levelTypeOf(newIndex)
        master = levelType === "dungeon" ? d.master || null : null
        _setDanger(d.pos, d.next)
        _setKnights(d.knights)
        if (levelType === "village")
            generateVillage()
        else
            generateDungeon()
        _giveKnight(carried)
        // A knight still down when the party reaches the camp rises there
        if (session.connected && levelType === "village") _rise("camp")
        _building = false
        _beginIntro()
    }

    // --- The descent intro (issue #316) ---
    // Entering a dungeon - a run's first and each after a camp - shows its
    // depth and its name and counts 3, 2, 1 (Balance.intro) while the
    // world is held: the physics stops as under the solo pause, the
    // knight's swing, shield, dash and whirlwind are refused and no blow
    // lands on a knight or an enemy. The camp, the fight room and the
    // dojo's scenarios have none. The game's own windows show it - Main.qml
    // and the dojo; a bench that builds the game itself turns it on to
    // test it, the others go on without
    property bool descentIntro: Clayground.runsInSandbox
    // The level the intro is for, -1 for none
    property int introLevel: -1
    // When its lead - the depth and the name alone - began on the intro
    // clock, ms; -1 while this node waits for the party
    property real introStartsAt: -1
    // The intro clock, ms: alone it runs while the game is not paused, in
    // a session it is the session clock
    property real introClock: 0
    // When this node arrived in the dungeon, on the intro clock
    property real introArrivedAt: 0
    readonly property real introSeconds: Balance.intro.lead + Balance.intro.beats * Balance.intro.beat
    readonly property bool introOn: introLevel >= 0 && introLevel === levelIndex && levelType === "dungeon"
                                    && !fightRoomActive && screen === "game"
    readonly property bool introWaiting: introOn && introStartsAt < 0
    readonly property bool introHeld: introOn && (introStartsAt < 0 || introClock < introStartsAt + introSeconds * 1000)
    // The beat counted now: 3, 2 and 1 in the count, 0 in the lead, while
    // waiting and once it is over
    readonly property int introBeat: {
        if (!introHeld || introStartsAt < 0) return 0
        let t = (introClock - introStartsAt) / 1000 - Balance.intro.lead
        return t < 0 ? 0 : Math.max(1, Balance.intro.beats - Math.floor(t / Balance.intro.beat))
    }
    // The dungeon's name, the same on every screen of a session
    readonly property string dungeonName: dungeonNameOf(levelSeedNow(), dangerBand(dangerPosition))
    function dungeonNameOf(seed, band) {
        let rand = createRng(seed ^ Balance.intro.salt)
        let a = Balance.intro.adjectives[band], p = Balance.intro.places
        let adjective = a[Math.floor(rand() * a.length)]
        return "The " + adjective + " " + p[Math.floor(rand() * p.length)]
    }
    // A dungeon is built: its intro begins, alone at once, in a session
    // once the host says every knight is there
    function _beginIntro() {
        specialPending = false
        _keepOfferedSpecial()
        if (!descentIntro || levelType !== "dungeon" || fightRoomActive) {
            introLevel = -1
            _recordAfterIntro()
            return
        }
        introStartsAt = -1
        introClock = session.connected ? session.now() : 0
        introArrivedAt = introClock
        introLevel = levelIndex
        _offerSpecials()
        if (!session.connected) {
            if (!specialPending) introStartsAt = 0
            return
        }
        _introFromHost()
        if (introStartsAt >= 0) return
        if (session.isHost) _introCheck()
        else session.reportArrival(session.runSeed, levelIndex, !specialPending)
    }
    // Host: the knights that arrived in each dungeon ("seed:level" ->
    // {nodeId: true}), until its count is set
    property var _introArrivals: ({})
    // picked: false while that knight still chooses its special
    function _introArrival(fromId, seed, level, picked) {
        let key = seed + ":" + level
        let a = _introArrivals[key] || {}
        a[fromId] = picked !== false
        _introArrivals[key] = a
        _introCheck()
    }
    // Host: once every knight has arrived and picked its special, or the
    // wait for one not arrived is over, the count starts on every screen
    // at the same moment of the session clock. A knight that arrived and
    // still chooses holds the count however long it takes (issue #317)
    function _introCheck() {
        if (!session.connected || !session.isHost || !introWaiting || specialPending) return
        let a = _introArrivals[session.runSeed + ":" + levelIndex] || {}
        let others = session.nodeIds().filter(id => id !== session.nodeId)
        if (others.some(id => a[id] === false)) return
        let all = others.every(id => a[id] === true)
        if (!all && session.now() < introArrivedAt + Balance.intro.waitMax * 1000) return
        let at = session.now() + Balance.intro.lag * 1000
        _introArrivals = ({})
        session.publishIntro({ seed: session.runSeed, level: levelIndex, at: at })
        introStartsAt = at
        console.log("[Game] Descent intro of level", levelIndex, all ? "for every knight" : "without a knight not arrived")
    }
    // A joiner: the host's count for the dungeon it waits in
    readonly property var _hostIntro: session.intro
    on_HostIntroChanged: _introFromHost()
    function _introFromHost() {
        let v = session.intro
        if (!introWaiting || !v || v.seed !== session.runSeed || v.level !== introLevel) return
        // A count that starts without this knight's pick (it arrived after
        // the host's wait) takes the special under the keys
        if (specialPending) _pickSpecial(specialOffer[specialSelected] || player.special)
        introStartsAt = v.at
    }
    function _stepIntro() {
        if (session.connected) {
            introClock = session.now()
            _introCheck()
            return
        }
        let now = Date.now()
        // A stall of the frames holds the count rather than skip a beat
        if (!gamePaused) introClock += Math.max(0, Math.min(Balance.intro.maxStep * 1000, now - introTick.last))
        introTick.last = now
    }
    Timer {
        id: introTick
        property real last: 0
        interval: 16
        repeat: true
        running: world.introHeld
        onRunningChanged: last = Date.now()
        onTriggered: world._stepIntro()
    }
    onIntroBeatChanged: if (introBeat > 0) _playIntroBeat(0, "beat" + introBeat)
    onIntroHeldChanged: {
        if (introHeld) return
        // Released: Go, unless the count is long over (a knight that
        // joins the run in this dungeon)
        if (introOn && introStartsAt >= 0
                && introClock <= introStartsAt + (introSeconds + Balance.intro.go) * 1000) {
            _playIntroBeat(Balance.intro.goPitch, "go")
            introGoShow.restart()
        }
        if (screen === "game") _recordAfterIntro()
    }
    // The record's banner that waited, once no intro holds
    function _recordAfterIntro() {
        if (!_recordWaits || introHeld) return
        _recordWaits = false
        _raiseRecordBanner(true)
    }
    // The count's knock: the beats on its own pitch, the release up
    SfxPlayer {
        id: introCountSound
        source: "../sound/sfx/descent_count.sfx.json"
        volume: muted ? 0 : Balance.intro.volume * soundVolume
    }
    function _playIntroBeat(pitch, what) {
        introCountSound.play(1, pitch)
        logSound("sfx/descent_count", what, pitch, 0, 1)
    }

    // --- The knight's special (issue #317) ---
    // Before a dungeon's descent intro counts, the knight picks one of the
    // specials (Balance.specials) for that dungeon: the choice shows while
    // the intro waits, with the depth and the name, and the count starts
    // once it is made - in a session once every knight has made its own.
    // Only the specials in the game are offered; with one there is no
    // choice and the knight has that one. Without an intro (the fight
    // room, the dojo's scenarios, a bench that turns it off) the knight
    // keeps the special it has. specialsAll offers the specials not in the
    // game yet too, for a bench that tests the choice: picked, one does
    // nothing
    property bool specialsAll: false
    readonly property var specialsOffered: Balance.specials.order.filter(
        id => specialsAll || Balance.specials[id].ready === true)
    // This node's knight has its choice to make in this dungeon
    property bool specialPending: false
    readonly property bool specialChoosing: specialPending && introWaiting && !!player
    // The specials on the choice's cards, and the one under the keys or
    // the stick
    property var specialOffer: []
    property int specialSelected: 0
    // The choice's cards: name, line and the mana each costs this knight,
    // its balanced blade's share taken off
    readonly property var specialCards: specialOffer.map(id => ({
        id: id, name: Balance.specials[id].name, line: Balance.specials[id].line,
        mana: player ? player.specialManaOf(id) : Balance.specials[id].mana,
        strongName: Balance.combo[id] ? Balance.combo[id].name : "",
        strongLine: Balance.combo[id] ? Balance.combo[id].line : "" }))
    // The combo for a special's stronger version (Balance.combo, issue
    // #320), as the choice shows it: away from the aim, then towards it,
    // then the special's button, in the moves and the button as they are
    // bound on the device in use; on the keys also the two move keys that
    // make it while the knight aims up or is locked on an enemy
    readonly property string comboHint: {
        let button = controlName("whirlwind")
        if (padInUse || touchControls) return "Combo: the stick away from your aim, then towards it, then " + button
        let k = n => controlTable.keyName(controlTable.key(n))
        return "Combo: away from your aim, then towards it, then " + button
            + "  (aiming up: " + k("moveDown") + " " + k("moveUp") + " " + button + ")"
    }
    // The chosen special's name, for the HUD and the controls hint
    readonly property string specialName: player && Balance.specials[player.special]
                                          ? Balance.specials[player.special].name : ""
    // A special no longer offered gives way to the first that is
    function _keepOfferedSpecial() {
        if (player && specialsOffered.indexOf(player.special) < 0 && specialsOffered.length > 0)
            player.special = specialsOffered[0]
    }
    // The intro begins: with two or more specials the choice opens on the
    // knight's last one
    function _offerSpecials() {
        specialOffer = specialsOffered.slice()
        specialPending = !!player && specialOffer.length > 1
        specialSelected = player ? Math.max(0, specialOffer.indexOf(player.special)) : 0
        if (specialPending) console.log("[Game] The knight chooses its special:", specialOffer.join(", "))
    }
    function _pickSpecial(id) {
        specialPending = false
        player.special = id
        console.log("[Game] The knight picked the special", id, "for level", levelIndex)
    }
    // The knight takes the special id: alone the count starts, in a
    // session the host hears of it. False when no choice is open or id is
    // not offered
    function chooseSpecial(id) {
        if (!specialChoosing || specialOffer.indexOf(id) < 0) return false
        specialSelected = specialOffer.indexOf(id)
        _pickSpecial(id)
        if (!session.connected) introStartsAt = introClock
        else if (session.isHost) _introCheck()
        else session.reportArrival(session.runSeed, levelIndex, true)
        return true
    }
    function moveSpecial(by) {
        specialSelected = Math.max(0, Math.min(specialOffer.length - 1, specialSelected + by))
    }
    // A key while the choice is open: the arrows left and right move along
    // the cards, 1 to 3 take one, Enter, Space or the talk key take the one
    // under the keys. Returns whether it was the choice's. The move keys
    // are the keyboard's stick, which reaches the choice as a pad's does
    // (_padMenu), so they are not handled here too - nor an arrow bound to
    // the move left or right, which would move the choice twice
    function _specialKey(k) {
        let n = specialOffer.length
        if (k === controlTable.key("moveLeft") || k === controlTable.key("moveRight"))
            return false
        if (k === Qt.Key_Left)
            moveSpecial(-1)
        else if (k === Qt.Key_Right)
            moveSpecial(1)
        else if (k >= Qt.Key_1 && k < Qt.Key_1 + n)
            chooseSpecial(specialOffer[k - Qt.Key_1])
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space
                 || k === controlTable.key("talk"))
            chooseSpecial(specialOffer[specialSelected])
        else
            return false
        return true
    }

    // Component factories
    Component { id: playerComponent; Player {} }
    Component { id: enemyComponent; Enemy {} }
    Component { id: wallComponent; Wall {} }
    Component { id: wallFaceComponent; WallFace {} }
    Component { id: torchComponent; Torch {} }
    Component { id: motesComponent; Motes {} }

    function spawnMotes() {
        // Fireflies and embers glow on their own; dust only shows where
        // light falls. A camp's air is its look's
        if (campStyled) {
            let a = campLook.air
            let col = Qt.color(a.color)
            dungeonObjects.push(motesComponent.createObject(a.glows ? glowParent() : world.room, {
                widthWu: xWuMax, heightWu: yWuMax,
                fireflies: a.blink, density: a.density, moteSize: a.size, drift: a.drift,
                color: Qt.rgba(col.r, col.g, col.b, a.alpha),
                pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
                visible: Qt.binding(() => world.fx)
            }))
            return
        }
        let m = motesComponent.createObject(world.room, {
            widthWu: xWuMax, heightWu: yWuMax,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            visible: Qt.binding(() => world.fx)
        })
        dungeonObjects.push(m)
        if (!dangerLook) return
        // The dungeon's air at its danger: dust, and embers glowing on
        // their own
        m.density = look.dust
        m.visible = Qt.binding(() => world.fx && look.dust > 0)
        if (look.emberAir <= 0) return
        let e = motesComponent.createObject(glowParent(), {
            widthWu: xWuMax, heightWu: yWuMax,
            density: look.emberAir, moteSize: 0.05, drift: 0.8,
            color: Qt.rgba(1.0, 0.33, 0.08, 0.9),
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            visible: Qt.binding(() => world.fx)
        })
        dungeonObjects.push(e)
    }
    Component { id: floorComponent; Floor {} }
    Component { id: campfireComponent; Campfire {} }
    Component { id: projectileComponent; Projectile {} }
    Component { id: ballComponent; MetalBall {} }
    Component { id: boltComponent; Bolt {} }
    Component { id: npcComponent; Npc {} }
    Component { id: goldDropComponent; GoldDrop {} }

    // Dialogue panel (bottom-center, hidden by default)
    DialoguePanel {
        id: dialoguePanel
        parent: world
        gold: player ? player.gold : 0
        pad: world.padInUse
        talkKey: world.talkKey
        buyKey: controlTable.padOrKeysName("potion", b => knightPad.label(b))
    }

    // The knight panel (C), on the left under the gold and the potions
    KnightPanel {
        parent: world
        anchors.top: hudGold.bottom
        anchors.left: parent.left
        anchors.topMargin: 48
        anchors.leftMargin: 12
        z: 1500
        visible: knightPanelOpen && player !== null && screen === "game" && !fallen && !menuOpen
        knight: player
        game: world
    }

    // who: the Npc that speaks, which listens while its dialogue is up
    function openDialogue(name, color, lines, wares, who) {
        dialoguePanel.open(name, color, lines, _offered(wares || []), who)
    }
    // The Npc whose dialogue is up, or null
    readonly property var talkingTo: dialoguePanel.visible ? dialoguePanel.speaker : null
    // The innkeeper's wares are always offered; the smith's are made as he
    // is talked to (smithWare), the next level of each upgrade he may sell,
    // and first, while the pouch holds gems, his offer for them (gemWare)
    function _offered(wares) {
        let out = []
        for (let w of wares) {
            let offer = w.id === "potion" || w.id === "draught" ? w
                : w.id === "gems" ? gemWare() : w.id === "fish" ? fishWare() : smithWare(w.id)
            if (offer) out.push(offer)
        }
        return out
    }

    // --- The smith's upgrades (issues #38, #81, #98) ---
    // Each lasts the run and has levels (Balance.shop): one level per
    // camp, the next above the knight's, and higher levels only deeper
    readonly property var smithLines: ["sword", "shield", "harness", "blade", "boots"]
    // The knight's levels, {sword, shield, harness, blade, boots}; all 0 for none
    function smithLevels(knight) {
        let out = {}
        for (let line of smithLines) out[line] = knight ? knight[line + "Level"] : 0
        return out
    }
    // The highest level the smith of this camp sells: the camp after depth
    // d reaches level L once d is levelDepth[L - 1]
    function smithLimit() {
        return Balance.shop.levelDepth.filter(d => d <= depth).length
    }
    // The ware of the next level of line, or null where the smith sells
    // none: the knight has the last level, the next one is above this
    // camp's limit, or it bought a level here already
    function smithWare(line) {
        if (!player || player.smithDone || smithLines.indexOf(line) < 0) return null
        let level = player[line + "Level"] + 1
        if (level > smithLimit() || level > Balance.shop.upgradePrice.length) return null
        return { id: line, level: level, price: Balance.shop.upgradePrice[level - 1],
                 label: smithName(line, level) + " (" + smithGives(line, level) + ")" }
    }
    // A level's name, "Lighter harness II" ("Lighter harness" for level
    // 0), and what it gives, "a dash costs 4 mana": the smith's offer and
    // the knight panel say the same
    function smithName(line, level) {
        let name = line === "sword" ? "Sharpened sword" : line === "shield" ? "Reinforced shield"
            : line === "harness" ? "Lighter harness" : line === "boots" ? "Swift boots" : "Balanced blade"
        return level < 1 ? name : name + " " + (["I", "II", "III", "IV", "V"][level - 1] || String(level))
    }
    // The mana the chosen special costs with the balanced blade of level
    function _bladeMana(level) {
        let s = Balance.specials[player ? player.special : Balance.specials.order[0]]
        return Math.round(s.mana * Balance.shop.bladeShare[Math.min(level, Balance.shop.bladeShare.length) - 1])
    }
    function smithGives(line, level) {
        let sh = Balance.shop, i = level - 1
        return line === "sword" ? "+" + sh.swordAtk[i] + " damage"
            : line === "shield" ? "a block lets " + Math.round(sh.shieldBlockedShare[i] * 100)
                                  + " % through, costs " + sh.shieldBlockMana[i] + " mana"
            : line === "harness" ? "a dash costs " + sh.harnessDashMana[i] + " mana"
            : line === "boots" ? "walk " + Math.round((sh.bootsSpeed[i] / Balance.knight.moveSpeed - 1) * 100) + " % faster"
            : "a " + specialName.toLowerCase() + " costs " + _bladeMana(level) + " mana"
    }

    // --- The village's wares (issue #38) ---
    // Bought with this node's knight's own gold. A potion is kept for key 1,
    // a draught for key 2; a smith's level lasts the run
    function buyWare(ware) {
        if (!player || player.fallen) return false
        if (ware.id === "gems") return sellGems()
        if (ware.id === "fish") return sellFish()
        let inn = ware.id === "potion" || ware.id === "draught"
        // The smith sells only what he offers now: a ware from before the
        // knight bought here, or above the camp's limit, is refused
        let offer = inn ? ware : smithWare(ware.id)
        if (!offer) return false
        if (player.gold < offer.price) {
            dialoguePanel.note = "You'll need " + offer.price + " gold for that."
            return false
        }
        player.gold -= offer.price
        if (ware.id === "potion") {
            player.potions++
            dialoguePanel.note = "One potion. Drink it when it counts."
        } else if (ware.id === "draught") {
            player.draughts++
            dialoguePanel.note = "A mana draught. It'll fill you up when the shield runs dry."
        } else {
            player[ware.id + "Level"] = offer.level
            player.smithDone = true
            dialoguePanel.note = {
                sword: "There. That edge will bite deeper.",
                shield: "There. That shield will let less through.",
                harness: "There. Lighter on your feet now.",
                blade: "There. It'll spin true in your hand.",
                boots: "There. Those will carry you quicker."
            }[ware.id]
        }
        dialoguePanel.wares = _offered(dialoguePanel.wares)
        console.log("[Game] Bought", ware.id + (inn ? "" : " level " + offer.level), "for",
                    offer.price, "gold,", player.gold, "left")
        return true
    }
    function drinkPotion() {
        if (!player) return 0
        _healing = true
        healingTimer.restart()
        let healed = player.drinkPotion()
        if (healed > 0) {
            spawnDamageNumber(player.xWu, player.yWu, "+" + healed, "#44CC44")
            if (screenFx) screenFxItem.flash("#FFB060", 500, 0.16)
            drinkSound.play()
            logSound("sfx/potion_drink", "potion", 0, 0, 1)
        } else {
            _healing = false
        }
        return healed
    }
    function drinkDraught() {
        if (!player) return 0
        let gained = player.drinkDraught()
        if (gained > 0) spawnDamageNumber(player.xWu, player.yWu, "+" + Math.round(gained), "#B080E0")
        return gained
    }

    // Death particle
    Component {
        id: deathParticleComp
        Rectangle {
            id: _dp
            property real pixelPerUnit: 1
            property real xWu: 0
            property real yWu: 0
            property real widthWu: 0.2
            property real heightWu: 0.2
            property real velX: 0
            property real velY: 0
            x: xWu * pixelPerUnit
            y: parent ? parent.height - yWu * pixelPerUnit : 0
            width: widthWu * pixelPerUnit
            height: heightWu * pixelPerUnit
            radius: width * 0.3
            rotation: Math.random() * 360
            SequentialAnimation {
                running: true
                ParallelAnimation {
                    NumberAnimation { target: _dp; property: "xWu"; to: _dp.xWu + _dp.velX; duration: 500; easing.type: Easing.OutQuad }
                    NumberAnimation { target: _dp; property: "yWu"; to: _dp.yWu + _dp.velY; duration: 500; easing.type: Easing.OutQuad }
                    NumberAnimation { target: _dp; property: "opacity"; from: 1.0; to: 0; duration: 500 }
                    NumberAnimation { target: _dp; property: "widthWu"; to: 0.05; duration: 500 }
                    NumberAnimation { target: _dp; property: "heightWu"; to: 0.05; duration: 500 }
                }
                ScriptAction { script: _dp.destroy() }
            }
        }
    }

    // Dungeon generation constants
    readonly property int cellSize: 2      // Each grid cell = 2x2 world units (for 2-wide hallways)
    readonly property int wallThickness: 1

    // Cell types for the grid
    readonly property int cellWall: 0
    readonly property int cellFloor: 1
    readonly property int cellRoom: 2
    readonly property int cellHallway: 3

    // Grid dimensions (in cells, not world units)
    readonly property int gridWidth: Math.floor(xWuMax / cellSize)
    readonly property int gridHeight: Math.floor(yWuMax / cellSize)

    // Dungeon data
    property var grid: []
    property var rooms: []

    // Minimap exploration
    property var exploredCells: []
    property int revealRadius: 6

    function generateDungeon() {
        if (masterSeed < 0)
            masterSeed = Math.floor(Math.random() * 2147483647)
        let levelSeed = levelSeedNow()
        rng = createRng(levelSeed)
        console.log("[Game] Seed:", masterSeed, "Level:", levelIndex, "LevelSeed:", levelSeed)
        // Nothing lost here yet: were the party to leave at once, the next
        // dungeon would stand there, and the stairs show it from the start
        nextPosition = settleDanger(dangerPosition, [{ lost: 0, fell: false }])
        console.log("[Game] Grid size:", gridWidth, "x", gridHeight, "cells")

        // Steps 1 to 4c: the grid carved and its features, doors and
        // secret rooms laid out (carveDungeon); a secret room's cells stay
        // rock until opened
        initExploredCells()
        let spec = dungeonSpec(dangerPosition, master)
        // Every Balance.boss.every-th dungeon ends in the Warden's room
        spec.boss = isBossDepth(depth)
        let plan = carveDungeon(levelSeed, spec.band, featureShowcase, rng, spec)
        let featureList = plan.features
        let doorList = plan.doors
        _takeSecrets(plan.secrets)

        // Step 5: Convert grid to actual game objects
        buildDungeonFromGrid()
        let veinCells = featureList.filter(f => f.kind === "vein").map(f => f.wgx + "," + f.wgy)
        placeRockFaces(veinCells)
        placeRoomTorches(createRng(levelSeed ^ 0x5bd1e995), look, veinCells)
        placeDebris(createRng(levelSeed ^ 0x2c1b3c6d), look)
        placeFeatures(featureList)
        placeDoors(doorList)
        placeSecrets()
        let holeList = planHoles(levelSeed, featureList)
        placeHoles(holeList)
        placeDeepTravellers(planDeepTravellers(levelSeed, featureList, holeList))

        // Step 6: Spawn player in first room
        if (rooms.length > 0) {
            let startRoom = rooms[0]
            let px = (startRoom.x + startRoom.w / 2) * cellSize
            let py = (startRoom.y + startRoom.h / 2) * cellSize
            console.log("[Game] Spawning player at:", px, py)
            spawnPlayer(px, py)
            // Step 6b: the critters, clear of where the knights come in
            if (levelType === "dungeon") placeCritters(planCritters(levelSeed, px, py))
        }

        // Step 7: Block the entrance so player can't backtrack
        blockEntrance()

        // Step 8: Place exit trigger sensor at the north edge
        placeExitSensor()

        // Step 9: Spawn enemies across non-start rooms with tier variation
        let warden = null
        for (let e of rollEnemies(rooms, spec.rolls(danger, partyKnights), rng, spec.boss)) {
            if (e.type === "warden") warden = e
            else spawnEnemy(e.x, e.y, e.tier, e.type, partyKnights)
        }

        // Step 9b: the boss room's gates and the Warden, asleep in its
        // middle (issue #274)
        if (warden) placeBossRoom(warden)

        // Bind player controls
        if (player) {
            player.moveX = Qt.binding(() => knightMoveX)
            player.moveY = Qt.binding(() => knightMoveY)
            // Mouse aiming: bind screen coords for facing calculation
            player.mouseScreenX = Qt.binding(() => mouseInput.mouseX)
            player.mouseScreenY = Qt.binding(() => mouseInput.mouseY)
            player.padAim = Qt.binding(() => knightPad.aiming)
            player.padAimAngle = Qt.binding(() => knightPad.aimAngle)
            player.playerScreenX = Qt.binding(() => playerScreenX)
            player.playerScreenY = Qt.binding(() => playerScreenY)
            gameCamera.target = player
            revealAroundPlayer()  // Initial reveal
        }

        // The secret rooms the host's party opened here already, the
        // things it broke, and the plates it set off, for a node that
        // joins late
        _applySecrets(_sessionSecrets)
        _applyBroken(_sessionBroken)
        _applySprung(_sessionSprung)
        _applyDoors(_sessionDoors)
        _applyVeins(_sessionVeins)
        _applyHoles(_sessionHoles, true)
        _applyDeep(_sessionDeep, true)

        // Spawn remote players for multiplayer
        if (rooms.length > 0) {
            let startRoom = rooms[0]
            session.spawnRemotePlayers((startRoom.x + startRoom.w / 2) * cellSize,
                                (startRoom.y + startRoom.h / 2) * cellSize)
        }

        console.log("[Game] generateDungeon() complete")
    }

    // The level seed the level played now is built on: the master's when
    // it set one, else the run's seed's for the level
    function levelSeedNow() {
        return master && master.seed !== undefined ? master.seed : deriveSeed(masterSeed, levelIndex)
    }
    // What a dungeon at position is built from, with the master's
    // overrides m (null for the game's own): its band, its rooms' count
    // range, the feature kinds' table and its spawn rolls at a danger for
    // knights (spawnRolls, with the enemies per room and the share of
    // rooms with a lead m sets). position left out is the middle of the
    // range
    function dungeonSpec(position, m) {
        let sb = Balance.spawn
        let spec = { band: position === undefined ? 1 : dangerBand(position),
                     roomsMin: sb.roomsMin, roomsMax: sb.roomsMax, kinds: Balance.dungeon.kinds,
                     enemiesPerRoom: undefined, leadShare: undefined }
        spec.rolls = (d, knights) => {
            let rolls = Object.assign(spawnRolls(d, knights), { perRoom: spec.enemiesPerRoom })
            if (spec.leadShare !== undefined) rolls.leadShare = spec.leadShare
            return rolls
        }
        if (!m) return spec
        if (m.rooms !== undefined) spec.roomsMin = spec.roomsMax = m.rooms
        if (m.enemies !== undefined) spec.enemiesPerRoom = m.enemies
        if (m.leads !== undefined) spec.leadShare = m.leads
        // A feature row's per room, split between its kinds, at every band
        let kinds = {}
        for (let k in Balance.dungeon.kinds) kinds[k] = Object.assign({}, Balance.dungeon.kinds[k])
        for (let row of Balance.dungeonMaster.settings) {
            if (!row.kinds || m[row.key] === undefined) continue
            let shares = splitShare(m[row.key], row.kinds.map(k => kinds[k].perRoom[spec.band]))
            row.kinds.forEach((k, i) => kinds[k].perRoom = [shares[i], shares[i], shares[i]])
        }
        spec.kinds = kinds
        return spec
    }
    // total split by weights: its whole number in whole shares, the
    // largest remainders first, and its fraction in proportion, so a
    // whole total gives that many to a room
    function splitShare(total, weights) {
        let sum = weights.reduce((a, b) => a + b, 0)
        let w = weights.map(x => sum > 0 ? x / sum : 1 / weights.length)
        let whole = Math.floor(total + 1e-9), frac = Math.max(0, total - whole)
        let out = w.map(x => Math.floor(x * whole))
        let left = whole - out.reduce((a, b) => a + b, 0)
        let order = w.map((x, i) => i).sort((a, b) => (w[b] * whole - out[b]) - (w[a] * whole - out[a]) || w[b] - w[a])
        for (let i = 0; i < left; i++) out[order[i % order.length]]++
        return out.map((n, i) => n + frac * w[i])
    }

    // Steps 1 to 4c of a dungeon, the same for the one built
    // (generateDungeon) and the one the witch reads (secretsOf), on the
    // live grid: the grid filled with walls, the rooms drawn from rand and
    // carved, the chain of corridors, the entrance and the exit, the loops;
    // then its features, doors and secret rooms laid out on it, without
    // touching the world: {features, doors, secrets}
    function carveDungeon(levelSeed, band, showcase, rand, spec) {
        spec = spec || dungeonSpec(undefined, null)
        // Step 1: Initialize grid with walls
        initializeGrid()

        // Step 2: Place rooms
        placeRooms(spec.roomsMin, spec.roomsMax, Balance.spawn.roomSizeMin,
                   Balance.spawn.roomSizeMax, rand)
        // A boss dungeon's last room, the one the exit's shaft leaves
        // from, is the Warden's: no feature, door or secret room in it
        bossRoom = spec.boss === true && rooms.length > 1 ? rooms[rooms.length - 1] : null

        // Step 3: Connect rooms with spanning tree
        connectRooms()

        // Step 4: Add entrance (south) and exit (north)
        addEntranceAndExit()

        // Step 4b: Close loops with corridors off the chain
        addLoops(createRng(levelSeed ^ 0x4c6f6f70), Balance.dungeon.extraCorridors[band])

        // Step 4c: Lay out the features, the doors and the secret rooms
        let features = planFeatures(levelSeed, band, showcase, spec.kinds)
        let doors = planDoors(levelSeed, band, showcase)
        return { features: features, doors: doors,
                 secrets: planSecrets(levelSeed, band, showcase, features, doors) }
    }

    function initializeGrid() {
        grid = []
        for (let y = 0; y < gridHeight; y++) {
            let row = []
            for (let x = 0; x < gridWidth; x++) {
                row.push(cellWall)
            }
            grid.push(row)
        }
        console.log("[Game] Grid initialized:", grid.length, "rows")
    }

    function initExploredCells() {
        exploredCells = []
        for (let y = 0; y < gridHeight; y++) {
            let row = []
            for (let x = 0; x < gridWidth; x++) {
                row.push(false)
            }
            exploredCells.push(row)
        }
    }

    function revealAroundPlayer() {
        if (!player) return
        let px = Math.floor(player.xWu / cellSize)
        let py = Math.floor(player.yWu / cellSize)

        for (let dy = -revealRadius; dy <= revealRadius; dy++) {
            for (let dx = -revealRadius; dx <= revealRadius; dx++) {
                let gx = px + dx
                let gy = py + dy
                if (gx >= 0 && gx < gridWidth && gy >= 0 && gy < gridHeight) {
                    if (dx*dx + dy*dy <= revealRadius*revealRadius) {
                        exploredCells[gy][gx] = true
                    }
                }
            }
        }
        minimap.requestPaint()
    }

    function placeRooms(minRooms, maxRooms, minSize, maxSize, rand) {
        rooms = planRooms(minRooms, maxRooms, minSize, maxSize, rand || rng)
        // Carve the rooms into the grid
        for (let room of rooms)
            for (let y = room.y; y < room.y + room.h; y++)
                for (let x = room.x; x < room.x + room.w; x++)
                    grid[y][x] = cellRoom
        console.log("[Game] Placed", rooms.length, "rooms")
    }

    // The rooms of a dungeon, drawn from rand without touching the grid,
    // sorted by Y position (bottom to top) for the spanning tree. Only
    // they and rollEnemies draw from the level's rng, so the witch can
    // read the next dungeon's enemies off its seed (foretell)
    function planRooms(minRooms, maxRooms, minSize, maxSize, rand) {
        let out = []
        let numRooms = minRooms + Math.floor(rand() * (maxRooms - minRooms + 1))
        let attempts = 0
        let maxAttempts = 100

        while (out.length < numRooms && attempts < maxAttempts) {
            attempts++

            // Random room size (in cells)
            let rw = minSize + Math.floor(rand() * (maxSize - minSize + 1))
            let rh = minSize + Math.floor(rand() * (maxSize - minSize + 1))

            // Random position (leave 1 cell border for walls)
            let rx = 1 + Math.floor(rand() * (gridWidth - rw - 2))
            let ry = 1 + Math.floor(rand() * (gridHeight - rh - 2))

            // Check if room overlaps with existing rooms (with 1 cell padding)
            let overlaps = false
            for (let room of out) {
                if (rx < room.x + room.w + 1 &&
                    rx + rw + 1 > room.x &&
                    ry < room.y + room.h + 1 &&
                    ry + rh + 1 > room.y) {
                    overlaps = true
                    break
                }
            }
            if (!overlaps) out.push({x: rx, y: ry, w: rw, h: rh})
        }

        out.sort((a, b) => a.y - b.y)
        return out
    }

    // The enemies of a dungeon with these rooms and spawn rolls (spawnRolls,
    // or a dungeonSpec's rolls),
    // drawn from rand: [{x, y, tier, type, room}] in wu, across the rooms
    // but the first, the knights' start (room counts from 0 there), dealt
    // in turn; the rooms dealLeads picks get their lead first, a tough
    // enemy, the rest is fodder in the table's mix (dealTiers). In a boss
    // dungeon (boss true) the last room holds the Warden alone, last of
    // them, in its middle: it is that room's lead, so the other rooms get
    // one lead fewer and the table's share of rooms with a lead holds
    function rollEnemies(rms, sb, rand, boss) {
        let out = []
        if (rms.length < 2) return out
        // A boss dungeon's last room holds the Warden alone
        boss = boss === true && rms.length > 2
        let spawnRooms = boss ? rms.slice(1, rms.length - 1) : rms.slice(1)
        // perRoom, when the rolls have it, sets the count: that many to a
        // room, rounded over all of them; the roll is drawn all the same
        let roll = rand()
        let numEnemies = sb.perRoom !== undefined ? Math.round(sb.perRoom * spawnRooms.length)
                                                  : sb.enemiesMin + Math.floor(roll * (sb.enemiesMax - sb.enemiesMin + 1))
        let leads = dealLeads(spawnRooms.length + (boss ? 1 : 0), Math.min(numEnemies, spawnRooms.length),
                              sb.leadShare, rand, boss ? 1 : 0)
        let tiers = dealTiers(numEnemies - leads.length, numEnemies, sb, rand)
        let fodder = 0
        for (let i = 0; i < numEnemies; i++) {
            let r = i % spawnRooms.length
            let room = spawnRooms[r]
            let ex = (room.x + 1 + rand() * (room.w - 2)) * cellSize
            let ey = (room.y + 1 + rand() * (room.h - 2)) * cellSize
            let tier = i < spawnRooms.length && leads.indexOf(r) >= 0 ? 2 : tiers[fodder++]
            // Enemy type: guardian, spitter, else grunt; a lead may be a
            // slinger (issue #322), and the others share the rest of the
            // roll out as before
            let typeRoll = rand()
            let sc = tier === 2 ? (sb.slingerChance || 0) : 0
            if (sc > 0 && typeRoll < sc) {
                out.push({x: ex, y: ey, tier: tier, type: "slinger", room: r})
                continue
            }
            if (sc > 0) typeRoll = (typeRoll - sc) / (1 - sc)
            let guardianChance = tier === 2 ? sb.guardianChanceTough : sb.guardianChance
            let type = typeRoll < guardianChance ? "guardian"
                : typeRoll < guardianChance + sb.spitterChance ? "spitter" : "grunt"
            out.push({x: ex, y: ey, tier: tier, type: type, room: r})
        }
        if (boss) {
            let b = rms[rms.length - 1], s = Balance.boss.size
            out.push({x: (b.x + b.w / 2) * cellSize - s / 2, y: (b.y + b.h / 2) * cellSize + s / 2,
                      tier: 2, type: "warden", room: rms.length - 2})
        }
        return out
    }

    function connectRooms() {
        if (rooms.length < 2) return

        // Simple spanning tree: connect each room to the next
        for (let i = 0; i < rooms.length - 1; i++) {
            let roomA = rooms[i]
            let roomB = rooms[i + 1]

            // Get center of each room
            let ax = Math.floor(roomA.x + roomA.w / 2)
            let ay = Math.floor(roomA.y + roomA.h / 2)
            let bx = Math.floor(roomB.x + roomB.w / 2)
            let by = Math.floor(roomB.y + roomB.h / 2)

            // Carve L-shaped hallway
            carveHallway(ax, ay, bx, by)
        }
    }

    // The corridors off the chain (addLoops): [{a, b, cells}], a and b the
    // rooms' indices, cells the [gx, gy] it carved out of the rock
    property var loopCorridors: []

    // count more corridors, each between two rooms close but not
    // neighbours in the chain, so the dungeon has loops. rand is their own
    // stream of the level's seed, so the rooms, the enemies and the
    // witch's reading stay as the seed has them. Each pick is one of the
    // dungeon.loopChoice closest pairs left (the gap between the rooms, in
    // cells), carved L-shaped centre to centre as the chain's are, the
    // stream choosing which leg comes first. A corridor is taken only if
    // each of its cells outside its two rooms lies in no third room nor
    // beside one, beside its own two only where it steps into them, not on
    // or beside the entrance's or the exit's shaft, and it carves at least
    // one new cell; else its other leg is tried, then the next pair. Fewer
    // than count only when no pair is left
    function addLoops(rand, count) {
        loopCorridors = []
        let n = rooms.length
        let inRoom = (r, gx, gy) => gx >= r.x && gx < r.x + r.w && gy >= r.y && gy < r.y + r.h
        let centre = r => [Math.floor(r.x + r.w / 2), Math.floor(r.y + r.h / 2)]
        let start = rooms[0], end = rooms[n - 1]
        let shaft = (gx, gy) => (Math.abs(gx - entranceGridX) <= 1 && gy < start.y)
                                || (Math.abs(gx - exitGridX) <= 1 && gy >= end.y + end.h)
        let pairs = []
        for (let i = 0; i < n; i++)
            for (let j = i + 2; j < n; j++) {
                let a = rooms[i], b = rooms[j]
                let gap = Math.max(0, b.x - (a.x + a.w), a.x - (b.x + b.w))
                        + Math.max(0, b.y - (a.y + a.h), a.y - (b.y + b.h))
                pairs.push({ a: i, b: j, gap: gap })
            }
        pairs.sort((p, q) => p.gap - q.gap || p.a - q.a || p.b - q.b)

        let beside = (r, c) => {
            let inX = c[0] >= r.x && c[0] < r.x + r.w, inY = c[1] >= r.y && c[1] < r.y + r.h
            let nearX = c[0] >= r.x - 1 && c[0] <= r.x + r.w, nearY = c[1] >= r.y - 1 && c[1] <= r.y + r.h
            return nearX && nearY && (inX || inY)
        }
        let clear = (path, p) => {
            let fresh = 0
            for (let i = 0; i < path.length; i++) {
                let c = path[i]
                if (inRoom(rooms[p.a], c[0], c[1]) || inRoom(rooms[p.b], c[0], c[1])) continue
                if (shaft(c[0], c[1])) return -1
                for (let k = 0; k < n; k++) {
                    if (!beside(rooms[k], c)) continue
                    // Its own two rooms only where it steps in or out,
                    // never along their walls
                    let step = (k === p.a || k === p.b)
                        && [path[i - 1], path[i + 1]].some(q => q && inRoom(rooms[k], q[0], q[1]))
                    if (!step) return -1
                }
                if (grid[c[1]][c[0]] === cellWall) fresh++
            }
            return fresh
        }

        while (loopCorridors.length < count && pairs.length > 0) {
            let pick = Math.floor(rand() * Math.min(Balance.dungeon.loopChoice, pairs.length))
            let p = pairs.splice(pick, 1)[0]
            let ca = centre(rooms[p.a]), cb = centre(rooms[p.b])
            let flip = rand() < 0.5
            for (let first of [flip, !flip]) {
                let path = lPath(ca[0], ca[1], cb[0], cb[1], first)
                if (clear(path, p) <= 0) continue
                let cells = path.filter(c => grid[c[1]][c[0]] === cellWall)
                for (let c of cells) grid[c[1]][c[0]] = cellHallway
                loopCorridors.push({ a: p.a, b: p.b, cells: cells })
                break
            }
        }
        console.log("[Game] Closed", loopCorridors.length, "loops of", count)
    }

    // The cells of an L from (x1, y1) to (x2, y2), both ends in: along x
    // first when acrossFirst, else along y first
    function lPath(x1, y1, x2, y2, acrossFirst) {
        let out = []
        let mx = acrossFirst ? x2 : x1, my = acrossFirst ? y1 : y2
        let walk = (fx, fy, tx, ty) => {
            let dx = Math.sign(tx - fx), dy = Math.sign(ty - fy)
            for (let x = fx, y = fy; ; x += dx, y += dy) {
                out.push([x, y])
                if (x === tx && y === ty) break
            }
        }
        walk(x1, y1, mx, my)
        out.pop()
        walk(mx, my, x2, y2)
        return out
    }

    function carveHallway(x1, y1, x2, y2) {
        // Carve horizontal first, then vertical (L-shape)
        let x = x1
        let y = y1

        // Horizontal segment
        let dx = x2 > x1 ? 1 : -1
        while (x !== x2) {
            if (grid[y][x] === cellWall) {
                grid[y][x] = cellHallway
            }
            x += dx
        }

        // Vertical segment
        let dy = y2 > y1 ? 1 : -1
        while (y !== y2) {
            if (grid[y][x] === cellWall) {
                grid[y][x] = cellHallway
            }
            y += dy
        }
    }

    function addEntranceAndExit() {
        if (rooms.length === 0) return

        // Entrance: carve path from bottom room to south edge
        let startRoom = rooms[0]
        let entranceX = Math.floor(startRoom.x + startRoom.w / 2)
        for (let y = 0; y < startRoom.y; y++) {
            grid[y][entranceX] = cellHallway
        }

        // Exit: carve path from top room to north edge
        let endRoom = rooms[rooms.length - 1]
        let exitX = Math.floor(endRoom.x + endRoom.w / 2)
        for (let y = endRoom.y + endRoom.h; y < gridHeight; y++) {
            grid[y][exitX] = cellHallway
        }

        entranceGridX = entranceX
        exitGridX = exitX
        console.log("[Game] Added entrance at x=", entranceX, "exit at x=", exitX)
    }

    function buildDungeonFromGrid() {
        // Create floor for entire dungeon area
        let floorObj = floorComponent.createObject(world.room, {
            xWu: 0, yWu: yWuMax, widthWu: xWuMax, heightWu: yWuMax,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            fx: Qt.binding(() => world.fx),
            style: levelType === "village" && !fightRoomActive ? "earth" : "stone",
            seed: (levelIndex * 0.137) % 1
        })
        if (dangerLook) {
            floorObj.crackShare = look.crackShare
            floorObj.moss = look.moss
        }
        dungeonObjects.push(floorObj)

        // Create merged walls using run-length encoding
        let wallCount = createMergedWalls()

        // Create boundary walls
        createBoundaryWalls()
        createWallFaces()
        createWallRims()
        updateOccluders()
        spawnMotes()

        console.log("[Game] Built dungeon with", wallCount, "merged walls")
    }

    function createMergedWalls() {
        // Run-length encoding: merge consecutive wall cells horizontally
        let wallCount = 0

        for (let gy = 0; gy < gridHeight; gy++) {
            let gx = 0
            while (gx < gridWidth) {
                if (grid[gy][gx] === cellWall) {
                    // Found start of wall run, find its length; a secret
                    // room's cells run apart, so opening it takes them away
                    let startX = gx, secret = _secretOf(gx, gy)
                    while (gx < gridWidth && grid[gy][gx] === cellWall && _secretOf(gx, gy) === secret) {
                        gx++
                    }
                    let runLength = gx - startX

                    // Create single wall for entire run
                    let wx = startX * cellSize
                    let wy = gy * cellSize
                    let ww = runLength * cellSize
                    _keepSecretBuilt(secret, createWallAt(wx, wy + cellSize, ww, cellSize))
                    wallCount++
                } else {
                    gx++
                }
            }
        }

        return wallCount
    }

    function createBoundaryWalls() {
        // South wall (with entrance gap handled by grid)
        // North wall (with exit gap handled by grid)
        // West wall
        createWallAt(0, yWuMax, wallThickness, yWuMax)
        // East wall
        createWallAt(xWuMax - wallThickness, yWuMax, wallThickness, yWuMax)
    }

    function createWallAt(wx, wy, ww, wh) {
        let wall = wallComponent.createObject(world.room, {
            xWu: wx, yWu: wy, widthWu: ww, heightWu: wh,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            world: world.physics,
            categories: catWall,
            collidesWith: catPlayer | catEnemy | catProjectile,
            fx: Qt.binding(() => world.fx)
        })
        if (campStyled) wall.color = campLook.rock
        dungeonObjects.push(wall)
        return wall
    }

    // Torches on the north wall of each room. Decoration draws from its own
    // generator so the layout and enemies stay identical to a seed without it.
    // With a look (Balance.danger.looks) only its torchShare of them burn,
    // in its torch colour
    property var torches: []
    // The wall cells the torches stand on, "gx,gy": a spawn hole keeps
    // off them (planHoles)
    property var _torchCells: ({})
    // A torch whose spot holds a vein (veinCells, "gx,gy") takes the
    // nearest spot of its wall without one and without the wall's other
    // torch, the stream drawn the same
    function placeRoomTorches(decoRng, look, veinCells) {
        let veined = {}
        for (let c of veinCells || []) veined[c] = true
        torches = []
        _torchCells = ({})
        for (let room of rooms) {
            let gy = room.y + room.h
            if (gy >= gridHeight) continue
            let spots = []
            for (let gx = room.x; gx < room.x + room.w; gx++)
                if (grid[gy][gx] === cellWall && grid[gy - 1][gx] !== cellWall && _secretOf(gx, gy) < 0)
                    spots.push(gx)
            if (spots.length === 0) continue
            let count = room.w >= 7 && spots.length >= 4 ? 2 : 1
            let lit = {}
            for (let i = 0; i < count; i++) {
                // Spread two torches across the wall, one sits near the middle
                let t = count === 1 ? 0.5 : (i === 0 ? 0.25 : 0.75)
                t += (decoRng() - 0.5) * 0.15
                let at = Math.max(0, Math.min(spots.length - 1, Math.round(t * (spots.length - 1))))
                let free = spots.map((x, i) => i).filter(i => !veined[spots[i] + "," + gy] && !lit[spots[i]])
                    .sort((a, b) => Math.abs(a - at) - Math.abs(b - at))
                let gx = free.length > 0 ? spots[free[0]] : -1
                if (look && decoRng() >= look.torchShare) continue
                if (gx < 0) continue
                lit[gx] = true
                _torchCells[gx + "," + gy] = true
                placeTorch(gx * cellSize + cellSize / 2, gy * cellSize + wallFaceWu * 0.75,
                           look ? look.torch : undefined)
            }
        }
    }

    // What lies on the floor of each room but the first at the look's
    // danger: old stains, bones and embers, each kind look.<kind> per room
    // on average, laid out from the level's seed
    Component { id: debrisComponent; Debris {} }
    function placeDebris(decoRng, look) {
        for (let room of rooms.slice(1)) {
            for (let kind of ["stains", "bones", "embers"]) {
                // A whole number per room, its fraction a chance of one more
                let n = Math.floor(look[kind] + decoRng())
                for (let i = 0; i < n; i++) {
                    let x = (room.x + 1 + decoRng() * (room.w - 2)) * cellSize
                    let y = (room.y + 1 + decoRng() * (room.h - 2)) * cellSize
                    let seed = decoRng()
                    let props = {
                        xWu: x, yWu: y, seed: seed,
                        pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
                        visible: Qt.binding(() => world.fx)
                    }
                    let o = kind === "stains"
                        ? stainComp.createObject(world.room, Object.assign(props, {
                              color: "#2E1A14", sizeWu: 1.0 + 0.6 * seed }))
                        : debrisComponent.createObject(kind === "embers" ? glowParent() : world.room,
                              Object.assign(props, { kind: kind, sizeWu: 0.8 + 0.3 * seed }))
                    if (o) dungeonObjects.push(o)
                    if (o && kind === "bones") bonePiles.push(o)
                }
            }
        }
    }
    // The heaps of bones still lying on the floor: a swing or a whirlwind
    // that reaches one breaks it (Player._breakBones), only on this screen
    property var bonePiles: []
    // A heap breaks: bone splinters thrown along the blow (nx, ny), a dull
    // crack, and it is gone
    function breakBones(pile, nx, ny) {
        let i = bonePiles.indexOf(pile)
        if (i < 0) return
        bonePiles.splice(i, 1)
        spawnShards(pile.xWu, pile.yWu, nx, ny, 9, "#D8D0BC", 0.14)
        spawnShards(pile.xWu, pile.yWu, nx, ny, 3, "#DDD5C2", 0.22)
        impactSound.play(0.35)
        logSound("sfx/punch_hitting", "bones", 0, _distTo(pile.xWu, pile.yWu), 0.35)
        pile.destroy()
    }

    // The dungeon's critters (Balance.critters, issue #324): spiders, mice
    // and rats on the floor of its rooms and corridors. They are drawn
    // only - no body, no enemy - so they never hurt, never block the way,
    // count for no kill chain and are no target for the lock-on. Every
    // screen lays out the same ones from the level's seed and runs them
    // itself: they flee from the knights it shows and are squashed by
    // them, nothing sent over the network
    Component { id: critterComponent; Critter {} }
    property var critters: []
    // How many were squashed in this level, and the marks they left
    property int crittersSquashed: 0
    property var critterMarks: []
    // A critter of kind was squashed at (x, y) by knight
    signal critterSquashed(string kind, real x, real y, var knight)
    // The critters of the level built from levelSeed, none within
    // clearOfSpawn wu of (spawnX, spawnY): [{kind, x, y, seed}], x and y
    // its centre in wu. Drawn from their own stream, so the rest of the
    // level stays as it was without them
    function planCritters(levelSeed, spawnX, spawnY) {
        let t = Balance.critters
        let rand = createRng(levelSeed ^ 0x63726974)
        let out = []
        let add = (x, y) => {
            let kind = _critterKind(rand()), seed = rand()
            if (Math.hypot(x - spawnX, y - spawnY) < t.clearOfSpawn || !critterFree(x, y)) return
            if (doors.length > 0 && doorAt(Math.floor(x / cellSize) + "," + Math.floor(y / cellSize))) return
            out.push({ kind: kind, x: x, y: y, seed: seed })
        }
        for (let room of rooms) {
            // A whole number per room, its fraction a chance of one more
            let n = Math.floor(t.perRoom + rand())
            for (let i = 0; i < n; i++)
                add((room.x + 0.5 + rand() * (room.w - 1)) * cellSize,
                    (room.y + 0.5 + rand() * (room.h - 1)) * cellSize)
        }
        let halls = []
        for (let gy = 0; gy < gridHeight; gy++)
            for (let gx = 0; gx < gridWidth; gx++)
                if (grid[gy][gx] === cellHallway) halls.push([gx, gy])
        let n = halls.length > 0 ? Math.floor(halls.length / t.perCorridorCells + rand()) : 0
        for (let i = 0; i < n; i++) {
            let c = halls[Math.floor(rand() * halls.length)]
            add((c[0] + 0.3 + 0.4 * rand()) * cellSize, (c[1] + 0.3 + 0.4 * rand()) * cellSize)
        }
        return out
    }
    // The kind a draw r of 0..1 picks, by the kinds' shares
    function _critterKind(r) {
        let kinds = Balance.critters.kinds, total = 0
        for (let k in kinds) total += kinds[k].share
        let at = r * total, last = ""
        for (let k in kinds) {
            last = k
            at -= kinds[k].share
            if (at < 0) return k
        }
        return last
    }
    function placeCritters(list) {
        critters = []
        crittersSquashed = 0
        critterMarks = []
        for (let p of list) {
            let k = Balance.critters.kinds[p.kind]
            let c = critterComponent.createObject(world.room, {
                kind: p.kind, xWu: p.x, yWu: p.y, sizeWu: k.size, color: k.color, seed: p.seed,
                heading: p.seed * 2 * Math.PI,
                moodLeft: Balance.critters.rest[0] + p.seed * (Balance.critters.rest[1] - Balance.critters.rest[0]),
                pixelPerUnit: Qt.binding(() => world.pixelPerUnit)
            })
            if (!c) continue
            critters.push(c)
            dungeonObjects.push(c)
        }
    }
    // Whether a critter may stand at (x, y): on a floor cell, not in a
    // shut door
    function critterFree(x, y) {
        let gx = Math.floor(x / cellSize), gy = Math.floor(y / cellSize)
        if (gx < 0 || gy < 0 || gx >= gridWidth || gy >= gridHeight || grid[gy][gx] === cellWall) return false
        return doors.length === 0 || !doorShut(gx + "," + gy)
    }
    // c runs dist wu toward angle a, or as near to it as the walls let it:
    // straight on, else turned ever further to either side. False when
    // it is cornered and stays
    function _critterRun(c, a, dist, dt) {
        let edge = c.sizeWu / 2
        for (let turn of [0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, 2.6, -2.6]) {
            let b = a + (c.seed < 0.5 ? turn : -turn)
            let cx = Math.cos(b), cy = Math.sin(b)
            let nx = c.xWu + cx * dist, ny = c.yWu + cy * dist
            if (!critterFree(nx + cx * edge, ny + cy * edge)) continue
            c.xWu = nx
            c.yWu = ny
            c.gait += dist
            // It turns fast but not at once
            let d = Math.atan2(Math.sin(b - c.heading), Math.cos(b - c.heading))
            c.heading += d * Math.min(1, dt * 18)
            return true
        }
        return false
    }
    // Each physics step: a critter a knight stands on is squashed; one a
    // knight comes near startles and runs from it until none is near; the
    // rest scurry about now and then. Only those within awake wu of a
    // knight move
    function _stepCritters(dt) {
        if (critters.length === 0) return
        let t = Balance.critters
        let knights = knightsHere()
        for (let c of critters.slice()) {
            let k = t.kinds[c.kind]
            let near = null, nd = Infinity
            for (let n of knights) {
                let d = Math.hypot(n.x - c.xWu, n.y - c.yWu)
                if (d < nd) { nd = d; near = n }
            }
            if (nd > t.awake) continue
            if (nd <= t.squash + c.sizeWu / 2) { squashCritter(c, near.knight); continue }
            let noticed = near && !near.seated && nd < k.notice
            if (noticed && (c.mood === "rest" || c.mood === "wander")) {
                c.mood = "startled"
                c.moodLeft = t.startle
                c.from = near.knight
                continue
            }
            if (c.mood === "startled") {
                c.moodLeft -= dt
                if (c.moodLeft <= 0) c.mood = "flee"
            } else if (c.mood === "flee") {
                if (nd > t.forget) {
                    c.mood = "rest"
                    c.from = null
                    c.moodLeft = t.rest[0] + Math.random() * (t.rest[1] - t.rest[0])
                    continue
                }
                c.from = near.knight
                let away = Math.atan2(c.yWu - near.y, c.xWu - near.x)
                _critterRun(c, away + 0.35 * Math.sin(c.gait * 2 + c.seed * 6), k.speed * dt, dt)
            } else if (c.mood === "wander") {
                let dx = c.toXWu - c.xWu, dy = c.toYWu - c.yWu
                let step = k.speed * t.wanderSpeed * dt, left = Math.hypot(dx, dy)
                if (left <= step || !_critterRun(c, Math.atan2(dy, dx), Math.min(step, left), dt)) {
                    c.mood = "rest"
                    c.moodLeft = t.rest[0] + Math.random() * (t.rest[1] - t.rest[0])
                }
            } else {
                c.moodLeft -= dt
                if (c.moodLeft > 0) continue
                let a = Math.random() * 2 * Math.PI, d = t.wander * (0.4 + 0.6 * Math.random())
                c.toXWu = c.xWu + Math.cos(a) * d
                c.toYWu = c.yWu + Math.sin(a) * d
                c.mood = "wander"
            }
        }
    }
    // A knight stood on c: gone with a squash, its mark left on the floor
    function squashCritter(c, knight) {
        let t = Balance.critters, k = t.kinds[c.kind]
        let i = critters.indexOf(c)
        if (i < 0) return
        critters.splice(i, 1)
        let j = dungeonObjects.indexOf(c)
        if (j >= 0) dungeonObjects.splice(j, 1)
        c.squashed = true
        crittersSquashed++
        let m = stainComp.createObject(world.room, {
            xWu: c.xWu, yWu: c.yWu, color: k.mark, sizeWu: c.sizeWu * t.markSize, seed: c.seed,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            visible: Qt.binding(() => world.fx)
        })
        if (m) {
            critterMarks.push(m)
            dungeonObjects.push(m)
        }
        playCritterSquash(c.xWu, c.yWu, c.kind)
        critterSquashed(c.kind, c.xWu, c.yWu, knight)
        c.destroy()
    }

    // The dungeon's features (Balance.dungeon): [{kind, gx, gy, xWu, yWu}],
    // a cell and its centre in wu. The dojo's features scenario sets
    // featureShowcase, and each kind is laid out at its showcase count
    // instead of its danger's; a new level is built without it
    property var features: []
    property bool featureShowcase: false

    // Whether a feature may stand on cell (gx, gy) of the carved grid: a
    // room's cell, not in the start room, not beside a corridor, and the
    // table's distance clear of the entrance and the exit
    function featureCellOk(gx, gy) {
        if (grid[gy][gx] !== cellRoom) return false
        let start = rooms[0]
        if (gx >= start.x && gx < start.x + start.w && gy >= start.y && gy < start.y + start.h)
            return false
        if (inBossRoom(gx, gy)) return false
        for (let n of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
            let nx = gx + n[0], ny = gy + n[1]
            if (nx >= 0 && nx < gridWidth && ny >= 0 && ny < gridHeight && grid[ny][nx] === cellHallway)
                return false
        }
        let far = (ex, ey, d) => Math.hypot((gx - ex) * cellSize, (gy - ey) * cellSize) >= d
        return far(entranceGridX, 0, Balance.dungeon.clearOfEntrance)
            && far(exitGridX, gridHeight - 1, Balance.dungeon.clearOfExit)
    }

    // The features of the carved dungeon, at the look's band (dangerBand)
    // or at the showcase counts, without touching the world. Each kind
    // draws from its own stream, the level's seed and the kind's name, and
    // ranks a room's cells by it whatever the other kinds took: it takes
    // the first of them still free (a slit one on the room's edge,
    // _slitAim). So a kind added or retuned moves another only off a cell
    // it takes first. kinds is Balance.dungeon's when left out. The slits
    // get their rhythms last (_rhythmSlits). A vein's cell is one with a
    // wall north of it, whose face it sits in (_veinAim)
    function planFeatures(levelSeed, band, showcase, kinds) {
        kinds = kinds || Balance.dungeon.kinds
        let out = []
        if (rooms.length < 2) return out
        let taken = {}
        for (let kind in kinds) {
            let table = kinds[kind]
            let rand = createRng(levelSeed ^ 0x7a3d9e21 ^ _nameHash(kind))
            let perRoom = showcase ? table.showcase : table.perRoom[band]
            for (let room of rooms.slice(1)) {
                // A whole number per room, its fraction a chance of one more
                let n = Math.floor(perRoom + rand())
                if (n <= 0) continue
                let cells = []
                for (let gy = room.y; gy < room.y + room.h; gy++)
                    for (let gx = room.x; gx < room.x + room.w; gx++)
                        if (featureCellOk(gx, gy)) cells.push([gx, gy])
                // Shuffled (Fisher-Yates) by this kind's stream alone
                for (let i = cells.length - 1; i > 0; i--) {
                    let j = Math.floor(rand() * (i + 1))
                    let c = cells[i]; cells[i] = cells[j]; cells[j] = c
                }
                let picked = []
                for (let c of cells) {
                    if (n <= 0) break
                    if (taken[c[1] * gridWidth + c[0]]) continue
                    let aim = kind === "slit" ? _slitAim(c[0], c[1], room, picked)
                        : kind === "vein" ? _veinAim(c[0], c[1]) : {}
                    if (!aim) continue
                    taken[c[1] * gridWidth + c[0]] = true
                    let f = Object.assign({ kind: kind, gx: c[0], gy: c[1],
                                            xWu: (c[0] + 0.5) * cellSize, yWu: (c[1] + 0.5) * cellSize }, aim)
                    out.push(f)
                    picked.push(f)
                    n--
                }
            }
        }
        return _rhythmSlits(out, levelSeed, band)
    }
    // A vein for the room's cell (gx, gy): the wall cell north of it,
    // {wgx, wgy}, or null when that is no wall
    function _veinAim(gx, gy) {
        let row = grid[gy + 1]
        return row && row[gx] === cellWall ? { wgx: gx, wgy: gy + 1 } : null
    }
    function _nameHash(name) {
        let h = 5381
        for (let i = 0; i < name.length; i++) h = (Math.imul(h, 33) ^ name.charCodeAt(i)) | 0
        return h
    }

    function placeFeatures(list) {
        features = list
        breakables = []
        _propCells = ({})
        _buildingCells = ({})
        _brokenCells = []
        plates = []
        _sprungCells = ({})
        slits = []
        _clearArrows()
        let band = dangerBand(dangerPosition)
        for (let f of list) {
            let o = null
            if (Balance.dungeon.loot[f.kind])
                o = _placeBreakable(f, band)
            else if (f.kind === "spike")
                o = _placePlate(f, band)
            else if (f.kind === "slit")
                o = _placeSlit(f, band)
            else if (f.kind === "vein")
                placeVein(f.wgx, f.wgy)
            if (o) dungeonObjects.push(o)
        }
    }

    // --- Breakables (issue #123) ---
    // Urns, crates and crystals stand on their features' cells, the same
    // on every screen, as the seed lays them out. A blow on this screen
    // breaks one at once (Player._breakThings); alone the game rolls its
    // gold, in a session the host does, publishes the cells broken in the
    // level (session property "broken") and every screen breaks them too,
    // a node that joins later as well. The gold is a drop as an enemy's
    Component { id: breakableComponent; Breakable {} }
    Component {
        id: crystalGlowComponent
        Rectangle {
            property real pixelPerUnit: 1
            property real xWu: 0
            property real yWu: 0
            x: xWu * pixelPerUnit - width / 2
            y: (parent ? parent.height : 0) - yWu * pixelPerUnit - height / 2
            width: 1.6 * pixelPerUnit
            height: width
            radius: width / 2
            color: "#307FE6FF"
            SequentialAnimation on opacity {
                loops: Animation.Infinite
                NumberAnimation { from: 0.6; to: 1; duration: 1100; easing.type: Easing.InOutSine }
                NumberAnimation { from: 1; to: 0.6; duration: 1100; easing.type: Easing.InOutSine }
            }
        }
    }
    // The whole ones still standing, and their cells by grid key, which
    // the enemies' paths go around
    property var breakables: []
    // The camp's campfire, null in a dungeon: a knight that stands still
    // in its warmth sits down (Player, issue #148)
    property var campfire: null
    property var _propCells: ({})
    // Host, and alone: the cells broken in this level, "gx,gy"
    property var _brokenCells: []
    function _placeBreakable(f, band) {
        let cell = f.gx + "," + f.gy
        let b = breakableComponent.createObject(world.room, {
            kind: f.kind, cell: cell, cxWu: f.xWu, cyWu: f.yWu, band: band,
            seed: createRng(f.gx * 7349 + f.gy * 3571)(),
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            world: world.physics,
            categories: catProp,
            collidesWith: catPlayer | catEnemy
        })
        if (!b) return null
        if (f.kind === "crystal") {
            b.glow = crystalGlowComponent.createObject(glowParent(), {
                xWu: f.xWu, yWu: f.yWu, pixelPerUnit: Qt.binding(() => world.pixelPerUnit) })
            if (b.glow) dungeonObjects.push(b.glow)
        }
        breakables.push(b)
        _propCells[f.gy * gridWidth + f.gx] = true
        _setPathCell(f.gx, f.gy, false)
        return b
    }
    function breakableAt(cell) {
        return breakables.find(b => b.cell === cell) || null
    }
    // The gold a breakable holds, from the level's seed and its cell
    // alone, whoever breaks it and when: 0 for none
    function breakableGold(kind, cell) {
        let t = (_cacheCells[cell] ? Balance.dungeon.cacheLoot : Balance.dungeon.loot)[kind]
        if (!t) return 0
        let c = cell.split(",").map(Number)
        let rand = createRng(levelSeedNow() ^ 0x3c6ef372 ^ (c[1] * gridWidth + c[0]))
        if (rand() >= t.chance) return 0
        let lo = t.gold[0] + t.perDepth * dangerDepth, hi = t.gold[1] + t.perDepth * dangerDepth
        return lo + Math.floor(rand() * (hi - lo + 1))
    }
    // This node's knight broke b with a blow along (nx, ny)
    function breakThing(b, nx, ny) {
        if (!_wreck(b, nx, ny)) return
        if (session.connected) session.reportBreak(levelIndex, b.cell)
        else _broken(b.kind, b.cell, b.cxWu, b.cyWu)
    }
    // A blow too weak for it: a crystal glances a swing off with sparks
    function glanceThing(b, nx, ny) {
        spawnSparks(b.cxWu, b.cyWu, -nx, -ny, 6, "#BFF4FF")
        impactSound.play(0.25)
        logSound("sfx/punch_hitting", "glance", 0, _distTo(b.cxWu, b.cyWu), 0.25)
    }
    // Alone, or the host: b broke for good, its gold drops where it stood
    // and, in a session, every screen is told
    function _broken(kind, cell, x, y) {
        if (_brokenCells.indexOf(cell) >= 0) return
        _brokenCells.push(cell)
        _spawnGold(x, y, breakableGold(kind, cell))
        if (session.connected)
            session.publishBroken({ seed: session.runSeed, level: levelIndex, cells: _brokenCells.slice() })
    }
    // Host: a node broke the thing on that cell of that level
    function _hostBreak(level, cell) {
        if (level !== levelIndex || levelType !== "dungeon") return
        let cache = [].concat(...secretRooms.filter(s => s.open).map(s => s.cache))
        let f = features.concat(cache).find(f => f.gx + "," + f.gy === cell && Balance.dungeon.loot[f.kind])
        if (!f) return
        let b = breakableAt(cell)
        if (b) _wreck(b, 0, -1)
        _broken(f.kind, cell, f.xWu, f.yWu)
    }
    // The host's cells broken in the level: those still whole here break
    function _applyBroken(v) {
        if (!v || !session.connected || session.isHost || levelType !== "dungeon") return
        if (v.seed !== session.runSeed || v.level !== levelIndex) return
        for (let cell of v.cells) {
            let b = breakableAt(cell)
            if (b) _wreck(b, 0, -1)
        }
    }
    readonly property var _sessionBroken: session.broken
    on_SessionBrokenChanged: _applyBroken(_sessionBroken)
    // Off the floor with its look's pieces thrown along (nx, ny) and a
    // crack; false when it was broken already
    function _wreck(b, nx, ny) {
        let i = breakables.indexOf(b)
        if (i < 0) return false
        breakables.splice(i, 1)
        let c = b.cell.split(",").map(Number)
        delete _propCells[c[1] * gridWidth + c[0]]
        _setPathCell(c[0], c[1], true)
        let x = b.cxWu, y = b.cyWu
        logSound("sfx/punch_hitting", "break", 0, _distTo(x, y),
                 b.kind === "urn" ? 0.5 : b.kind === "crate" ? 0.6 : 0.7)
        if (b.kind === "urn") {
            spawnShards(x, y, nx, ny, 10, b._clay, 0.2)
            spawnShards(x, y, nx, ny, 4, Qt.lighter(b._clay, 1.3), 0.28)
            impactSound.play(0.5)
        } else if (b.kind === "crate") {
            spawnShards(x, y, nx, ny, 9, b._wood, 0.24)
            spawnShards(x, y, nx, ny, 5, Qt.lighter(b._wood, 1.3), 0.14)
            impactSound.play(0.6)
        } else {
            spawnShards(x, y, nx, ny, 12, "#7FE6FF", 0.18)
            spawnSparks(x, y, nx, ny, 10, "#E8FBFF")
            impactSound.play(0.7)
        }
        if (b.glow) b.glow.destroy()
        b.destroy()
        return true
    }

    // --- Spike plates (issue #124) ---
    // A plate stands on its feature's cell, the same on every screen. This
    // node's knight stepping on it, its centre on the plate, makes it
    // click; spikeDelay later its spikes rise and judge this node's knight
    // alone: on the plate and not dashing, it takes the spikes' damage
    // (spikeDamageAt). Then it stays sprung. Alone the delay runs on the
    // physics clock, held by a pause. In a session the rise is a moment on
    // the session clock: the node that set it off reports it to the host,
    // which publishes the plates set off in the level (session property
    // "sprung"), and every other screen clicks and raises the plate at that
    // moment, judging its own knight, a node that joins later too
    Component { id: plateComponent; SpikePlate {} }
    property var plates: []
    // Host: the plates set off in this level, "gx,gy" to their riseAt
    property var _sprungCells: ({})
    // A plate clicked or rose on this screen; result is what its spikes
    // did to this node's knight (SpikePlate.result)
    signal plateClicked(string cell)
    signal plateRose(string cell, string result)
    function _placePlate(f, band) {
        let p = plateComponent.createObject(world.room, {
            cell: f.gx + "," + f.gy, xWu: f.xWu, yWu: f.yWu, band: band,
            sizeWu: Balance.dungeon.spikePlateSize,
            seed: createRng(f.gx * 7349 + f.gy * 3571)(),
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit)
        })
        if (p) plates.push(p)
        return p
    }
    function plateAt(cell) {
        return plates.find(p => p.cell === cell) || null
    }
    // What a plate's spikes deal at depth d to a knight of maxHp: never
    // more than spikeCap of its max HP
    function spikeDamageAt(d, maxHp) {
        let t = Balance.dungeon
        return Math.min(Math.round(t.spikeDamage + t.spikeDamagePerDepth * Math.max(0, d)),
                        Math.floor(t.spikeCap * maxHp))
    }
    // Whether this node's knight stands on plate p: its centre on the slab
    function onPlate(p) {
        if (!player) return false
        let h = p.sizeWu / 2
        return Math.abs(player.xWu + player.widthWu / 2 - p.xWu) <= h
            && Math.abs(player.yWu - player.heightWu / 2 - p.yWu) <= h
    }
    // Each physics step: a plate this knight steps on clicks, a clicked
    // one whose moment came rises
    function _stepPlates() {
        if (plates.length === 0 || levelType !== "dungeon") return
        let dt = world.physics.timeStep
        for (let p of plates.slice()) {
            if (p.phase === "armed") {
                if (player && !player.fallen && onPlate(p)) _clickPlate(p, -1)
            } else if (p.phase === "clicked") {
                let due = p.riseAt >= 0 ? session.now() >= p.riseAt
                                        : (p.riseIn = p.riseIn - dt) <= 1e-6
                if (due) _risePlate(p)
            }
        }
    }
    // p clicks: set off by this node's knight (riseAt -1), or by another's,
    // its spikes due at riseAt on the session clock
    function _clickPlate(p, riseAt) {
        p.phase = "clicked"
        playPlateClick()
        if (riseAt >= 0) {
            p.riseAt = riseAt
        } else if (session.connected) {
            p.riseAt = session.now() + Balance.dungeon.spikeDelay * 1000
            session.reportSpring(levelIndex, p.cell, p.riseAt)
        } else {
            p.riseIn = Balance.dungeon.spikeDelay
        }
        plateClicked(p.cell)
    }
    // p's spikes rise: this node's knight on it is hit, unless it dashes
    function _risePlate(p) {
        p.phase = "sprung"
        playSpikesRise()
        spawnSparks(p.xWu, p.yWu, 0, 1, 6, "#E6E2D6")
        let result = "clear"
        if (player && onPlate(p)) {
            result = player.takeTrapDamage(spikeDamageAt(dangerDepth, player.maxHp))
            console.log("[Game] Spikes rose under the knight at", p.cell, "-", result)
        }
        p.result = result
        plateRose(p.cell, result)
    }
    // Host: a node set off the plate on that cell of that level, its
    // spikes due at riseAt; the first word on a plate holds
    function _hostSpring(level, cell, riseAt) {
        if (level !== levelIndex || levelType !== "dungeon") return
        if (_sprungCells[cell] !== undefined || !plateAt(cell)) return
        _sprungCells[cell] = riseAt
        let p = plateAt(cell)
        if (p.phase === "armed") _clickPlate(p, riseAt)
        session.publishSprung({ seed: session.runSeed, level: levelIndex,
                                plates: Object.assign({}, _sprungCells) })
    }
    // The host's plates set off in the level: those still armed here click
    // and rise at their moment; long past, they are simply sprung
    function _applySprung(v) {
        if (!v || !session.connected || session.isHost || levelType !== "dungeon") return
        if (v.seed !== session.runSeed || v.level !== levelIndex) return
        for (let cell in v.plates) {
            let p = plateAt(cell)
            if (!p || p.phase !== "armed") continue
            if (session.now() - v.plates[cell] > 1000) p.phase = "sprung"
            else _clickPlate(p, v.plates[cell])
        }
    }
    readonly property var _sessionSprung: session.sprung
    on_SessionSprungChanged: _applySprung(_sessionSprung)

    // --- Arrow slits (issue #125) ---
    // A slit sits in the wall beside its feature's cell, on a room's edge,
    // and fires across the room on the beats of its rhythm
    // (Balance.dungeon.slit...). The beats are counted on the trap clock:
    // the session clock in a session, so every screen fires the same arrow
    // at the same moment, alone the physics clock, held by a pause. An
    // arrow's flight is a function of that clock, the same on every screen
    // too. Each game judges the arrows on its own knight alone
    // (Player.meetArrow) and tells the others what became of one that hit,
    // was blocked or sent back, which then goes on their screens as well
    Component { id: slitComponent; ArrowSlit {} }
    Component { id: arrowComponent; Arrow {} }
    property var slits: []
    property var arrows: []
    // The knight's square and an arrow's thickness, wu, for the hits and
    // the gaps
    readonly property real knightSizeWu: 1.0
    readonly property real arrowWidthWu: 0.2
    // Seconds on the physics clock, the trap clock alone
    property real _trapClock: 0
    // The last beat the slits fired on, -1 before the first step
    property int _slitBeat: -1
    // What another node's knight did to an arrow not fired here yet, by id
    property var _arrowFates: ({})
    // An arrow left its slit on this screen, at the trap clock's moment at
    // (s); this node's knight met one: result as Player.meetArrow's; one
    // went: on the wall facing its slit ("wall"), on its slit, sent back
    // ("slit"), or on a knight or a shield ("knight")
    signal arrowFired(string id, string cell, real at)
    signal arrowMet(string id, string result)
    signal arrowEnded(string id, string where)

    // Where a slit on cell (gx, gy) of room fires from, or null. The cell
    // lies on the room's edge with a wall beside it - north, south, west
    // or east, the first that fits - and the slit's line runs from it
    // across the room to a wall, not a doorway, on no line of a slit
    // picked in the room before. {dx, dy, cells}: the way it fires, y up,
    // and the cells its line crosses
    function _slitAim(gx, gy, room, picked) {
        for (let n of [[0, 1], [0, -1], [-1, 0], [1, 0]]) {
            if (!grid[gy + n[1]] || grid[gy + n[1]][gx + n[0]] !== cellWall) continue
            let dx = -n[0], dy = -n[1], x = gx, y = gy, cells = 0
            while (x >= room.x && x < room.x + room.w && y >= room.y && y < room.y + room.h) {
                cells++
                x += dx
                y += dy
            }
            if (!grid[y] || grid[y][x] !== cellWall) continue
            if (picked.some(p => dy === 0 ? p.dy === 0 && p.gy === gy : p.dx === 0 && p.gx === gx))
                continue
            return { dx: dx, dy: dy, cells: cells }
        }
        return null
    }
    // The cells of a slit's line, "gx,gy"
    function slitLine(f) {
        let out = []
        for (let i = 0, x = f.gx, y = f.gy; i < f.cells; i++, x += f.dx, y += f.dy) out.push(x + "," + y)
        return out
    }
    // The longest rest of a rhythm's beats a knight has to walk over a
    // slit's line, s: the time between two arrows less the time one takes
    // to pass a knight
    function slitGap(beats) {
        let t = Balance.dungeon, shots = []
        beats.forEach((b, i) => { if (b === 1) shots.push(i) })
        if (shots.length === 0) return Infinity
        let longest = 0
        for (let i = 0; i < shots.length; i++) {
            let next = i + 1 < shots.length ? shots[i + 1] : shots[0] + beats.length
            longest = Math.max(longest, next - shots[i])
        }
        return longest * t.slitBeat - (t.arrowLength + knightSizeWu) / t.arrowSpeed
    }
    // What a knight takes to walk over a line at its pace, s, and the gap
    // a rhythm must leave for it
    function slitCrossTime() { return (knightSizeWu + arrowWidthWu) / Balance.knight.moveSpeed }
    function slitGapNeed() { return Balance.dungeon.slitGapMargin * slitCrossTime() }
    // Whether room leaves a lane past its slits (group): its doorways - its
    // cells beside a corridor - on none of their lines and under no
    // breakable of list, and all of them joined by such cells
    function slitLane(room, group, list) {
        let blocked = {}
        for (let f of group) for (let c of slitLine(f)) blocked[c] = true
        for (let f of list) if (Balance.dungeon.loot[f.kind]) blocked[f.gx + "," + f.gy] = true
        let inRoom = (x, y) => x >= room.x && x < room.x + room.w && y >= room.y && y < room.y + room.h
        let doors = []
        for (let gy = room.y; gy < room.y + room.h; gy++)
            for (let gx = room.x; gx < room.x + room.w; gx++)
                for (let n of [[1, 0], [-1, 0], [0, 1], [0, -1]])
                    if (grid[gy + n[1]] && grid[gy + n[1]][gx + n[0]] === cellHallway) {
                        doors.push(gx + "," + gy)
                        break
                    }
        if (doors.some(d => blocked[d])) return false
        if (doors.length < 2) return true
        let seen = {}, todo = [doors[0]]
        seen[doors[0]] = true
        while (todo.length > 0) {
            let c = todo.pop().split(",").map(Number)
            for (let n of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
                let x = c[0] + n[0], y = c[1] + n[1], k = x + "," + y
                if (!inRoom(x, y) || seen[k] || blocked[k]) continue
                seen[k] = true
                todo.push(k)
            }
        }
        return doors.every(d => seen[d])
    }
    // The rhythms of the planned slits: a room's slits share one, drawn
    // from the band's rhythms by the level's seed and the room's first
    // slit, each started its share of a turn after the one before, so two
    // take turns. A room that leaves no lane takes the band's first
    // rhythm with a gap if the one drawn has none. Each slit gets rhythm,
    // beats, offset and safe ("lane" or "gap")
    function _rhythmSlits(list, levelSeed, band) {
        let rhythms = Balance.dungeon.slitRhythms.filter(r => r.bands.indexOf(band) >= 0)
        let byRoom = {}
        for (let f of list) {
            if (f.kind !== "slit") continue
            let r = rooms.findIndex(m => f.gx >= m.x && f.gx < m.x + m.w && f.gy >= m.y && f.gy < m.y + m.h)
            byRoom[r] = (byRoom[r] || []).concat([f])
        }
        for (let r in byRoom) {
            let group = byRoom[r]
            let rand = createRng(levelSeed ^ 0x1f83d9ab ^ (group[0].gy * gridWidth + group[0].gx))
            let rhythm = rhythms[Math.floor(rand() * rhythms.length)]
            let lane = slitLane(rooms[r], group, list)
            if (!lane && slitGap(rhythm.beats) < slitGapNeed())
                rhythm = rhythms.find(x => slitGap(x.beats) >= slitGapNeed()) || rhythm
            let start = Math.floor(rand() * rhythm.beats.length)
            group.forEach((f, i) => Object.assign(f, {
                rhythm: rhythm.name, beats: rhythm.beats, safe: lane ? "lane" : "gap",
                offset: start + Math.round(i * rhythm.beats.length / group.length) }))
        }
        return list
    }

    function _placeSlit(f, band) {
        let s = slitComponent.createObject(world.room, {
            cell: f.gx + "," + f.gy,
            xWu: f.xWu - f.dx * cellSize / 2, yWu: f.yWu - f.dy * cellSize / 2,
            dirX: f.dx, dirY: f.dy, lineWu: f.cells * cellSize,
            rhythm: f.rhythm, beats: f.beats, offset: f.offset, band: band,
            ringParent: glowParent(),
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit)
        })
        if (s) slits.push(s)
        return s
    }
    function slitAt(cell) {
        return slits.find(s => s.cell === cell) || null
    }
    // The trap clock, s
    function trapTime() { return session.connected ? session.now() / 1000 : _trapClock }
    // Whether slit s fires on beat k of the trap clock
    function slitFiresOn(s, k) {
        let n = s.beats.length
        return s.beats[((k + s.offset) % n + n) % n] === 1
    }
    // What an arrow deals at depth d to a knight of maxHp, before its
    // defence: never more than arrowCap of its max HP
    function arrowDamageAt(d, maxHp) {
        let t = Balance.dungeon
        return Math.min(Math.round(t.arrowDamage + t.arrowDamagePerDepth * Math.max(0, d)),
                        Math.floor(t.arrowCap * maxHp))
    }
    // The shot's twang, fading with the distance from this knight
    function _playArrow(xWu, yWu) {
        let gain = remoteGain(xWu, yWu) / remoteMaxGain
        if (gain > 0) {
            swordSwingSound.triggerNote(swordSwingSound.rootNote + Balance.dungeon.slitShotPitch, 0.6 * gain)
            logSound("sfx/sword_swing", "arrow", Balance.dungeon.slitShotPitch, _distTo(xWu, yWu), 0.6 * gain)
        }
    }

    // Each physics step: the slits fire on the beats passed since the step
    // before, wind up for the next, and the arrows fly
    function _stepSlits() {
        if (levelType !== "dungeon" || slits.length === 0) return
        _trapClock += world.physics.timeStep
        let t = trapTime(), beat = Balance.dungeon.slitBeat
        let k = Math.floor(t / beat)
        // The first step, or the clock set back or far ahead (a session's
        // clock syncing): no beats caught up
        if (_slitBeat < 0 || k < _slitBeat || k - _slitBeat > 4) _slitBeat = k
        for (let b = _slitBeat + 1; b <= k; b++)
            for (let s of slits) if (slitFiresOn(s, b)) _fireArrow(s, b, b * beat)
        _slitBeat = k
        let warn = Balance.dungeon.slitWarn
        for (let s of slits) {
            let next = k + 1
            while (!slitFiresOn(s, next) && next <= k + s.beats.length) next++
            let left = next * beat - t
            s.warn = left <= warn ? 1 - left / warn : 0
            s.flash = t - s.shotAt >= 0 && t - s.shotAt < 0.08
        }
        for (let a of arrows.slice()) _flyArrow(a, t)
    }
    // Slit s fires: the arrow of beat b, leaving at the clock's moment at
    function _fireArrow(s, b, at) {
        let id = s.cell + "#" + b
        let a = arrowComponent.createObject(glowParent(), {
            arrowId: id, slit: s, dirX: s.dirX, dirY: s.dirY,
            lengthWu: Balance.dungeon.arrowLength,
            fromX: s.xWu, fromY: s.yWu, fromT: at, flightWu: s.lineWu,
            xWu: s.xWu, yWu: s.yWu, lastX: s.xWu, lastY: s.yWu,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit)
        })
        if (!a) return
        arrows.push(a)
        s.shotAt = at
        _playArrow(s.xWu, s.yWu)
        arrowFired(id, s.cell, at)
        let fate = _arrowFates[id]
        if (fate) {
            delete _arrowFates[id]
            _arrowFate(a, fate)
        }
    }
    // Arrow a at the clock's moment t: on its way from its start, until it
    // reaches the wall facing its slit, or its slit when sent back
    function _flyArrow(a, t) {
        let d = Math.max(0, Math.min(a.flightWu, Balance.dungeon.arrowSpeed * (t - a.fromT)))
        a.lastX = a.xWu
        a.lastY = a.yWu
        a.xWu = a.fromX + a.dirX * d
        a.yWu = a.fromY + a.dirY * d
        let back = a.back
        if (!a.judged) _judgeArrow(a, t)
        if (a.back !== back) return
        if (arrows.indexOf(a) >= 0 && d >= a.flightWu - 1e-6) _endArrow(a, a.back ? "slit" : "wall")
    }
    // Whether arrow a's shaft, swept since the step before, meets this
    // node's knight; if so the knight's game judges it
    function _judgeArrow(a, t) {
        if (!player) return
        let cx = player.xWu + player.widthWu / 2, cy = player.yWu - player.heightWu / 2
        let hw = player.widthWu / 2 + arrowWidthWu / 2, hh = player.heightWu / 2 + arrowWidthWu / 2
        let tx = a.lastX - a.dirX * a.lengthWu, ty = a.lastY - a.dirY * a.lengthWu
        if (Math.max(tx, a.xWu) < cx - hw || Math.min(tx, a.xWu) > cx + hw
                || Math.max(ty, a.yWu) < cy - hh || Math.min(ty, a.yWu) > cy + hh)
            return
        a.judged = true
        // Where it comes from: on its line, two wu towards its slit
        let fx = a.dirX !== 0 ? cx - a.dirX * 2 : a.xWu
        let fy = a.dirY !== 0 ? cy - a.dirY * 2 : a.yWu
        let result = player.meetArrow(arrowDamageAt(dangerDepth, player.maxHp), fx, fy, a.dirX, a.dirY)
        console.log("[Game] Arrow", a.arrowId, "met the knight -", result)
        arrowMet(a.arrowId, result)
        if (result !== "hit" && result !== "blocked" && result !== "perfect") return
        if (session.connected)
            session.reportStruck({source: "arrow", id: a.arrowId, result: result,
                                  x: a.xWu, y: a.yWu, at: t * 1000})
        if (result === "perfect") _sendBack(a, a.xWu, a.yWu, t)
        else _endArrow(a, "")
    }
    // A perfect block sends arrow a back to its slit from (x, y) at the
    // clock's moment t; it hurts nobody on its way
    function _sendBack(a, x, y, t) {
        if (a.back) return
        a.back = true
        a.judged = true
        a.fromX = x
        a.fromY = y
        a.fromT = t
        a.flightWu = Math.abs(x - a.slit.xWu) + Math.abs(y - a.slit.yWu)
        a.dirX = -a.dirX
        a.dirY = -a.dirY
    }
    // Arrow a is gone: it broke on the wall facing its slit ("wall"), on
    // its slit ("slit"), or on a knight or a shield ("")
    function _endArrow(a, where) {
        let i = arrows.indexOf(a)
        if (i < 0) return
        arrows.splice(i, 1)
        if (where === "wall") spawnSparks(a.xWu, a.yWu, -a.dirX, -a.dirY, 3, "#C8B898")
        else if (where === "slit") spawnSparks(a.xWu, a.yWu, -a.dirX, -a.dirY, 8, "#FFFFFF")
        arrowEnded(a.arrowId, where === "" ? "knight" : where)
        a.destroy()
    }
    // Another node's knight met an arrow: hit or blocked it is gone here
    // too, sent back it flies back here too
    function _arrowReported(r) {
        if (levelType !== "dungeon") return
        let a = arrows.find(x => x.arrowId === r.id)
        if (a) _arrowFate(a, r)
        else _arrowFates[r.id] = r
    }
    function _arrowFate(a, r) {
        if (r.result === "perfect") _sendBack(a, r.x, r.y, r.at / 1000)
        else _endArrow(a, "")
    }
    function _clearArrows() {
        for (let a of arrows) {
            try { a.destroy() } catch (err) {}
        }
        arrows = []
        _arrowFates = {}
        _slitBeat = -1
    }

    // --- Doors (issue #127) ---
    // Some room entrances get a door (Balance.dungeon.doorShare): a
    // doorway, a corridor's cell beside a room with rock on its two other
    // sides, narrowed by two jambs to a leaf one knight wide. The doors
    // come from their own stream of the level's seed, so nothing else of
    // the dungeon moves, and start closed. A closed door blocks the
    // knights, the enemies, their shots and their sight; E beside it opens
    // or closes it (useDoor). An enemy chasing through a closed one winds
    // up doorBash seconds and bursts it open (Enemy "bash", bashDoor), and
    // a bashed door stays open. Alone the game owns the doors; in a
    // session the host does: a node's E asks it, and it publishes the
    // doors not closed in the level (session property "doors") for every
    // screen, a node that joins later too
    Component { id: doorComponent; Door { talkKey: world.talkKey } }
    property var doors: []
    // Host, and alone: the doors not closed in this level, "gx,gy" to
    // "open" or "bashed"
    property var _doorStates: ({})

    // Whether cell (gx, gy) of the carved grid is a doorway: a corridor's
    // cell beside a room, rock on its two other sides, not in the
    // entrance's or the exit's shaft. Its axis then: across when the
    // corridor runs along x, and the side of the room along it
    function doorway(gx, gy) {
        if (grid[gy][gx] !== cellHallway || rooms.length < 2) return null
        let start = rooms[0], end = rooms[rooms.length - 1]
        if ((gx === entranceGridX && gy < start.y) || (gx === exitGridX && gy >= end.y + end.h))
            return null
        let at = (x, y) => x >= 0 && x < gridWidth && y >= 0 && y < gridHeight ? grid[y][x] : cellWall
        for (let d of [[1, 0], [0, 1]]) {
            if (at(gx + d[1], gy + d[0]) !== cellWall || at(gx - d[1], gy - d[0]) !== cellWall) continue
            let a = at(gx + d[0], gy + d[1]), b = at(gx - d[0], gy - d[1])
            if (a === cellWall || b === cellWall) continue
            if (a !== cellRoom && b !== cellRoom) continue
            return { across: d[0] === 1, roomSide: a === cellRoom ? 1 : -1 }
        }
        return null
    }
    // The doors of the carved dungeon, without touching the world:
    // [{gx, gy, xWu, yWu, across, roomSide}], each doorway in grid order
    // with doorShare's chance at the band, every one in the showcase
    function planDoors(levelSeed, band, showcase) {
        let out = []
        let rand = createRng(levelSeed ^ 0x446f6f72)
        let share = showcase ? 1 : Balance.dungeon.doorShare[band]
        for (let gy = 0; gy < gridHeight; gy++)
            for (let gx = 0; gx < gridWidth; gx++) {
                let d = doorway(gx, gy)
                if (!d || rand() >= share) continue
                // The boss room's ways in get its gates instead
                if ([[1, 0], [-1, 0], [0, 1], [0, -1]].some(n => inBossRoom(gx + n[0], gy + n[1])))
                    continue
                out.push(Object.assign({ gx: gx, gy: gy, xWu: (gx + 0.5) * cellSize,
                                         yWu: (gy + 0.5) * cellSize }, d))
            }
        return out
    }
    function placeDoors(list) {
        doors = []
        _doorStates = ({})
        let t = Balance.dungeon, band = dangerBand(dangerPosition)
        let jamb = (cellSize - t.doorWidth) / 2
        for (let f of list) {
            // The jambs, walls at both ends of the leaf
            let x0 = f.gx * cellSize, y0 = f.gy * cellSize
            if (f.across) {
                createWallAt(f.xWu - t.doorJamb / 2, y0 + jamb, t.doorJamb, jamb)
                createWallAt(f.xWu - t.doorJamb / 2, y0 + cellSize, t.doorJamb, jamb)
            } else {
                createWallAt(x0, f.yWu + t.doorJamb / 2, jamb, t.doorJamb)
                createWallAt(x0 + cellSize - jamb, f.yWu + t.doorJamb / 2, jamb, t.doorJamb)
            }
            let d = doorComponent.createObject(world.room, {
                cell: f.gx + "," + f.gy, cxWu: f.xWu, cyWu: f.yWu,
                across: f.across, roomSide: f.roomSide,
                leafWu: t.doorWidth, thickWu: t.doorThickness, band: band,
                seed: createRng(f.gx * 7349 + f.gy * 3571)(),
                pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
                world: world.physics,
                categories: catWall,
                collidesWith: catPlayer | catEnemy | catProjectile
            })
            if (!d) continue
            doors.push(d)
            dungeonObjects.push(d)
        }
    }
    function doorAt(cell) {
        return doors.find(d => d.cell === cell) || null
    }
    function doorShut(cell) {
        let d = doorAt(cell)
        return d !== null && d.shut
    }
    // The door nearest (x, y) within reach wu of its centre, bashed ones
    // left out; null for none
    function nearestDoor(x, y, reach) {
        let best = null, bestD = reach
        for (let d of doors) {
            if (d.doorState === "bashed") continue
            let dist = Math.hypot(d.cxWu - x, d.cyWu - y)
            if (dist <= bestD) { best = d; bestD = dist }
        }
        return best
    }
    // Whether a knight or an enemy stands where door d's leaf closes
    function _doorTaken(d) {
        let bodies = enemies.filter(e => e && !e.destroyed)
        if (player) bodies.push(player)
        for (let id in session.remotePlayers) bodies.push(session.remotePlayers[id])
        let half = Balance.dungeon.doorWidth / 2
        for (let b of bodies) {
            let bx = b.xWu + b.widthWu / 2 - d.cxWu, by = b.yWu - b.heightWu / 2 - d.cyWu
            let along = d.across ? bx : by, side = d.across ? by : bx
            if (Math.abs(along) < d.thickWu / 2 + b.widthWu / 2 && Math.abs(side) < half + b.widthWu / 2)
                return true
        }
        return false
    }
    // This node's knight pressed E at door d: it opens a closed door and
    // closes an open one, unless someone stands in it; alone at once, in a
    // session by the host. False when it does nothing
    function useDoor(d) {
        if (!d || d.doorState === "bashed") return false
        let open = d.shut
        if (!open && _doorTaken(d)) return false
        if (session.connected && !session.isHost) session.reportDoor(levelIndex, d.cell, open)
        else _setDoor(d.cell, open ? "open" : "closed")
        return true
    }
    // Host: a node's knight opened or closed the door on that cell
    function _hostDoor(level, cell, open) {
        if (level !== levelIndex || levelType !== "dungeon") return
        let d = doorAt(cell)
        if (!d || d.doorState === "bashed") return
        if (!open && _doorTaken(d)) return
        _setDoor(cell, open ? "open" : "closed")
    }
    // Alone, or the host: an enemy here burst the door on cell open
    function bashDoor(cell) { _setDoor(cell, "bashed") }
    // Alone, or the host: the door on cell is now state, and in a session
    // every screen is told. A bashed door stays as it is
    function _setDoor(cell, state) {
        let d = doorAt(cell)
        if (!d || d.doorState === state || d.doorState === "bashed") return
        _showDoor(d, state)
        let v = Object.assign({}, _doorStates)
        if (state === "closed") delete v[cell]
        else v[cell] = state
        _doorStates = v
        // A path holds the waypoints already passed: the enemies on the
        // chase plan anew from where they stand, so a door shut behind
        // one is no door ahead of it (closedDoorAhead)
        if (state === "closed")
            for (let e of enemies)
                if (e && !e.destroyed && !e.remote && e.aiState === "chase") e._recalcChasePath()
        if (session.connected)
            session.publishDoors({ seed: session.runSeed, level: levelIndex, doors: v })
    }
    function _showDoor(d, state) {
        if (d.doorState === state) return
        d.doorState = state
        if (state === "bashed") {
            let nx = d.across ? -d.roomSide : 0, ny = d.across ? 0 : -d.roomSide
            spawnShards(d.cxWu, d.cyWu, nx, ny, 10, d._wood, 0.26)
            spawnShards(d.cxWu, d.cyWu, nx, ny, 6, Qt.lighter(d._wood, 1.35), 0.16)
            impactSound.play(0.8)
            logSound("sfx/punch_hitting", "doorBashed", 0, _distTo(d.cxWu, d.cyWu), 0.8)
        } else {
            impactSound.play(0.2)
            logSound("sfx/punch_hitting", "door", 0, _distTo(d.cxWu, d.cyWu), 0.2)
        }
    }
    // The host's doors not closed in the level: every door here as they say
    function _applyDoors(v) {
        if (!v || !session.connected || session.isHost || levelType !== "dungeon") return
        if (v.seed !== session.runSeed || v.level !== levelIndex) return
        for (let d of doors) {
            if (d.doorState === "bashed") continue
            _showDoor(d, v.doors[d.cell] || "closed")
        }
    }
    readonly property var _sessionDoors: session.doors
    on_SessionDoorsChanged: _applyDoors(_sessionDoors)
    // Each physics step: the E over the door this node's knight may use
    function _stepDoors() {
        if (doors.length === 0) return
        let near = player && !fallen ? nearestDoor(player.xWu + player.widthWu / 2,
                                                   player.yWu - player.heightWu / 2,
                                                   Balance.dungeon.doorReach) : null
        for (let d of doors) d.prompt = d === near
    }
    // Whether the line from (x1, y1) to (x2, y2) runs through a closed
    // door's doorway
    function _shutBetween(x1, y1, x2, y2) {
        for (let d of doors) {
            if (!d.shut) continue
            let a1 = d.across ? x1 : y1, a2 = d.across ? x2 : y2
            let s1 = d.across ? y1 : x1, s2 = d.across ? y2 : x2
            let at = d.across ? d.cxWu : d.cyWu, side = d.across ? d.cyWu : d.cxWu
            if ((a1 - at) * (a2 - at) > 0 || a1 === a2) continue
            let s = s1 + (s2 - s1) * (at - a1) / (a2 - a1)
            if (Math.abs(s - side) <= cellSize / 2) return true
        }
        return false
    }
    // The closed door on enemy e's path within doorBashReach wu of it, its
    // cell; "" for none
    function closedDoorAhead(e) {
        let wps = e.pathAhead()
        if (doors.length === 0 || wps.length === 0) return ""
        let x = e.xWu + e.widthWu / 2, y = e.yWu - e.heightWu / 2
        for (let d of doors) {
            if (!d.shut || Math.hypot(d.cxWu - x, d.cyWu - y) > Balance.dungeon.doorBashReach) continue
            if (wps.some(w => Math.abs(w.x - d.cxWu) < 0.01 && Math.abs(w.y - d.cyWu) < 0.01))
                return d.cell
        }
        return ""
    }

    // --- Secret rooms (issue #128) ---
    // Some dungeons hide a chamber off a room behind a secret door
    // (Balance.dungeon.secrets): one cell of the room's wall, with a
    // hairline crack and dust breathing out of it (SecretWall). The
    // secrets come from their own stream of the level's seed, laid out
    // after the features and the doors, so nothing else of the dungeon
    // moves. Until it is opened a secret room is rock in the grid: the
    // walls, their faces, the shadows, the enemies' sight and paths and
    // the minimap take it as stone, and it lies on no way to the exit. A
    // dash of this node's knight into the cracked face bursts it open
    // (_stepSecrets, burstSecret), one that glances off it shows a puff of
    // dust; E does nothing at it. Opened, the walls on its cells go, the grid opens
    // and the cache inside - urns, crates, maybe a crystal - stands on its
    // floor, richer than elsewhere (cacheLoot). Alone the game owns the
    // secrets; in a session the host does: a node's E asks it, and it
    // keeps the secrets opened in the level as the session property
    // "secrets", so every screen opens them, a player who joins later too
    Component { id: secretWallComponent; SecretWall {} }
    // [{cell, gx, gy, fx, fy, nx, ny, room: {x, y, w, h}, cache: [feature],
    // open, built: [the walls, faces and rims on its cells], trims: [the
    // faces and rims its opening bared], clue}]: gx, gy
    // the cracked wall cell ("gx,gy" its cell), fx, fy the floor cell in
    // front of it, (nx, ny) the step from the one to the other
    property var secretRooms: []
    // The secret rooms' cells by grid key (gy * gridWidth + gx), the
    // cracked one with them, to their index in secretRooms
    property var _secretCells: ({})
    // The cache things' cells, "gx,gy", which roll their gold by cacheLoot
    property var _cacheCells: ({})
    // Host, and alone: the cells of the secrets opened in this level
    property var _openedSecrets: []

    function _secretOf(gx, gy) {
        let i = _secretCells[gy * gridWidth + gx]
        return i === undefined ? -1 : i
    }
    function _keepSecretBuilt(i, o) {
        if (i >= 0 && o) secretRooms[i].built.push(o)
    }
    // The secret rooms of the carved dungeon with these features and
    // doors, at the band or the showcase count, without touching the
    // world or the grid. Each hides behind one cell of a room's wall, not
    // at its corners and not of the start room: the floor cell in front of
    // it a feature's cell would be (featureCellOk) with no feature on it,
    // the cell rock with rock beside it along the wall, and the chamber,
    // secretSize cells square, beyond it with rock all round, out of every
    // other room, corridor, shaft and secret. The candidates are taken in
    // an order drawn from the secrets' own stream, one to a room, and the
    // same stream lays out each one's cache
    function planSecrets(levelSeed, band, showcase, featureList, doorList) {
        let t = Balance.dungeon
        let rand = createRng(levelSeed ^ 0x53656372)
        let want = showcase ? t.secretShowcase : Math.floor(t.secrets[band] + rand())
        let out = []
        if (want <= 0 || rooms.length < 2) return out
        let n = t.secretSize
        let used = {}
        for (let f of featureList || []) used[f.gx + "," + f.gy] = true
        for (let d of doorList || []) used[d.gx + "," + d.gy] = true
        let cands = []
        for (let ri = 1; ri < rooms.length; ri++) {
            let r = rooms[ri]
            if (r === bossRoom) continue
            for (let d of [[0, 1], [0, -1], [1, 0], [-1, 0]]) {
                let len = d[0] === 0 ? r.w : r.h
                for (let i = 1; i < len - 1; i++) {
                    let fx = d[0] === 0 ? r.x + i : (d[0] > 0 ? r.x + r.w - 1 : r.x)
                    let fy = d[0] !== 0 ? r.y + i : (d[1] > 0 ? r.y + r.h - 1 : r.y)
                    let gx = fx + d[0], gy = fy + d[1]
                    for (let off of [0, -1, 1]) {
                        let x0 = d[0] === 0 ? gx - Math.floor(n / 2) + off : (d[0] > 0 ? gx + 1 : gx - n)
                        let y0 = d[1] === 0 ? gy - Math.floor(n / 2) + off : (d[1] > 0 ? gy + 1 : gy - n)
                        cands.push({ ri: ri, gx: gx, gy: gy, fx: fx, fy: fy, nx: -d[0], ny: -d[1],
                                     room: { x: x0, y: y0, w: n, h: n } })
                    }
                }
            }
        }
        for (let i = cands.length - 1; i > 0; i--) {
            let j = Math.floor(rand() * (i + 1))
            let c = cands[i]; cands[i] = cands[j]; cands[j] = c
        }
        let rock = (x, y) => x >= 0 && x < gridWidth && y >= 0 && y < gridHeight && grid[y][x] === cellWall
        let taken = {}, hosts = {}
        for (let c of cands) {
            if (out.length >= want) break
            if (hosts[c.ri] || used[c.fx + "," + c.fy] || !featureCellOk(c.fx, c.fy)) continue
            if (!rock(c.gx, c.gy) || !rock(c.gx + c.ny, c.gy + c.nx) || !rock(c.gx - c.ny, c.gy - c.nx))
                continue
            let m = c.room
            if (m.x < 1 || m.y < 1 || m.x + m.w > gridWidth - 1 || m.y + m.h > gridHeight - 1) continue
            let ok = true
            for (let y = m.y - 1; ok && y <= m.y + m.h; y++)
                for (let x = m.x - 1; ok && x <= m.x + m.w; x++)
                    ok = rock(x, y) && !taken[y * gridWidth + x]
            if (!ok) continue
            for (let y = m.y - 1; y <= m.y + m.h; y++)
                for (let x = m.x - 1; x <= m.x + m.w; x++) taken[y * gridWidth + x] = true
            hosts[c.ri] = true
            // The cache on the chamber's cells but the one inside the door
            let inside = [c.gx - c.nx, c.gy - c.ny]
            let cells = []
            for (let y = m.y; y < m.y + m.h; y++)
                for (let x = m.x; x < m.x + m.w; x++)
                    if (x !== inside[0] || y !== inside[1]) cells.push([x, y])
            for (let i = cells.length - 1; i > 0; i--) {
                let j = Math.floor(rand() * (i + 1))
                let q = cells[i]; cells[i] = cells[j]; cells[j] = q
            }
            let kinds = []
            for (let i = 0; i < t.cacheThings; i++) kinds.push(rand() < 0.5 ? "urn" : "crate")
            if (showcase || rand() < t.cacheCrystal[band]) kinds.push("crystal")
            let cache = kinds.slice(0, cells.length).map((k, i) => ({
                kind: k, gx: cells[i][0], gy: cells[i][1],
                xWu: (cells[i][0] + 0.5) * cellSize, yWu: (cells[i][1] + 0.5) * cellSize }))
            out.push({ cell: c.gx + "," + c.gy, gx: c.gx, gy: c.gy, fx: c.fx, fy: c.fy,
                       nx: c.nx, ny: c.ny, room: m, cache: cache })
        }
        return out
    }
    // The planned secrets are this level's: their cells known before the
    // walls are built, so the walls on them run apart
    function _takeSecrets(list) {
        secretRooms = list.map(s => Object.assign({ open: false, built: [], trims: [], clue: null }, s))
        let cells = {}, cache = {}
        secretRooms.forEach((s, i) => {
            cells[s.gy * gridWidth + s.gx] = i
            for (let y = s.room.y; y < s.room.y + s.room.h; y++)
                for (let x = s.room.x; x < s.room.x + s.room.w; x++) cells[y * gridWidth + x] = i
            for (let f of s.cache) cache[f.gx + "," + f.gy] = true
        })
        _secretCells = cells
        _cacheCells = cache
        _openedSecrets = []
    }
    // The clue over each cracked cell, and the faces and rims its opening
    // will bare, hidden till then: built with the level, before the
    // knights and the enemies, they lie under them
    function placeSecrets() {
        for (let s of secretRooms) {
            s.trims = _secretTrims(s)
            s.clue = secretWallComponent.createObject(world.room, {
                cxWu: (s.gx + 0.5) * cellSize, cyWu: (s.gy + 0.5) * cellSize, sizeWu: cellSize,
                nx: s.nx, ny: s.ny, seed: createRng(s.gx * 7349 + s.gy * 3571)(),
                pixelPerUnit: Qt.binding(() => world.pixelPerUnit)
            })
            if (s.clue) dungeonObjects.push(s.clue)
        }
    }
    // The faces and rims secret s's opening bares, hidden: a face on a
    // wall cell over one of its cells, a rim under one, each run of them
    // along a row one piece
    function _secretTrims(s) {
        let out = []
        let opened = (x, y) => (x === s.gx && y === s.gy)
            || (x >= s.room.x && x < s.room.x + s.room.w && y >= s.room.y && y < s.room.y + s.room.h)
        let x0 = Math.min(s.gx, s.room.x) - 1, x1 = Math.max(s.gx, s.room.x + s.room.w - 1) + 1
        let y0 = Math.min(s.gy, s.room.y) - 1, y1 = Math.max(s.gy, s.room.y + s.room.h - 1) + 1
        for (let gy = y0; gy <= y1; gy++) {
            for (let which of [-1, 1]) {
                let trim = x => grid[gy][x] === cellWall && !opened(x, gy) && opened(x, gy + which)
                let gx = x0
                while (gx <= x1) {
                    if (!trim(gx)) { gx++; continue }
                    let startX = gx
                    while (gx <= x1 && trim(gx)) gx++
                    let o = which < 0 ? _createWallFace(startX, gx, gy) : _createWallRim(startX, gx, gy)
                    if (!o) continue
                    o.visible = false
                    out.push(o)
                }
            }
        }
        return out
    }
    function secretAt(cell) {
        return secretRooms.find(s => s.cell === cell) || null
    }
    // The closed secret whose cracked face a knight's body, its centre at
    // (x, y) and half wu wide, reaches: within secretDashReach wu of the
    // face, the centre in front of the cracked cell. null for none
    function secretTouched(x, y, half) {
        for (let s of secretRooms) {
            if (s.open) continue
            let dx = x - (s.gx + 0.5) * cellSize, dy = y - (s.gy + 0.5) * cellSize
            let off = dx * s.nx + dy * s.ny - cellSize / 2 - half
            let side = Math.abs(dx * s.ny - dy * s.nx)
            if (off > -0.05 && off <= Balance.dungeon.secretDashReach && side < cellSize / 2) return s
        }
        return null
    }
    // How straight a dash along (dirX, dirY), y up, heads into secret s's
    // wall: the cosine of the angle off straight, 1 head on, 0 along it
    function secretDashInto(s, dirX, dirY) {
        return -(dirX * s.nx + dirY * s.ny)
    }
    // A dash of this node's knight reached a cracked face and glanced off
    // it (Balance.dungeon.secretDashAngle), once a dash
    signal secretGlanced(string cell)
    // The secret the dash under way glanced off already
    property var _glancedBy: null
    // This node's knight's dash burst secret s: alone it opens at once,
    // in a session by the host. False when it does nothing
    function burstSecret(s) {
        if (!s || s.open) return false
        if (session.connected && !session.isHost) session.reportSecret(levelIndex, s.cell)
        else _openSecret(s.cell)
        return true
    }
    // Host: a node's knight opened the secret on that cell
    function _hostSecret(level, cell) {
        if (level !== levelIndex || levelType !== "dungeon") return
        _openSecret(cell)
    }
    // Alone, or the host: the secret on cell opens, and in a session every
    // screen is told
    function _openSecret(cell) {
        let s = secretAt(cell)
        if (!s || s.open) return
        _showSecret(s)
        _openedSecrets = _openedSecrets.concat([cell])
        if (session.connected)
            session.publishSecrets({ seed: session.runSeed, level: levelIndex, cells: _openedSecrets.slice() })
    }
    // Secret s opens on this screen: the walls on its cells go, the grid,
    // the shadows and the paths open, the faces and rims its opening bares
    // show, and its cache stands on its floor
    function _showSecret(s) {
        if (s.open) return
        s.open = true
        for (let o of s.built) { try { if (o) o.destroy() } catch(err) {} }
        dungeonObjects = dungeonObjects.filter(o => s.built.indexOf(o) < 0)
        s.built = []
        let carve = (x, y, type) => {
            grid[y][x] = type
            _setPathCell(x, y, true)
        }
        carve(s.gx, s.gy, cellHallway)
        for (let y = s.room.y; y < s.room.y + s.room.h; y++)
            for (let x = s.room.x; x < s.room.x + s.room.w; x++) carve(x, y, cellRoom)
        for (let o of s.trims) o.visible = Qt.binding(() => world.fx)
        updateOccluders()
        let band = dangerBand(dangerPosition)
        for (let f of s.cache) {
            let o = _placeBreakable(f, band)
            if (o) dungeonObjects.push(o)
        }
        if (s.clue) s.clue.open = true
        let cx = (s.gx + 0.5) * cellSize, cy = (s.gy + 0.5) * cellSize
        spawnShards(cx, cy, s.nx, s.ny, 12, "#5A6272", 0.28)
        spawnShards(cx, cy, s.nx, s.ny, 8, "#D8CDB6", 0.12)
        impactSound.play(0.7)
        logSound("sfx/punch_hitting", "secretOpen", 0, _distTo(cx, cy), 0.7)
        shake(0.4)
        runSecrets++
        minimap.requestPaint()
        // A thing of its cache the host broke before this screen opened it
        _applyBroken(_sessionBroken)
    }
    // The host's secrets opened in the level: every one here opens
    function _applySecrets(v) {
        if (!v || !session.connected || session.isHost || levelType !== "dungeon") return
        if (v.seed !== session.runSeed || v.level !== levelIndex) return
        for (let cell of v.cells) {
            let s = secretAt(cell)
            if (s) _showSecret(s)
        }
    }
    readonly property var _sessionSecrets: session.secrets
    on_SessionSecretsChanged: _applySecrets(_sessionSecrets)
    // Each physics step: this node's knight dashing into a cracked face
    // bursts it open, heading in within secretDashAngle of straight; at a
    // flatter angle, still into the wall, the dash glances off with a puff
    // of dust from the crack and a dull knock, once a dash
    function _stepSecrets() {
        if (secretRooms.length === 0) return
        if (!player || fallen || !player.isDashing) { _glancedBy = null; return }
        let s = secretTouched(player.xWu + player.widthWu / 2, player.yWu - player.heightWu / 2,
                              player.widthWu / 2)
        if (!s) return
        let into = secretDashInto(s, player.dashDirX, -player.dashDirY)
        if (into >= Math.cos(Balance.dungeon.secretDashAngle * Math.PI / 180) - 1e-6) {
            burstSecret(s)
        } else if (into > 0 && _glancedBy !== s) {
            _glancedBy = s
            let cx = (s.gx + 0.5 + s.nx * 0.5) * cellSize, cy = (s.gy + 0.5 + s.ny * 0.5) * cellSize
            spawnShards(cx, cy, s.nx, s.ny, 6, "#D8CDB6", 0.1)
            impactSound.play(0.25)
            logSound("sfx/punch_hitting", "secretGlance", 0, _distTo(cx, cy), 0.25)
            secretGlanced(s.cell)
        }
    }
    // What the minimap shows of cell (gx, gy): "" unexplored, "rock" or
    // "floor". A secret room is rock until it is opened
    function mapCell(gx, gy) {
        if (!exploredCells[gy] || !exploredCells[gy][gx]) return ""
        return grid[gy][gx] === cellWall ? "rock" : "floor"
    }

    function placeTorch(wx, wy, color) {
        let t = torchComponent.createObject(glowParent(), {
            xWu: wx, yWu: wy,
            flameColor: color || "#FF9A3C",
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            visible: Qt.binding(() => world.fx)
        })
        dungeonObjects.push(t)
        torches.push(t)
        return t
    }

    // A light rim on wall tops that border walkable ground to their north:
    // the far edge of a wall, catching the same light as the faces.
    Component {
        id: wallRimComponent
        Rectangle {
            property real pixelPerUnit: 1
            property real xWu: 0
            property real yWu: 0
            property real widthWu: 1
            x: xWu * pixelPerUnit
            y: (parent ? parent.height : 0) - yWu * pixelPerUnit
            width: widthWu * pixelPerUnit
            height: Math.max(2, pixelPerUnit / 12)
            color: "#5A6A80"
            opacity: 0.8
        }
    }
    function createWallRims() {
        for (let gy = 0; gy < gridHeight - 1; gy++) {
            let gx = 0
            while (gx < gridWidth) {
                let isRim = grid[gy][gx] === cellWall && grid[gy + 1][gx] !== cellWall
                if (!isRim) { gx++; continue }
                let startX = gx, secret = _secretOf(gx, gy)
                while (gx < gridWidth && grid[gy][gx] === cellWall && grid[gy + 1][gx] !== cellWall
                       && _secretOf(gx, gy) === secret)
                    gx++
                _keepSecretBuilt(secret, _createWallRim(startX, gx, gy))
            }
        }
    }
    function _createWallRim(fromGx, toGx, gy) {
        let r = wallRimComponent.createObject(world.room, {
            xWu: fromGx * cellSize, yWu: (gy + 1) * cellSize,
            widthWu: (toGx - fromGx) * cellSize,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            visible: Qt.binding(() => world.fx)
        })
        if (campStyled) r.color = campLook.rim
        dungeonObjects.push(r)
        return r
    }

    // Brick faces on every wall cell whose southern neighbour is walkable,
    // merged into runs like the walls themselves.
    readonly property real wallFaceWu: 0.7
    function createWallFaces() {
        for (let gy = 1; gy < gridHeight; gy++) {
            let gx = 0
            while (gx < gridWidth) {
                let isFace = grid[gy][gx] === cellWall && grid[gy - 1][gx] !== cellWall
                if (!isFace) { gx++; continue }
                let startX = gx, secret = _secretOf(gx, gy)
                while (gx < gridWidth && grid[gy][gx] === cellWall && grid[gy - 1][gx] !== cellWall
                       && _secretOf(gx, gy) === secret)
                    gx++
                _keepSecretBuilt(secret, _createWallFace(startX, gx, gy))
            }
        }
    }
    function _createWallFace(fromGx, toGx, gy) {
        let f = wallFaceComponent.createObject(world.room, {
            xWu: fromGx * cellSize,
            yWu: gy * cellSize + wallFaceWu,
            widthWu: (toGx - fromGx) * cellSize,
            heightWu: wallFaceWu,
            color: campStyled ? campLook.face : "#3A4658",
            faceStyle: campStyled ? campLook.faceStyle : "bricks",
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            visible: Qt.binding(() => world.fx)
        })
        dungeonObjects.push(f)
        return f
    }

    function spawnPlayer(px, py) {
        console.log("[Game] spawnPlayer at", px, py)
        resetFightRecord()
        player = playerComponent.createObject(world.room, {
            xWu: px, yWu: py,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            world: world.physics,
            gameWorld: world,
            categories: catPlayer,
            collidesWith: catWall | catProjectile | catProp,
            // Attack sensor detects enemies
            attackSensorCategories: catPlayer,
            attackSensorCollidesWith: catEnemy
        })
        if (player) {
            console.log("[Game] Player created:", player, "xWu:", player.xWu, "yWu:", player.yWu,
                        "width:", player.width, "height:", player.height,
                        "physics world:", player.world)
        } else {
            console.log("[Game] ERROR: playerComponent.createObject returned null")
        }
    }

    // The spawn table at a danger: Balance.spawn with Balance.depth added
    // once per step of it (a share of it between two), each number within
    // its cap, and Balance.party.enemiesPerKnight for each of knights
    // (1 when left out) beyond the first
    function spawnRolls(d, knights) {
        let sb = Balance.spawn, bd = Balance.depth
        let more = Math.floor(d * bd.enemies) + _extraKnights(knights) * Balance.party.enemiesPerKnight
        return {
            enemiesMin: Math.min(bd.enemiesCap, sb.enemiesMin + more),
            enemiesMax: Math.min(bd.enemiesCap, sb.enemiesMax + more),
            weakChance: Math.max(0, sb.weakChance + d * bd.weakChance),
            leadShare: Math.max(0, Math.min(bd.leadCap, sb.leadShare + d * bd.leadShare)),
            guardianChance: Math.min(bd.typeCap, sb.guardianChance + d * bd.guardianChance),
            guardianChanceTough: Math.min(bd.typeCap, sb.guardianChanceTough + d * bd.guardianChance),
            spitterChance: Math.min(bd.typeCap, sb.spitterChance + d * bd.spitterChance),
            // From its depth on, a share of the leads are slingers (issue #322)
            slingerChance: Math.floor(d) >= sb.slingerDepth ? sb.slingerChance : 0
        }
    }

    // The rooms with a lead (issue #269), of rooms counted from 0, the
    // first occupied of them holding an enemy: share of rooms (rounded),
    // no more than are occupied, picked from those by rand. Dealt, not
    // rolled: how many rooms have a lead is the table's on every seed
    // less leads fewer than the share gives, for a room whose lead is
    // known already (the Warden's)
    function dealLeads(rooms, occupied, share, rand, less) {
        let picks = []
        for (let i = 0; i < occupied; i++) picks.push(i)
        shuffle(picks, rand)
        return picks.slice(0, Math.max(0, Math.min(occupied, Math.round(rooms * (share || 0)) - (less || 0))))
    }
    // The tiers of n fodder enemies (0=weak, 1=normal) of a dungeon of
    // total enemies in the table's mix, shuffled: weakChance of total
    // (rounded) are weak, no more than n, the rest normal. The mix of a
    // dungeon is the table's, not a roll's luck
    function dealTiers(n, total, sb, rand) {
        let weak = Math.min(n, Math.round(total * sb.weakChance))
        let tiers = []
        for (let i = 0; i < n; i++) tiers.push(i < weak ? 0 : 1)
        return shuffle(tiers, rand)
    }
    function shuffle(a, rand) {
        for (let i = a.length - 1; i > 0; i--) {
            let j = Math.floor(rand() * (i + 1))
            let t = a[i]; a[i] = a[j]; a[j] = t
        }
        return a
    }

    // An enemy's attack at a danger
    function enemyAtk(type, d) {
        return Balance.enemy[type].atk + Math.round(d * Balance.depth.atk)
    }
    // An enemy's HP at a danger (0 when left out) in a dungeon built for
    // knights (1 when left out): Balance.depth.hp of it more per step of
    // the danger, and on that Balance.party.hpPerKnight of it more for each
    // knight beyond the first. A tough one, a room's lead, has its type's
    // leadHp share of it
    function enemyHp(type, tier, knights, d) {
        let hp = enemyBaseHp(type, tier)
        return Math.round(hp * (1 + (d || 0) * Balance.depth.hp)
                          * (1 + _extraKnights(knights) * Balance.party.hpPerKnight))
    }
    // An enemy's HP at danger 0 for one knight: its tier's and its type's
    // bonus, of a lead (tier 2) its type's leadHp share (issue #288)
    function enemyBaseHp(type, tier) {
        let t = Balance.enemy[type]
        let hp = Balance.enemy.tierHp[tier] + t.hpBonus
        return tier === 2 ? Math.round(hp * t.leadHp) : hp
    }
    function _extraKnights(knights) { return Math.max(0, (knights || 1) - 1) }

    // --- The Hollow Warden (Balance.boss, issue #274) ---
    // Whether the dungeon at depth d ends in a boss room, and which
    // appearance of the Warden it holds there: 0 at the first boss depth.
    // Off a boss depth (the dojo's boss room) the one of the next
    function isBossDepth(d) {
        let n = Balance.boss.every
        return n > 0 && (d + 1) % n === 0
    }
    function bossAppearance(d) {
        return Math.max(0, Math.ceil((d + 1) / Balance.boss.every) - 1)
    }
    // Its HP at appearance n for knights at danger d (0 when left out), the
    // danger's depth.hp share counted up to boss.depthUpTo, and its tempo
    function wardenHp(n, knights, d) {
        let b = Balance.boss
        return Math.round(b.hp * (1 + n * b.hpGrow) * (1 + Math.min(d || 0, b.depthUpTo) * Balance.depth.hp)
                          * (1 + _extraKnights(knights) * Balance.party.hpPerKnight))
    }
    function wardenTempo(n) { return 1 + n * Balance.boss.tempoGrow }
    // The Warden at appearance n, its corner at (ex, ey), for knights;
    // dormant until its room shuts, its stone cracked by the n defeats
    // before. In a session only the host spawns
    function spawnWarden(ex, ey, n, knights, dormant) {
        let ehp = wardenHp(n, knights, danger)
        let props = {
            xWu: ex, yWu: ey, widthWu: Balance.boss.size, heightWu: Balance.boss.size,
            hp: ehp, maxHp: ehp, atk: enemyAtk("warden", danger), def: Balance.enemy.warden.def,
            tier: 2, enemyType: "warden", tempo: wardenTempo(n), dormant: dormant === true,
            cracks: Math.min(n, Balance.boss.cracks), fromHole: ""
        }
        if (!session.connected) _makeEnemy(props)
        else if (session.isHost) session.spawnEnemy(props)
    }
    // A boss dungeon's last room (carveDungeon): {x, y, w, h} in cells,
    // null in any other dungeon
    property var bossRoom: null
    function inBossRoom(gx, gy) {
        let r = bossRoom
        return !!r && gx >= r.x && gx < r.x + r.w && gy >= r.y && gy < r.y + r.h
    }
    // Its gates on every edge where a corridor meets it, the exit's shaft
    // among them, and the Warden asleep where the plan has it, w
    // (rollEnemies), its middle (BossFight)
    function placeBossRoom(w) {
        let r = bossRoom
        if (!r) return
        let edges = []
        let open = (x, y) => x >= 0 && x < gridWidth && y >= 0 && y < gridHeight && grid[y][x] !== cellWall
        for (let gy = r.y; gy < r.y + r.h; gy++)
            for (let gx = r.x; gx < r.x + r.w; gx++)
                for (let n of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
                    let cx = gx + n[0], cy = gy + n[1]
                    if (inBossRoom(cx, cy) || !open(cx, cy)) continue
                    edges.push({ gx: cx, gy: cy, nx: -n[0], ny: -n[1],
                                 exit: cx === exitGridX && cy === r.y + r.h })
                }
        let n = bossAppearance(depth)
        bossFight.setUp(r, edges, n)
        spawnWarden(w.x, w.y, n, partyKnights, true)
        console.log("[Game] The Warden's room at", r.x, r.y, r.w, "x", r.h, "with", edges.length,
                    "gates, appearance", n)
    }
    // The dojo's "bossroom": the knight stands in the corridor's cell of
    // the boss room's first way in, facing the room; a few steps on and
    // the room shuts
    function toBossDoor() {
        let g = bossFight.gates.find(x => !x.exit)
        if (!player || !g) return
        let gx = parseInt(g.cell.split(",")[0]), gy = parseInt(g.cell.split(",")[1])
        let x = (gx + 0.5) * cellSize, y = (gy + 0.5) * cellSize
        player.xWu = x - player.widthWu / 2
        player.yWu = y + player.heightWu / 2
        player.facingAngle = Math.atan2(g.cyWu - y, g.cxWu - x) * 180 / Math.PI
        revealAroundPlayer()
        snapCamera()
    }
    // The camera on the knight at once, not easing over from where it
    // looked: after a scenario or a bench moved the knight
    function snapCamera() {
        let m = gameCamera.mode
        gameCamera.mode = ClayWorld2dCamera.Follow
        gameCamera._update()
        gameCamera.mode = m
    }
    // The Warden's HP passed a mark, and its fall (Enemy)
    function bossMark(enemy, what) { bossFight.mark(enemy, what) }
    function bossFell(enemy) { bossFight.fell(enemy) }

    // knights: the knights the dungeon is built for, 1 when left out;
    // fromHole the spawn hole it crawls out of, "gx,gy" (issue #157)
    function spawnEnemy(ex, ey, tier, type, knights, fromHole) {
        // A rolled tier 0 is the weak tier, not a missing one
        tier = tier === undefined ? 1 : tier
        type = type || "grunt"
        if (type === "warden") return spawnWarden(ex, ey, bossAppearance(depth), knights, false)
        let stats = Balance.enemy[type]
        let ehp = enemyHp(type, tier, knights, danger)
        let eatk = enemyAtk(type, danger)
        let edef = stats.def
        let props = {
            xWu: ex, yWu: ey,
            hp: ehp, maxHp: ehp,
            atk: eatk, def: edef,
            tier: tier,
            enemyType: type,
            fromHole: fromHole || ""
        }
        // In a session only the host spawns, for every node
        if (!session.connected)
            _makeEnemy(props)
        else if (session.isHost)
            session.spawnEnemy(props)
    }

    // The room of rooms that cell (gx, gy) lies in, its index; -1 for a
    // cell in none, a corridor's
    function roomIndexAt(gx, gy) {
        for (let i = 0; i < rooms.length; i++) {
            let r = rooms[i]
            if (gx >= r.x && gx < r.x + r.w && gy >= r.y && gy < r.y + r.h) return i
        }
        return -1
    }
    // The room an enemy spawned with these props stands in: the cell of
    // its centre's
    function _spawnRoom(props) {
        let w = props.widthWu !== undefined ? props.widthWu : 0.8
        let h = props.heightWu !== undefined ? props.heightWu : 0.8
        return roomIndexAt(Math.floor((props.xWu + w / 2) / cellSize),
                           Math.floor((props.yWu - h / 2) / cellSize))
    }
    // The other enemies of enemy e's room still standing (Balance.lead
    // .watch, issue #366): spawned in it with the dungeon or the fight
    // room, not out of a spawn hole, and no room's lead
    function roomFellows(e) {
        if (!e || e.roomIndex < 0) return 0
        let n = 0
        for (let o of enemies)
            if (o && o !== e && o.destroyed === false && o.roomIndex === e.roomIndex && !o.lead && o.fromHole === "")
                n++
        return n
    }

    // The enemies made in this scene so far: each is named after its
    // count, "enemy-<n>", unless props names it
    property int _enemySerial: 0
    // An enemy item from what it is (props: where it stands, its stats,
    // tier and type); objectId is its replicated object in a session
    function _makeEnemy(props, objectId) {
        objectId = objectId || ""
        if (objectId !== "" && _enemyById[objectId]) return _enemyById[objectId]
        let remote = objectId !== "" && !session.isHost
        let enemy = enemyComponent.createObject(world.room, Object.assign({}, props, {
            objectName: props.objectName || "enemy-" + (++_enemySerial),
            roomIndex: _spawnRoom(props),
            objectId: objectId,
            network: objectId !== "" ? session.network : null,
            remote: remote,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            world: world.physics,
            gameWorld: world,
            categories: catEnemy,
            // A shot's sensor: a shot sent back hits it
            collidesWith: catWall | catPlayer | catProp | catProjectile
        }))
        if (enemy) {
            console.log("[Game] Enemy created -", enemy.enemyType, "tier:", enemy.tier, "hp:", enemy.hp,
                        objectId !== "" ? (remote ? "shown for " : "run as ") + objectId : "")
            if (!remote) enemy.target = player
            enemies.push(enemy)
            // A dead enemy leaves the list as it dies: once its item is
            // gone, what was left of it read destroyed as undefined, not
            // true, and passed every check for a living one
            enemy.destroyedChanged.connect(() => {
                if (enemy.destroyed) world.enemies = world.enemies.filter(x => x !== enemy)
            })
            if (objectId !== "") _enemyById[objectId] = enemy
            let h = enemy.fromHole !== "" ? holeAt(enemy.fromHole) : null
            if (h) _holeEvent(h, "creature")
        } else {
            console.log("[Game] ERROR: enemyComponent.createObject returned null")
        }
        return enemy
    }

    function spawnDeathParticles(wx, wy) {
        let colors = ["#CC4444", "#8B3A3A", "#FF6644", "#AA2222", "#FF8866"]
        for (let i = 0; i < 8; i++) {
            let angle = (i / 8) * Math.PI * 2 + (Math.random() - 0.5)
            let speed = 1.5 + Math.random() * 2.0
            deathParticleComp.createObject(world.room, {
                xWu: wx, yWu: wy,
                velX: Math.cos(angle) * speed,
                velY: Math.sin(angle) * speed,
                color: colors[Math.floor(Math.random() * colors.length)],
                pixelPerUnit: Qt.binding(() => world.pixelPerUnit)
            })
        }
    }

    // In a session the host's spitter fires on every node: each node flies
    // the shot under the host's id for it, and it hurts only that node's
    // knight. That node judges it by its knight's own state - hit, blocked,
    // dodged - and reports it, and the shot goes on every screen
    // (issue #18). One that meets no knight bursts on each screen alone.
    // A perfect block sends it back (issue #283): the knight's node sends
    // it back from where its shield met it, and every other node sends its
    // shot of that id back from there too when the report comes. The node
    // that sent it back judges the enemy it hits and reports that it went.
    property int _shotCount: 0
    property var _shotById: ({})
    // The shots sent back on this screen, by id: one arriving after its
    // report flies no more on its way to the knight
    property var _shotsBack: ({})
    // A shot met a knight: this node's (local) or another's, which reported
    // it; result as Player.takeDamage's, "blocked" for a deflected one,
    // "perfect" for one a perfect block sent back, which flies on, and
    // "enemy" for one sent back that hit an enemy
    signal shotEnded(string shotId, string result, bool local)
    // A perfect block sent shot id back: this node's knight's (local) or
    // another's, which reported it
    signal shotSentBack(string shotId, bool local)
    // perfectFrames is its shooter's perfect-block window in physics steps
    // (Enemy.perfectFrames), 0 or none for the knight's own; shooter the
    // enemy that fired it, if any
    function spawnProjectile(px, py, dirX, dirY, damage, perfectFrames, shooter) {
        let id = "shot" + (++_shotCount)
        let pf = perfectFrames > 0 ? perfectFrames : 0
        if (session.connected && session.isHost)
            session.sendShot({id: id, x: px, y: py, dx: dirX, dy: dirY, damage: damage, pf: pf,
                              by: shooter ? shooter.objectId : ""})
        _flyShot(id, px, py, dirX, dirY, damage, pf)
        _shotBy(id, shooter)
    }
    // The enemy that fired each shot and slung each ball in flight, by its
    // id, on every node: a lead's stance answers what a knight's shield
    // made of it as of its lunge (Enemy.strikeMet, issue #364)
    property var _shooterOf: ({})
    function _shotBy(id, shooter) {
        if (shooter) _shooterOf[id] = shooter
    }
    // This node's knight met shot or ball id: result as Player.takeDamage
    // says it, told to the enemy that fired it; one its held shield
    // stopped opens a riposte's window on a lead (Balance.lead.riposte)
    function _shotMet(id, result) {
        let e = _shooterOf[id]
        delete _shooterOf[id]
        if (e && !e.destroyed && e.strikeMet) e.strikeMet(result)
        if (result === "blocked" && e && !e.destroyed && player && player.riposteOpen) player.riposteOpen(e)
    }
    // This node's knight met shot id; sent back ("perfect") from (x, y)
    function shotLanded(id, result, x, y) {
        _shotMet(id, result)
        shotEnded(id, result, true)
        let report = {source: "shot", id: id, result: result}
        if (result === "perfect") {
            let proj = _shotById[id]
            _shotsBack[id] = true
            countFight("shotBack")
            shotSentBack(id, true)
            report.x = x
            report.y = y
            if (proj) { report.dx = proj.dirX; report.dy = proj.dirY }
        }
        if (session.connected) session.reportStruck(report)
    }
    // Another node's knight met shot id: it goes here too, its impact is
    // the other node's; sent back, it flies back here too
    function _endShot(id, result) {
        let proj = _shotById[id]
        if (proj && !proj.destroyed) proj.vanish()
        shotEnded(id, result, false)
    }
    function _shotReported(r) {
        if (r.result !== "perfect") {
            _endShot(r.id, r.result)
            return
        }
        // From where that node's shield met it, the way it flies back. A
        // shot already gone here flies again from there
        let proj = _shotById[r.id]
        if (!proj || proj.destroyed) {
            _flyShot(r.id, r.x, r.y, -r.dx, -r.dy, 0)
            proj = _shotById[r.id]
        }
        _shotsBack[r.id] = true
        if (proj) {
            proj.xWu = r.x
            proj.yWu = r.y
            proj.dirX = -r.dx
            proj.dirY = -r.dy
            proj.sendBack(false, 0)
        }
        shotEnded(r.id, r.result, false)
        shotSentBack(r.id, false)
    }
    function _flyShot(id, px, py, dirX, dirY, damage, perfectFrames) {
        let proj = projectileComponent.createObject(world.room, {
            shotId: id,
            xWu: px, yWu: py,
            dirX: dirX, dirY: dirY,
            speed: Balance.projectile.speed,
            damage: damage,
            perfectFrames: perfectFrames > 0 ? perfectFrames : 0,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            world: world.physics,
            gameWorld: world,
            // Solid fixture: collides with walls
            categories: catProjectile,
            collidesWith: catWall,
            // Sensor fixture: detects the knight, and the enemy a shot
            // sent back hits
            sensorCategories: catProjectile,
            sensorCollidesWith: catPlayer | catEnemy
        })
        if (proj) {
            _shotById[id] = proj
            proj.gone.connect(() => { if (world._shotById[id] === proj) delete world._shotById[id] })
            console.log("[Game] Projectile", id, "spawned at", px.toFixed(1), py.toFixed(1))
        }
    }

    // --- The slinger's metal balls (Balance.ball, issue #322) ---
    // In a session the host's slinger slings on every node: each node
    // flies the ball under the host's id for it and bounces it off the
    // walls itself - mirrored off the grid's cells, so its path is the
    // same on every screen. It hurts only that node's knight: that node
    // judges it by its knight's own state and reports it - "hit" where
    // the ball fell, or "blocked" or "perfect" where the shield met it and
    // the way it went -, and every other node puts its ball of that id
    // there, falling or turned. The node whose knight's shield turned it
    // judges the enemy it hits and reports where it fell ("enemy"). A
    // ball that falls at a wall or at the end of its time falls on each
    // screen alone.
    property int _ballCount: 0
    property var _ballById: ({})
    // Balls a report reached before the host's ball did, by id: it flies
    // no more when it comes
    property var _ballsDone: ({})
    // Ball id bounced off a wall here, its n-th, its centre at (x, y)
    signal ballBounced(string ballId, int n, real x, real y)
    // A shield turned ball id: by "blocked" or "perfect", this node's
    // knight's (local) or another's, which reported it; (dx, dy) the way
    // it went
    signal ballTurned(string ballId, string by, bool local, real dx, real dy)
    // Ball id fell here: how (MetalBall.fell), its wall bounces, by what a
    // shield turned it ("" none), and where its centre was
    signal ballFell(string ballId, string how, int bounces, string turnedBy, real x, real y)
    // Whether cell (gx, gy) stops a ball: a wall, a shut door, or past the
    // grid's edge
    function ballSolid(gx, gy) {
        if (gy < 0 || gy >= grid.length || !grid[gy] || gx < 0 || gx >= grid[gy].length) return true
        if (grid[gy][gx] === cellWall) return true
        return doors.length > 0 && doorShut(gx + "," + gy)
    }
    // A slinger slings a ball from its centre (x, y) along (dx, dy),
    // damage the blow it deals a knight: the host's on every node.
    // perfectFrames is its slinger's perfect-block window, as a shot's
    function spawnBall(x, y, dx, dy, damage, perfectFrames, shooter) {
        let id = "ball" + (++_ballCount)
        let pf = perfectFrames > 0 ? perfectFrames : 0
        if (session.connected && session.isHost)
            session.sendBall({id: id, x: x, y: y, dx: dx, dy: dy, damage: damage, pf: pf,
                              by: shooter ? shooter.objectId : ""})
        playBallShot(x, y)
        _shotBy(id, shooter)
        return _flyBall(id, x, y, dx, dy, damage, pf)
    }
    // This node's knight met ball id: "hit" where it fell at (x, y), or
    // "blocked" or "perfect" where its shield turned it there, along
    // (dx, dy)
    function ballLanded(id, result, x, y, dx, dy) {
        _shotMet(id, result)
        let report = {source: "ball", id: id, result: result, x: x, y: y}
        if (result === "blocked" || result === "perfect") {
            report.dx = dx
            report.dy = dy
            countFight("ballBack", result === "perfect" ? 1 : 0)
            ballTurned(id, result, true, dx, dy)
        }
        if (session.connected) session.reportStruck(report)
    }
    // Another node's knight met ball id, or its shield's ball an enemy:
    // here it falls there, or is turned from there the way it went
    function _ballReported(r) {
        let b = _ballById[r.id]
        if (r.result === "blocked" || r.result === "perfect") {
            if (!b || b.destroyed) b = _flyBall(r.id, r.x, r.y, r.dx, r.dy, 0)
            _ballsDone[r.id] = true
            if (b) b.turn(r.result, false, 0, r.x, r.y, r.dx, r.dy)
            ballTurned(r.id, r.result, false, r.dx, r.dy)
            return
        }
        _ballsDone[r.id] = true
        if (b && !b.destroyed) b.fallAt(r.x, r.y, "report")
    }
    function _flyBall(id, x, y, dx, dy, damage, perfectFrames) {
        let size = Balance.ball.size
        let b = ballComponent.createObject(world.room, {
            ballId: id,
            xWu: x - size / 2, yWu: y + size / 2,
            dirX: dx, dirY: dy,
            damage: damage,
            perfectFrames: perfectFrames > 0 ? perfectFrames : 0,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            world: world.physics,
            gameWorld: world,
            // Its sensor: the knight, and the enemy a shield's ball hits;
            // the walls are the grid's (ballSolid)
            sensorCategories: catProjectile,
            sensorCollidesWith: catPlayer | catEnemy
        })
        if (!b) return null
        _ballById[id] = b
        b.bounced.connect((n, bx, by) => {
            playBallBounce(bx, by, "bounce")
            world.ballBounced(id, n, bx, by)
        })
        b.fell.connect(how => {
            playBallBounce(b.centreX, b.centreY, "fall")
            world.ballFell(id, how, b.bounces, b.turnedBy, b.centreX, b.centreY)
        })
        b.gone.connect(() => { if (world._ballById[id] === b) delete world._ballById[id] })
        console.log("[Game] Ball", id, "from", x.toFixed(1), y.toFixed(1))
        return b
    }

    // --- The bolt (Balance.bolt, issue #319) ---
    // A knight's bolt flies on every screen: the firing node flies its own
    // (own), which deals the first enemy it meets its blow, and sends it to
    // the others, which fly it under the firing node's id to be seen. It
    // hurts no knight anywhere. Each screen ends it at the first enemy or
    // wall it meets there, or past its reach; the firing node tells the
    // others where and how it ended, and a bolt still flying on another
    // screen ends there that way then
    property int _boltCount: 0
    property var _boltById: ({})
    // A bolt ended on this screen: its id, how ("enemy", "wall" or
    // "reach", on another screen as the firing node said when its report
    // came first), the enemy it met or null, the damage it dealt, where
    // its centre was, how far it had flown, and whether it was this
    // screen's knight's
    signal boltEnded(string boltId, string how, var enemy, int dealt, real x, real y,
                     real travelled, bool own)
    // This node's knight lets a bolt loose from (x, y), its centre, along
    // (dx, dy), dealing damage to the first enemy it meets; strong, the
    // stronger version (Balance.combo.bolt), bigger and faster, on every
    // screen
    function fireBolt(x, y, dx, dy, damage, strong) {
        let id = (session.connected ? session.nodeId : "solo") + "-bolt" + (++_boltCount)
        playBoltShot()
        session.sendBolt({id: id, x: x, y: y, dx: dx, dy: dy, strong: strong === true})
        return _flyBolt(id, x, y, dx, dy, damage, true, strong === true)
    }
    function _flyBolt(id, x, y, dx, dy, damage, own, strong) {
        let size = strong ? Balance.combo.bolt.size : Balance.bolt.size
        let b = boltComponent.createObject(world.room, {
            boltId: id, own: own, damage: damage, strong: strong === true,
            fromX: x, fromY: y, dirX: dx, dirY: dy,
            xWu: x - size / 2, yWu: y + size / 2,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            world: world.physics,
            gameWorld: world,
            // Solid fixture: a wall or a closed door stops it
            categories: catProjectile,
            collidesWith: catWall,
            // Sensor fixture: the enemies, never a knight
            sensorCategories: catProjectile,
            sensorCollidesWith: catEnemy
        })
        if (!b) return null
        _boltById[id] = b
        b.ended.connect((how, enemy, dealt) => world._boltEnd(b, how, enemy, dealt))
        console.log("[Game] Bolt", id, own ? "(own)" : "", "from", x.toFixed(1), y.toFixed(1))
        return b
    }
    // Bolt b ended here: sparks and its hit where it met an enemy or a
    // wall, past its reach it fades without either; the own one counts its
    // hit, shows its damage and tells the others where and how it ended
    function _boltEnd(b, how, enemy, dealt) {
        let id = b.boltId, x = b.centreX, y = b.centreY
        if (_boltById[id] === b) delete _boltById[id]
        let bo = Balance.bolt
        if (fx && how !== "reach")
            spawnSparks(x, y, -b.dirX, -b.dirY, bo.sparks, bo.coreColor)
        if (fx) spawnRing(x, y, b.strong ? Balance.combo.color : bo.color, how === "enemy" ? 1.0 : 0.6)
        if (how === "enemy" || how === "wall") {
            let gain = b.own ? 1 : remoteGain(x, y)
            if (how !== "enemy") gain *= bo.wallGain
            if (gain > 0) playBoltHit(gain, x, y)
        }
        if (b.own) {
            if (how === "enemy" && enemy) {
                countFight("boltHit")
                spawnDamageNumber(enemy.xWu, enemy.yWu, dealt, bo.coreColor)
                if (fx) _trauma(bo.trauma)
            }
            session.endBolt({id: id, x: x, y: y, how: how})
        }
        console.log("[Game] Bolt", id, "ended:", how, "after", b.travelled.toFixed(2), "wu")
        boltEnded(id, how, enemy, dealt, x, y, b.travelled, b.own)
    }
    // The firing node's bolt ended at (x, y), at an enemy, a wall or its
    // reach (how): here too, that way, if it flies still
    function _boltEndReported(r) {
        let b = _boltById[r.id]
        delete _boltById[r.id]
        try {
            if (!b || b.destroyed) return
        } catch (err) { return }
        b.xWu = r.x - b.widthWu / 2
        b.yWu = r.y + b.heightWu / 2
        b.end(r.how === "enemy" || r.how === "wall" ? r.how : "reach", null, 0)
    }

    function spawnSpitParticles(wx, wy) {
        let colors = ["#6B8E4A", "#8EBB5A", "#AADD66", "#4A6B2A"]
        for (let i = 0; i < 5; i++) {
            let angle = (i / 5) * Math.PI * 2 + (Math.random() - 0.5)
            let speed = 0.8 + Math.random() * 1.2
            deathParticleComp.createObject(world.room, {
                xWu: wx, yWu: wy,
                velX: Math.cos(angle) * speed,
                velY: Math.sin(angle) * speed,
                color: colors[Math.floor(Math.random() * colors.length)],
                pixelPerUnit: Qt.binding(() => world.pixelPerUnit)
            })
        }
    }

    function spawnDeflectParticles(wx, wy) {
        let colors = ["#7AB8D4", "#A0D0E8", "#FFFFFF", "#4A90A4"]
        for (let i = 0; i < 6; i++) {
            let angle = (i / 6) * Math.PI * 2 + (Math.random() - 0.5)
            let speed = 1.0 + Math.random() * 1.5
            deathParticleComp.createObject(world.room, {
                xWu: wx, yWu: wy,
                velX: Math.cos(angle) * speed,
                velY: Math.sin(angle) * speed,
                color: colors[Math.floor(Math.random() * colors.length)],
                pixelPerUnit: Qt.binding(() => world.pixelPerUnit)
            })
        }
    }

    // Floating damage number component
    Component {
        id: damageNumberComp
        Text {
            id: _dmgText
            property real pixelPerUnit: 1
            property real xWu: 0
            property real yWu: 0
            property real startYWu: 0
            x: xWu * pixelPerUnit - width / 2
            y: parent ? parent.height - yWu * pixelPerUnit - height : 0
            font.pixelSize: 14
            font.bold: true
            style: Text.Outline
            styleColor: "#000000"
            z: 999
            SequentialAnimation {
                running: true
                ParallelAnimation {
                    NumberAnimation { target: _dmgText; property: "yWu"; to: _dmgText.startYWu + 1.5; duration: 600; easing.type: Easing.OutQuad }
                    NumberAnimation { target: _dmgText; property: "opacity"; from: 1.0; to: 0; duration: 600 }
                }
                ScriptAction { script: _dmgText.destroy() }
            }
        }
    }

    // A number over what was hit, healed or picked up: how hard a strike
    // landed shows in normal play. Above the darkness, readable where the
    // light does not reach
    function spawnDamageNumber(wx, wy, amount, color) {
        damageNumberComp.createObject(glowParent(), {
            objectName: "damageNumber",
            xWu: wx, yWu: wy + 0.5,
            startYWu: wy + 0.5,
            text: "" + amount,
            color: color,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit)
        })
    }

    // The knight's own hurt is told by its flash and the HP bar's chunk:
    // a number over it is for tuning, in debug mode only
    function spawnHurtNumber(wx, wy, amount, color) {
        if (debugMechanics) spawnDamageNumber(wx, wy, amount, color)
    }

    // A word over the struck enemy - PARRY, PERFECT - shows in normal play
    function spawnWord(wx, wy, word, color) {
        damageNumberComp.createObject(world.room, {
            objectName: "fightWord",
            xWu: wx, yWu: wy + 0.5,
            startYWu: wy + 0.5,
            text: word,
            color: color,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit)
        })
    }

    function spawnParryEffect(wx, wy) {
        let colors = ["#FFD700", "#FFFFFF", "#FFE866", "#FFFFAA"]
        for (let i = 0; i < 5; i++) {
            let angle = (i / 5) * Math.PI * 2 + (Math.random() - 0.5)
            let speed = 2.0 + Math.random() * 1.5
            deathParticleComp.createObject(world.room, {
                xWu: wx, yWu: wy,
                velX: Math.cos(angle) * speed,
                velY: Math.sin(angle) * speed,
                color: colors[Math.floor(Math.random() * colors.length)],
                pixelPerUnit: Qt.binding(() => world.pixelPerUnit)
            })
        }
    }

    function blockEntrance() {
        let wx = entranceGridX * cellSize
        let wy = cellSize  // Bottom edge of map
        let wall = createWallAt(wx, wy, cellSize, cellSize)
        wall.opacity = 0  // Invisible blocker
        console.log("[Game] Entrance blocked at grid x=", entranceGridX)
    }

    function placeExitSensor() {
        let wx = exitGridX * cellSize
        let wy = yWuMax  // Top edge of map
        exitSensor = wallComponent.createObject(world.room, {
            xWu: wx, yWu: wy, widthWu: cellSize, heightWu: cellSize,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            world: world.physics,
            categories: catWall,
            collidesWith: catPlayer,
            sensor: true
        })
        exitSensor.opacity = 0
        dungeonObjects.push(exitSensor)
        // The stairs glow in the next dungeon's torch colour: in a dungeon
        // where it would stand were the party to leave now, in the village
        // where it stands
        exitStairs = exitStairsComponent.createObject(world.room, {
            xWu: wx, yWu: wy, widthWu: cellSize, heightWu: cellSize,
            glow: Qt.binding(() => Balance.danger.looks[dangerBand(world.nextPosition)].torch),
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            visible: Qt.binding(() => world.fx)
        })
        dungeonObjects.push(exitStairs)
        console.log("[Game] Exit sensor placed at grid x=", exitGridX)
    }

    function clearDungeon() {
        fishing.reset()
        bossFight.clear()
        bossRoom = null
        _attackRng = null
        exitSensor = null
        exitStairs = null

        // Destroy enemies. In a session the host despawns its enemies on
        // every node; a joiner's go when the host's do, which may already
        // be the next level's
        for (let e of enemies.slice()) {
            if (!e || e.destroyed) continue
            if (e.objectId !== "" && session.connected) {
                if (session.isHost) session.despawnEnemy(e.objectId)
                continue
            }
            // Its name goes at once, its item at the end of the turn: a
            // reload's state put back in this turn is for the enemy that
            // takes the name next (issue #385)
            e.objectName = ""
            try { e.destroy() } catch(err) {}
        }
        enemies = enemies.filter(e => e && !e.destroyed && e.remote && session.connected)
        let kept = {}
        for (let e of enemies) kept[e.objectId] = e
        _enemyById = kept

        // Gold drops go as the enemies do: the host's on every node with
        // their despawn, a joiner's when that arrives; and so do the
        // pouches: one left on the floor is lost
        goldClaims.clear()
        pouchClaims.clear()

        // Destroy remote players
        session.clearRemotePlayers()

        // The dig ends with its vein, which goes with the level's objects
        if (player) player.digging = false
        dig = null
        veins = []
        rockFaces = []
        _cutVeins = []
        _cutsAsked = ({})
        for (let w of wonGems.slice()) w.destroy()
        wonGems = []
        _gemsFlying = []
        veinSounds = []
        holes = []
        _holeRuns = ({})
        _holePuffs = ({})
        holeEvents = []
        holeSounds = []
        deepTravellers = []
        critters = []
        critterMarks = []
        _deepRuns = ({})
        deepTravellerEvents = []
        deepTravellerSounds = []
        deepRoomActive = false

        // Destroy player, its name at once as an enemy's
        if (player) {
            player.objectName = ""
            try { player.destroy() } catch(err) {}
            player = null
        }

        // Destroy all tracked dungeon objects (walls, floors)
        for (let obj of dungeonObjects) {
            try { if (obj) obj.destroy() } catch(err) {}
        }
        dungeonObjects = []
        campfire = null
        campCat = null
        campTravellers = []
        campDog = null
        campTalk = null
        campFreed.clear()
        campSounds.clear()
        features = []
        featureShowcase = false
        breakables = []
        _propCells = ({})
        _buildingCells = ({})
        _brokenCells = []
        plates = []
        _sprungCells = ({})
        slits = []
        _clearArrows()
        doors = []
        _doorStates = ({})
        secretRooms = []
        _secretCells = ({})
        _cacheCells = ({})
        _openedSecrets = []
        bonePiles = []
        torches = []
        stains = []
        // A blow held for the last level's enemy does not land in the next,
        // nor does a shot still flying
        _heldBlows = []
        _parriedAt = {}
        for (let id in _shotById) {
            try { if (_shotById[id] && !_shotById[id].destroyed) _shotById[id].vanish() } catch(err) {}
        }
        _shotById = {}
        _shotsBack = {}
        _shooterOf = {}
        for (let id in _ballById) {
            try { if (_ballById[id] && !_ballById[id].destroyed) _ballById[id].vanish() } catch(err) {}
        }
        _ballById = {}
        _ballsDone = {}

        grid = []
        rooms = []
        campProps = []
        campSolids = []
        campLayout = -1
        // The minimap paints what is explored of the grid, and the grid is gone
        exploredCells = []
    }

    // Alone out of a level into the next; into a dungeon the dungeon
    // master sets it first, and the exit stays taken while the panel is up
    function resetDungeon() {
        let next = levelIndex + 1
        if (levelTypeOf(next) !== "dungeon" || !_masterAsks()) {
            _enterLevel(next)
            resetting = false
            return
        }
        let d = _dangerFor(next)
        openMaster({ index: next, pos: d.pos, knights: d.knights, seed: masterSeed,
                     go: (m, pos) => {
                         _enterLevel(next, { pos: pos, next: pos, knights: d.knights, master: m })
                         resetting = false
                     } })
    }

    // --- Village/Camp generation ---
    function generateVillage() {
        if (masterSeed < 0)
            masterSeed = Math.floor(Math.random() * 2147483647)
        let levelSeed = deriveSeed(masterSeed, levelIndex)
        rng = createRng(levelSeed)
        console.log("[Game] Village - Seed:", masterSeed, "Level:", levelIndex)

        // The cave, the tavern and the smithy are cells of the grid: they
        // block the way, the light and the paths like a dungeon's rock
        initializeGrid()
        initExploredCells()
        let camp = carveCamp(levelSeed)
        let b = Balance.camp.building
        let tavern = { gx: camp.mid - b.side - b.width, gy: camp.midRow + b.raised, w: b.width, h: b.height }
        let smithy = { gx: camp.mid + b.side, gy: tavern.gy, w: b.width, h: b.height }
        _buildingCells = ({})
        _carveBuilding(tavern)
        _carveBuilding(smithy)
        for (let y = 0; y < gridHeight; y++)
            for (let x = 0; x < gridWidth; x++)
                if (grid[y][x] === cellRoom || _buildingCells[y * gridWidth + x])
                    exploredCells[y][x] = true

        // Entrance at the bottom, exit at the top: a tunnel each from the
        // edge of the map to the cave's bay
        let entranceX = camp.mid
        let exitX = entranceX
        for (let y = 0; y < gridHeight && grid[y][entranceX] === cellWall; y++) grid[y][entranceX] = cellHallway
        for (let y = gridHeight - 1; y >= 0 && grid[y][exitX] === cellWall; y--) grid[y][exitX] = cellHallway
        entranceGridX = entranceX
        exitGridX = exitX

        // Build walls and floor (cool blue palette)
        let floorObj = floorComponent.createObject(world.room, {
            xWu: 0, yWu: yWuMax, widthWu: xWuMax, heightWu: yWuMax,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            fx: Qt.binding(() => world.fx),
            style: campLook.floor.style,
            grass: campLook.floor.grass,
            moss: campLook.floor.moss,
            crackShare: campLook.floor.crackShare,
            seed: (levelIndex * 0.137) % 1
        })
        floorObj.color = campLook.floor.color
        dungeonObjects.push(floorObj)
        let built = dungeonObjects.length
        createMergedWalls()
        createBoundaryWalls()
        createWallFaces()
        createWallRims()
        _tintBuildings(built)
        _placeOverhangs(camp.seed)
        updateOccluders()
        spawnMotes()

        // The camp's centre in world units: the middle column's west edge,
        // the middle row's south edge
        let cx = camp.mid * cellSize
        let cy = camp.midRow * cellSize

        // Campfire (bottom-center of village)
        let cf = campfireComponent.createObject(world.room, {
            xWu: cx, yWu: cy - 3,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            world: world.physics,
            gameWorld: world
        })
        dungeonObjects.push(cf)
        campfire = cf
        // Its core is solid (issue #178)
        let core = Balance.camp.solid.fire
        _spawnCampSolid(cf.xWu + cf.widthWu / 2 - core, cf.yWu - cf.heightWu / 2 + core,
                        2 * core, 2 * core, "oval", 1, "fire")

        // Tavern (west of the middle), open to the south: x the middle of
        // its floor, y0 its south edge
        let tx = (tavern.gx + tavern.w / 2) * cellSize
        let ty0 = tavern.gy * cellSize
        _lightBuilding(tavern)
        // Innkeeper NPC with routine
        _spawnVillageNpc(tx, ty0 + 5, "#C9A227", "mug", "Innkeeper", [
            { x: tx, y: ty0 + 5, duration: 4, text: "*polishing mugs*" },
            { x: tx, y: ty0 + 3, duration: 3, text: "*sweeping floor*" },
            { x: tx - 1, y: ty0 + 2, duration: 2, text: "*checking supplies*" }
        ], [
            "Welcome, traveler! You look like you've seen better days.",
            "Rest by the campfire — it'll patch you right up.",
            "For the road, a potion or a mana draught. Coin first, mind.",
            "The deeper floors have nastier creatures. Be careful."
        ], "voice/npc_greetings/innkeeper_greeting", [
            { id: "fish" },
            { id: "potion", label: "Health potion", price: Balance.shop.potionPrice },
            { id: "draught", label: "Mana draught (+" + Balance.shop.draughtMana + " mana)",
              price: Balance.shop.draughtPrice }
        ])

        // Smithy (east of the middle), open to the south
        let sx = (smithy.gx + smithy.w / 2) * cellSize
        let sy0 = smithy.gy * cellSize
        _lightBuilding(smithy)
        // Anvil in front of the smithy
        _spawnAnvil(sx, sy0 - 1)
        let anvilAt = Qt.point(sx, sy0 - 1)
        // Blacksmith NPC with routine
        _spawnVillageNpc(sx, sy0 + 3, "#B87333", "hammer", "Blacksmith", [
            { x: sx, y: sy0 - 1, duration: 5, text: "*hammering*", sound: "anvil" },
            { x: sx, y: sy0 + 5, duration: 3, text: "*sorting tools*" },
            { x: sx - 1, y: sy0 + 3, duration: 2, text: "*inspecting blade*" }
        ], [
            "Ah, another one from the depths. Your blade's seen some work.",
            "Sword, shield, harness, blade or boots - one piece of work per visit, and it lasts the descent.",
            "The deeper you've been, the finer I can make it. Bring gold from below.",
            "Cut stones from the veins down there? I'll buy every one."
        ], "voice/npc_greetings/blacksmith_greeting", [{ id: "gems" }].concat(smithLines.map(line => ({ id: line }))))

        // Tree at village edge (dark green static object)
        let tree = wallComponent.createObject(world.room, {
            xWu: cx - 6, yWu: cy - 5,
            widthWu: 1.0, heightWu: 1.0,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            world: world.physics,
            categories: catWall,
            collidesWith: catPlayer,
            color: campLook.tree
        })
        tree.radius = tree.width * 0.5
        dungeonObjects.push(tree)

        // Witch — fortune teller near the tree: she reads the next dungeon
        _spawnVillageNpc(cx - 5, cy - 5, "#7B2D8E", "crystal", "Witch", [
            { x: cx - 6, y: cy - 4.5, duration: 4, text: "*gazing into crystal*" },
            { x: cx - 4, y: cy - 5, duration: 3, text: "*muttering softly*" },
            { x: cx - 5, y: cy - 5.5, duration: 2, text: "*reading the stars*" }
        ], witchReading, "voice/npc_greetings/witch_greeting")
        let spots = [Qt.point(tree.xWu, tree.yWu)]
        _placeCampProps(camp, levelSeed, spots)
        _spawnMoths(_breatheLights(levelSeed, [cf].concat(torches)), cf, torches)
        _placeCat(camp, levelSeed, cf, spots)
        _placeTravellers(camp, levelSeed, cf)
        _routeWalks()
        _seatFreed(levelSeed, cf)
        campSounds.build(cf, dungeonObjects.find(o => o && o.objectName === "npc" && o.npcName === "Blacksmith"),
                         anvilAt, campLook, campProps)

        // Spawn player at entrance
        spawnPlayer(cx, (camp.oy + 2) * cellSize)
        session.spawnRemotePlayers(cx, (camp.oy + 2) * cellSize)

        // Block entrance + exit sensor
        blockEntrance()
        placeExitSensor()

        // Bind controls
        if (player) {
            player.moveX = Qt.binding(() => knightMoveX)
            player.moveY = Qt.binding(() => knightMoveY)
            player.mouseScreenX = Qt.binding(() => mouseInput.mouseX)
            player.mouseScreenY = Qt.binding(() => mouseInput.mouseY)
            player.padAim = Qt.binding(() => knightPad.aiming)
            player.padAimAngle = Qt.binding(() => knightPad.aimAngle)
            player.playerScreenX = Qt.binding(() => playerScreenX)
            player.playerScreenY = Qt.binding(() => playerScreenY)
            gameCamera.target = player
            revealAroundPlayer()
        }

        console.log("[Game] Village generated")
    }

    // The camp's cave in the grid (issue #145): the floor of a box of
    // Balance.camp cells, its edge moved out into bays and in as outcrops
    // and its corners cut off, all from the level's own stream. Returns
    // the box (ox, oy), its middle column and row, and a seed for what is
    // drawn along the edge
    function carveCamp(levelSeed) {
        let c = Balance.camp
        let rand = createRng(levelSeed ^ c.seedSalt)
        let ox = Math.floor((gridWidth - c.width) / 2)
        let oy = gridHeight - c.exitTunnel - c.height
        let mid = Math.floor(ox + c.width / 2)
        let midRow = Math.floor(oy + c.height / 2)
        let pick = (range) => range[0] + Math.floor(rand() * (range[1] - range[0] + 1))
        // A side's edge, per cell along it: how many cells it moves in
        // from its base line (an outcrop) or, below 0, out (a bay). It
        // steps by one or two cells at a time, so it terraces rather than
        // growing fingers of rock or floor one cell wide, and leans back
        // to the base line, so no side stays in or out all along
        let side = (n) => {
            let edge = []
            let inset = pick([-c.bay, c.outcrop])
            while (edge.length < n) {
                let run = pick(c.stretch)
                for (let i = 0; i < run && edge.length < n; i++) edge.push(inset)
                let back = 0.5 + 0.2 * inset
                let step = pick([1, 2]) * (rand() < back ? -1 : 1)
                inset = Math.max(-c.bay, Math.min(c.outcrop, inset + step))
            }
            return edge
        }
        let south = side(c.width), north = side(c.width)
        let west = side(c.height), east = side(c.height)
        // The entrance and the exit open in a bay
        for (let i = -1; i <= 1; i++) {
            south[mid - ox + i] = -c.bay
            north[mid - ox + i] = -c.bay
        }
        // Cut off: south-west, south-east, north-west, north-east
        let corners = [pick(c.corner), pick(c.corner), pick(c.corner), pick(c.corner)]
        for (let y = 0; y < c.height; y++)
            for (let x = 0; x < c.width; x++) {
                let xe = c.width - 1 - x, yn = c.height - 1 - y
                if (y < c.bay + south[x] || yn < c.bay + north[x]
                    || x < c.bay + west[y] || xe < c.bay + east[y])
                    continue
                if (x + y < corners[0] || xe + y < corners[1] || x + yn < corners[2] || xe + yn < corners[3])
                    continue
                grid[oy + y][ox + x] = cellRoom
            }
        // Only what the knights can walk to from the entrance stays floor
        let reached = ({})
        let open = [[mid, oy + 2]]
        reached[(oy + 2) * gridWidth + mid] = true
        while (open.length > 0) {
            let at = open.pop()
            for (let d of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
                let nx = at[0] + d[0], ny = at[1] + d[1], k = ny * gridWidth + nx
                if (nx < 0 || ny < 0 || nx >= gridWidth || ny >= gridHeight || reached[k]
                    || grid[ny][nx] !== cellRoom) continue
                reached[k] = true
                open.push([nx, ny])
            }
        }
        for (let y = oy; y < oy + c.height; y++)
            for (let x = ox; x < ox + c.width; x++)
                if (grid[y][x] === cellRoom && !reached[y * gridWidth + x]) grid[y][x] = cellWall
        return { ox: ox, oy: oy, mid: mid, midRow: midRow, seed: rand() }
    }

    // The cells of the tavern's and the smithy's walls, (gy * gridWidth + gx)
    property var _buildingCells: ({})
    // A building of whole cells at (gx, gy), its south-west cell: walls
    // west, north and east, open to the south
    function _carveBuilding(r) {
        for (let y = r.gy; y < r.gy + r.h; y++)
            for (let x = r.gx; x < r.gx + r.w; x++) {
                if (x !== r.gx && x !== r.gx + r.w - 1 && y !== r.gy + r.h - 1) continue
                grid[y][x] = cellWall
                _buildingCells[y * gridWidth + x] = true
            }
    }
    // The walls and faces made since dungeonObjects held `from` that stand
    // on a building's cells take its timber colours
    function _tintBuildings(from) {
        let c = campLook
        for (let i = from; i < dungeonObjects.length; i++) {
            let o = dungeonObjects[i]
            let face = o.shadowWu !== undefined
            if (!face && o.categories === undefined) continue
            // A wall's yWu is its top edge, a face's the top of the face
            let gy = face ? Math.floor(o.yWu / cellSize) : Math.round(o.yWu / cellSize) - 1
            let gx = Math.round(o.xWu / cellSize)
            if (!_buildingCells[gy * gridWidth + gx]) continue
            o.color = face ? c.buildingFace : c.buildingWall
        }
    }
    // The camp's lights breathe, the campfire and the lanterns, each on its
    // own breath from the level's seed ^ Balance.camp.lightSalt (issue
    // #149). A breath is a whole share of the lights' 1000 s round of
    // time, so it never jumps when the round starts over. Returns the
    // stream, for what else hangs on the lights
    function _breatheLights(levelSeed, lights) {
        let b = Balance.camp.breath
        let rand = createRng(levelSeed ^ Balance.camp.lightSalt)
        for (let l of lights) {
            let seconds = b.seconds[0] + rand() * (b.seconds[1] - b.seconds[0])
            l.breath = b.depth
            l.breathSeconds = 1000 / Math.round(1000 / seconds)
            l.breathPhase = rand() * 2 * Math.PI
        }
        return rand
    }
    // Moths circle the campfire and the lanterns (issue #149), all of them
    // in one item; how many at each light and their colour are the look's
    Component { id: mothsComponent; Moths {} }
    function _spawnMoths(rand, fire, lanterns) {
        let m = Balance.camp.moths, look = campLook.moths
        let col = Qt.color(look.color)
        // Where the lights shine from (their Light2d offsets): the middle
        // of the fire's body, half a wu in front of a lantern's wall
        let lights = [{ x: fire.xWu + fire.widthWu / 2, y: fire.yWu - fire.heightWu / 2,
                        orbit: m.fire.orbit, count: look.fire }]
        for (let t of lanterns)
            lights.push({ x: t.xWu, y: t.yWu - 0.5, orbit: m.lantern.orbit, count: look.lantern })
        dungeonObjects.push(mothsComponent.createObject(glowParent(), {
            mothLights: lights,
            seed: Math.floor(rand() * 1000),
            color: Qt.rgba(col.r, col.g, col.b, look.alpha),
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            visible: Qt.binding(() => world.fx)
        }))
    }
    // The cave cat (issue #150): in Balance.camp.cat.share of the camps,
    // curled on a ring round the campfire, out of the warmth where the
    // knights sit, on the floor and clear of the way to the stairs, the
    // people's spots (the routines' and the tree, as _placeCampProps
    // leaves them) and the props. Its own stream, the level's seed ^
    // Balance.camp.catSalt, so every screen of a session sees the same cat
    // or none. campCat is it, or null
    Component { id: caveCatComponent; CaveCat {} }
    property var campCat: null
    function _placeCat(camp, levelSeed, fire, spots) {
        let c = Balance.camp, n = c.cat
        let rand = createRng(levelSeed ^ c.catSalt)
        campCat = null
        if (rand() >= n.share) return
        let r = n.ring[0] + rand() * (n.ring[1] - n.ring[0])
        let start = rand() * 2 * Math.PI
        let fx = fire.xWu + fire.widthWu / 2, fy = fire.yWu - fire.heightWu / 2
        let cx = camp.mid * cellSize, half = n.size / 2
        let fits = []
        for (let i = 0; i < n.angles; i++) {
            let a = start + i * 2 * Math.PI / n.angles
            let x = fx + r * Math.cos(a), y = fy + r * Math.sin(a)
            if (x + half > cx - c.clearOfPath && x - half < cx + c.clearOfPath) continue
            if (spots.some(s => Math.hypot(s.x - x, s.y - y) < c.clearOfPeople)) continue
            if (campProps.some(p => Math.hypot(Math.max(0, Math.abs(p.x - x) - p.w / 2),
                                               Math.max(0, Math.abs(p.y - y) - p.h / 2)) < half + n.clearOfProps)) continue
            let floor = true
            for (let gy = Math.floor((y - half) / cellSize); gy <= Math.floor((y + half) / cellSize); gy++)
                for (let gx = Math.floor((x - half) / cellSize); gx <= Math.floor((x + half) / cellSize); gx++)
                    if (!grid[gy] || grid[gy][gx] !== cellRoom || _buildingCells[gy * gridWidth + gx]) floor = false
            if (floor) fits.push(Qt.point(x, y))
        }
        let at = fits[Math.floor(rand() * fits.length)]
        let seed = rand()
        if (!at) return
        campCat = caveCatComponent.createObject(world.room, {
            xWu: at.x, yWu: at.y, seed: seed,
            gameWorld: world,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit)
        })
        dungeonObjects.push(campCat)
    }
    // Travellers rest at the camp (issue #151): Balance.camp.travellers
    // other adventurers, each sitting at the fire and wandering to one of
    // the look's props and back, two now and then exchanging a pair of
    // lines, one of them followed by a dog. All of it - who comes, where
    // each sits and wanders, what each says - draws from its own stream,
    // the level's seed ^ Balance.camp.travellerSalt, so every screen of a
    // session sees the same. A traveller is an Npc named "traveller", not
    // "npc": the benches that look for the innkeeper, the smith and the
    // witch never find one. It sells nothing, and the knights walk
    // through it
    Component { id: travellerComponent; Npc { objectName: "traveller"; solid: false } }
    Component { id: campDogComponent; CampDog {} }
    Component { id: campTalkComponent; CampTalk {} }
    property var campTravellers: []
    property var campDog: null
    property var campTalk: null
    function _placeTravellers(camp, levelSeed, fire) {
        let c = Balance.camp, n = c.travellers
        let rand = createRng(levelSeed ^ c.travellerSalt)
        campTravellers = []
        campDog = null
        campTalk = null
        let pick = (range) => range[0] + rand() * (range[1] - range[0])
        let half = 0.4
        let onFloor = (x, y) => _campFloorAt(x, y, half)
        let count = n.count[0] + Math.floor(rand() * (n.count[1] - n.count[0] + 1))
        // The seats: on a ring round the fire, on the floor, off the cat
        let fx = fire.xWu + fire.widthWu / 2, fy = fire.yWu - fire.heightWu / 2
        let r = pick(n.ring), start = rand() * 2 * Math.PI
        let seats = []
        for (let i = 0; i < n.angles; i++) {
            let a = start + i * 2 * Math.PI / n.angles
            let x = fx + r * Math.cos(a), y = fy + r * Math.sin(a)
            if (!onFloor(x, y)) continue
            if (campCat && Math.hypot(campCat.xWu - x, campCat.yWu - y) < campCat.sizeWu / 2 + half + 0.3) continue
            seats.push(Qt.point(x, y))
        }
        // The props they wander to, by the look
        let goals = n.props[campLook.name] || []
        let wanders = campProps.filter(p => goals.some(g => g.kind === p.kind))
        let cx = camp.mid * cellSize, cy = camp.midRow * cellSize
        let kinds = n.kinds.slice()
        let spread = Math.max(1, Math.floor(seats.length / count))
        for (let i = 0; i < count && i < seats.length; i++) {
            let kind = kinds.splice(Math.floor(rand() * kinds.length), 1)[0]
            let seat = seats[i * spread]
            // Its walk: off the prop's edge toward the camp's middle, each
            // apart wu aside of the one before, so they stand side by side
            let spot = null, text = n.seatText
            let p = wanders.length > 0 ? wanders[Math.floor(rand() * wanders.length)] : null
            let aside = (i - (count - 1) / 2) * n.apart + (rand() - 0.5) * 0.4
            if (p) {
                let dx = cx - p.x, dy = cy - p.y, d = Math.hypot(dx, dy) || 1
                let ux = dx / d, uy = dy / d
                let t = Math.min(Math.abs(ux) > 1e-6 ? (p.w / 2 + n.off) / Math.abs(ux) : Infinity,
                                 Math.abs(uy) > 1e-6 ? (p.h / 2 + n.off) / Math.abs(uy) : Infinity)
                let x = p.x + ux * t - uy * aside, y = p.y + uy * t + ux * aside
                if (onFloor(x, y)) {
                    spot = Qt.point(x, y)
                    text = goals.find(g => g.kind === p.kind).text
                }
            }
            if (!spot) spot = seats[(i * spread + Math.floor(seats.length / 2)) % seats.length]
            let rest = pick(n.rest), wander = pick(n.wander)
            let heard = n.hearsay.slice(), lines = []
            for (let k = 0; k < n.hearsayLines && heard.length > 0; k++)
                lines.push(heard.splice(Math.floor(rand() * heard.length), 1)[0])
            // An Npc's xWu, yWu is its top-left corner; seats are centres
            let at = (q) => ({ x: q.x - half, y: q.y + half })
            let t = travellerComponent.createObject(world.room, {
                xWu: at(seat).x, yWu: at(seat).y,
                pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
                world: world.physics,
                gameWorld: world,
                interactionCategories: catWall,
                interactionCollidesWith: catPlayer,
                npcColor: kind.color,
                iconType: kind.icon,
                shape: kind.shape,
                npcName: kind.name,
                walkSpeed: n.walk,
                routine: [ Object.assign(at(seat), { duration: rest, text: n.seatText }),
                           Object.assign(at(spot), { duration: wander, text: text }) ],
                dialogueLines: lines
            })
            dungeonObjects.push(t)
            campTravellers.push(t)
        }
        if (campTravellers.length === 0) return
        // The dog, beside the traveller it follows
        let leader = campTravellers[Math.floor(rand() * campTravellers.length)]
        let dogSeed = rand()
        campDog = campDogComponent.createObject(world.room, {
            leader: leader, seed: dogSeed,
            xWu: leader.xWu + half + (dogSeed < 0.5 ? 1 : -1) * n.dog.follow, yWu: leader.yWu - half - 0.25,
            gameWorld: world,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit)
        })
        dungeonObjects.push(campDog)
        // The talk: every exchange once in an order of the stream, each
        // between two of them
        let order = n.exchanges.map((e, i) => i)
        let plan = [], waits = []
        while (order.length > 0) {
            let e = n.exchanges[order.splice(Math.floor(rand() * order.length), 1)[0]]
            let a = Math.floor(rand() * campTravellers.length)
            let b = campTravellers.length > 1
                ? (a + 1 + Math.floor(rand() * (campTravellers.length - 1))) % campTravellers.length : a
            plan.push({ a: a, b: b, lines: e })
            waits.push(pick(n.every))
        }
        campTalk = campTalkComponent.createObject(world.room, {
            travellers: campTravellers, plan: plan, first: pick(n.first), waits: waits
        })
        dungeonObjects.push(campTalk)
    }
    // The villagers and the travellers walk round what the knights cannot
    // walk over (issue #178): each leg of a routine that would cross a
    // camp solid gets the points it passes through on its way (via)
    function _routeWalks() {
        let walkers = dungeonObjects.filter(o => o && (o.objectName === "npc" || o.objectName === "traveller"))
        for (let w of walkers) {
            let r = w.routine
            if (r.length < 2) continue
            // An Npc's x, y is its top-left corner, the legs run between
            // the middles
            let mid = (q) => Qt.point(q.x + w.widthWu / 2, q.y - w.heightWu / 2)
            let routed = r.map((step, i) => {
                let from = mid(r[(i + r.length - 1) % r.length])
                let via = _detour(from, mid(step), 0)
                return via.length === 0 ? step : Object.assign({}, step, {
                    via: via.map(v => ({ x: v.x - w.widthWu / 2, y: v.y + w.heightWu / 2 })) })
            })
            if (routed.some(step => step.via)) w.routine = routed
        }
    }
    // The points a walker passes through from a to b (middles, wu) to keep
    // Balance.camp.solid.clear wu off every camp solid: none for a clear
    // leg, else one beside the first solid in the way, on the side the leg
    // passes it, and the same for the legs to it and from it
    function _detour(a, b, depth) {
        let m = Balance.camp.solid.clear
        let ring = (sb, x, y) => sb.holds(x, y) || [0, 1, 2, 3, 4, 5, 6, 7].some(j =>
            sb.holds(x + m * Math.cos(j * Math.PI / 4), y + m * Math.sin(j * Math.PI / 4)))
        let d = Math.hypot(b.x - a.x, b.y - a.y), n = Math.max(1, Math.ceil(d / 0.1))
        let hit = null
        for (let k = 0; k <= n && !hit; k++) {
            let x = a.x + (b.x - a.x) * k / n, y = a.y + (b.y - a.y) * k / n
            hit = campSolids.find(sb => ring(sb, x, y)) || null
        }
        if (!hit || depth >= 3 || d < 1e-6) return []
        let cx = hit.xWu + hit.widthWu / 2, cy = hit.yWu - hit.heightWu / 2
        let ha = hit.widthWu / 2 * hit.fill + m, hb = hit.heightWu / 2 * hit.fill + m
        // Across the leg, toward the side of it away from the solid
        let ux = -(b.y - a.y) / d, uy = (b.x - a.x) / d
        if ((cx - a.x) * ux + (cy - a.y) * uy > 0) { ux = -ux; uy = -uy }
        for (let side of [1, -1]) {
            let vx = side * ux, vy = side * uy
            let reach = hit.shape === "box" ? ha * Math.abs(vx) + hb * Math.abs(vy)
                                            : 1 / Math.hypot(vx / ha, vy / hb)
            let v = Qt.point(cx + vx * reach * 1.3, cy + vy * reach * 1.3)
            if (!_campFloorAt(v.x, v.y, 0.4) || campSolids.some(sb => ring(sb, v.x, v.y))) continue
            return _detour(a, v, depth + 1).concat([v], _detour(v, b, depth + 1))
        }
        return []
    }
    // Whether a square half wu to each side of (x, y) lies whole on the
    // camp's floor, off its buildings
    function _campFloorAt(x, y, half) {
        for (let gy = Math.floor((y - half) / cellSize); gy <= Math.floor((y + half) / cellSize); gy++)
            for (let gx = Math.floor((x - half) / cellSize); gx <= Math.floor((x + half) / cellSize); gx++)
                if (!grid[gy] || grid[gy][gx] !== cellRoom || _buildingCells[gy * gridWidth + gx]) return false
        return true
    }
    // The travellers freed in the dungeon just before this camp and the
    // specials with the camps sit by the fire (CampFreed, issue #159,
    // #177), clear of the camp's travellers
    // and its cat, from their own stream of the level's seed
    CampFreed {
        id: campFreed
        figure: deepTravellerComponent
        room: world.room
        link: session
        store: records
        knight: world.player
        extra: props => ({ glowParent: glowParent(), pixelPerUnit: Qt.binding(() => world.pixelPerUnit) })
    }
    readonly property var freedCamp: campFreed
    function _seatFreed(levelSeed, fire) {
        let avoid = campTravellers.map(t => ({ x: t.xWu + 0.4, y: t.yWu - 0.4 }))
        if (campCat) avoid.push({ x: campCat.xWu, y: campCat.yWu })
        for (let f of campFreed.seat(fire, createRng(levelSeed ^ Balance.deep.camp.salt),
                                     (x, y) => _campFloorAt(x, y, 0.4), avoid,
                                     levelIndexOf(depth, "dungeon")))
            dungeonObjects.push(f)
    }

    // Lanterns flanking a building's open front
    function _lightBuilding(r) {
        let y0 = r.gy * cellSize + 0.35
        placeTorch((r.gx + 0.5) * cellSize, y0, campLook.lantern)
        placeTorch((r.gx + r.w - 0.5) * cellSize, y0, campLook.lantern)
    }
    // The rock overhanging the cave's north-facing edges, one piece per
    // run of face, as the faces are; the buildings have none
    Component { id: overhangComponent; CaveOverhang {} }
    function _placeOverhangs(seed) {
        let o = Balance.camp.overhang
        let isEdge = (gx, gy) => grid[gy][gx] === cellWall && grid[gy - 1][gx] !== cellWall
                                 && !_buildingCells[gy * gridWidth + gx]
        for (let gy = 1; gy < gridHeight; gy++) {
            let gx = 0
            while (gx < gridWidth) {
                if (!isEdge(gx, gy)) { gx++; continue }
                let startX = gx
                while (gx < gridWidth && isEdge(gx, gy)) gx++
                dungeonObjects.push(overhangComponent.createObject(world.room, {
                    xWu: startX * cellSize, yWu: gy * cellSize + wallFaceWu,
                    widthWu: (gx - startX) * cellSize, faceWu: wallFaceWu,
                    lipWu: o.lip, stalactiteWu: o.stalactite, toothWu: o.tooth, shadowWu: o.shadow,
                    seed: seed * 1000,
                    baseColor: campLook.rock,
                    pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
                    visible: Qt.binding(() => world.fx)
                }))
            }
        }
    }

    // The camp's props (issue #146): one of its look's layouts, picked
    // from the level's own stream (seed ^ Balance.camp.propSalt), so every
    // screen of a session lays out the same. A prop is left out unless it
    // lies whole on the cave's floor - in its place, else moved in or to
    // the camp's other side onto no other prop - clear of the way to the stairs, the
    // campfire, the buildings' fronts, and the people and where they walk
    // and the spots (points in wu) given. campProps holds what was laid:
    // { kind, x, y, w, h } in world units, the prop's centre. A prop of
    // a solid kind (Balance.camp.solid) gets its CampSolid, which the
    // knights bump into
    Component { id: campPropComponent; CampProp {} }
    Component { id: campSolidComponent; CampSolid {} }
    property var campProps: []
    property var campLayout: -1
    property real campClock: 0
    NumberAnimation on campClock {
        from: 0; to: 3600; duration: 3600000
        loops: Animation.Infinite
        running: campStyled && world.fx
    }
    function _placeCampProps(camp, levelSeed, spots) {
        let c = Balance.camp, look = campLook
        // The innkeeper, the smith and the witch, and every spot of their
        // routines
        for (let o of dungeonObjects)
            if (o && o.objectName === "npc") {
                spots.push(Qt.point(o.xWu, o.yWu))
                for (let r of o.routine) spots.push(Qt.point(r.x, r.y))
            }
        let rand = createRng(levelSeed ^ c.propSalt)
        campLayout = Math.floor(rand() * look.layouts.length)
        campProps = []
        let cx = camp.mid * cellSize, cy = camp.midRow * cellSize
        let fire = dungeonObjects.find(o => o && o.healRadius !== undefined)
        let b = c.building
        let fronts = [camp.mid - b.side - b.width, camp.mid + b.side].map(gx => ({
            x0: gx * cellSize, x1: (gx + b.width) * cellSize,
            y: (camp.midRow + b.raised) * cellSize }))
        for (let p of look.layouts[campLayout]) {
            let seed = rand()
            // Where the cave's edge cuts its place, the prop steps in
            // toward the middle, wu by wu up to c.propShift, then tries the
            // same on the other side of the camp; moved, it lands on no
            // other prop
            let tries = []
            for (let side of [1, -1])
                for (let k = 0; k <= c.propShift; k++) tries.push(side * (p.x - Math.sign(p.x) * k))
            let px = tries.find(x => _propFits(cx + x - p.w / 2, cy + p.y - p.h / 2, cx + x + p.w / 2,
                                               cy + p.y + p.h / 2, cx, fire, fronts, spots)
                                     && (x === p.x || !campProps.some(q => Math.abs(q.x - cx - x) < (q.w + p.w) / 2
                                                                      && Math.abs(q.y - cy - p.y) < (q.h + p.h) / 2)))
            if (px === undefined) continue
            let x0 = cx + px - p.w / 2, y1 = cy + p.y + p.h / 2
            let glows = ["mushrooms", "cracks", "coals"].indexOf(p.kind) >= 0
            let o = campPropComponent.createObject(glows ? glowParent() : world.room, {
                xWu: x0, yWu: y1, widthWu: p.w, heightWu: p.h,
                propKind: p.kind, seed: seed,
                time: Qt.binding(() => campClock),
                pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
                visible: Qt.binding(() => world.fx)
            })
            dungeonObjects.push(o)
            campProps.push({ kind: p.kind, x: cx + px, y: cy + p.y, w: p.w, h: p.h })
            let solid = c.solid.kinds[p.kind]
            if (solid) _spawnCampSolid(x0, y1, p.w, p.h, solid.shape, solid.fill, p.kind)
        }
    }
    // What the knights bump into in the camp (CampSolid): north-west
    // corner (x, y), w x h wu, its shape at fill of that, standing for
    // kind (a prop's or "fire"). campSolids holds them
    property var campSolids: []
    function _spawnCampSolid(x, y, w, h, shape, fill, kind) {
        let o = campSolidComponent.createObject(world.room, {
            xWu: x, yWu: y, widthWu: w, heightWu: h,
            shape: shape, fill: fill, kind: kind,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            world: world.physics,
            categories: catWall,
            collidesWith: catPlayer
        })
        dungeonObjects.push(o)
        campSolids.push(o)
    }
    function _propFits(x0, y0, x1, y1, cx, fire, fronts, spots) {
        let c = Balance.camp
        // How far the rectangle is from a point
        let off = (px, py) => Math.hypot(px - Math.max(x0, Math.min(px, x1)), py - Math.max(y0, Math.min(py, y1)))
        if (x1 > cx - c.clearOfPath && x0 < cx + c.clearOfPath) return false
        if (off(fire.xWu, fire.yWu) < c.clearOfFire) return false
        for (let f of fronts)
            if (x1 > f.x0 && x0 < f.x1 && y1 > f.y - c.clearOfFront && y0 < f.y) return false
        for (let s of spots)
            if (off(s.x, s.y) < c.clearOfPeople) return false
        for (let gy = Math.floor(y0 / cellSize); gy <= Math.floor((y1 - 0.001) / cellSize); gy++)
            for (let gx = Math.floor(x0 / cellSize); gx <= Math.floor((x1 - 0.001) / cellSize); gx++)
                if (!grid[gy] || grid[gy][gx] !== cellRoom || _buildingCells[gy * gridWidth + gx]) return false
        return true
    }

    // dialogue: its lines, or a function making them when it is talked to
    function _spawnVillageNpc(wx, wy, color, iconType, name, routine, dialogue, greeting, wares) {
        let npc = npcComponent.createObject(world.room, {
            xWu: wx, yWu: wy,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            world: world.physics,
            gameWorld: world,
            categories: catWall,
            collidesWith: catPlayer,
            interactionCategories: catWall,
            interactionCollidesWith: catPlayer,
            npcColor: color,
            iconType: iconType,
            npcName: name || "",
            routine: routine || [],
            dialogueLines: typeof dialogue === "function" ? [] : dialogue || [],
            speak: typeof dialogue === "function" ? dialogue : null,
            greetingSound: greeting || "",
            wares: wares || []
        })
        dungeonObjects.push(npc)
    }

    function _spawnAnvil(wx, wy) {
        let anvil = wallComponent.createObject(world.room, {
            xWu: wx, yWu: wy,
            widthWu: 0.6, heightWu: 0.4,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            world: world.physics,
            categories: catWall,
            collidesWith: catPlayer,
            color: "#333344"
        })
        dungeonObjects.push(anvil)
    }

    // --- Veins (issue #155) ---
    // A vein of gems on a wall cell's face (Vein.qml, Balance.deep): its
    // gem's shape and colour by the depth, its strikes from the level's
    // seed and its cell, a stream of its own. The mouse aiming at one in
    // reach starts the dig (issue #169): the knight's sword turns into the
    // pickaxe, and a ring closes on the vein every ringTime seconds of
    // physics steps, so a pause or a hit stop holds it. The left button
    // strikes then instead of swinging: within window of a close clean,
    // once a close, any other press chips; the last of its strikes splits the stone
    // and the gem pops out, the bigger the more of them were clean, spins
    // once and drifts to the knight. Each node digs with its own knight;
    // a dungeon's veins are its features (issue #156, below), the dojo's
    // deep scenario has one (enterDeepRoom)
    Component { id: veinComponent; Vein {} }
    // The gem won (issue #169): it rises off the face spinning once, flies
    // up above the knight and holds there a moment, bigger and lit, then
    // drops into the knight's pouch (landed) and is gone. A clean cut,
    // every strike clean, holds in a white ring with a star turning on it
    // and says CLEAN CUT; a chipped one shows its notches, sheds grey
    // flakes and says CHIPPED
    Component {
        id: gemWonComponent
        Item {
            id: won
            objectName: "wonGem"
            property real pixelPerUnit: 1
            property real xWu: 0
            property real yWu: 0
            property real sizeWu: 0.5
            property string shape: "tetrahedron"
            property color color: "#F2B33D"
            property var knight: null
            property bool clean: false
            property int notches: 0
            // "rise", "fly", "hold" or "drop"
            property string phase: "rise"
            property real rise: 0
            property real spin: 0
            property real fly: 0
            property real grow: 0
            property real shine: 0
            property real drop: 0
            signal landed()
            readonly property var cfg: Balance.deep
            readonly property real kx: knight ? knight.xWu + knight.widthWu / 2 : xWu
            readonly property real ky: knight ? knight.yWu - knight.heightWu / 2 : yWu
            readonly property real upWu: yWu + 0.6 * rise
            readonly property real holdY: ky + cfg.wonAbove
            readonly property real atX: xWu + (kx - xWu) * fly
            readonly property real atY: upWu + (holdY - upWu) * fly + (ky - holdY) * drop
            width: sizeWu * pixelPerUnit
            height: width
            x: atX * pixelPerUnit - width / 2
            y: (parent ? parent.height : 0) - atY * pixelPerUnit - height / 2
            z: 6
            // Held at least wonMin wu across, so a small chipped gem shows
            // its notches too
            readonly property real held: Math.max(cfg.wonScale, cfg.wonMin / Math.max(0.01, sizeWu))
            scale: (1 + (held - 1) * grow) * (1 - 0.75 * drop)
            opacity: 1 - drop * drop
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 2.4
                height: width
                radius: width / 2
                color: won.color
                opacity: 0.12 + (won.clean ? 0.3 : 0.12) * won.grow
            }
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 1.7
                height: width
                radius: width / 2
                color: "transparent"
                border.color: "#FFFFFF"
                border.width: Math.max(1, parent.width * 0.06)
                visible: won.clean
                opacity: 0.8 * won.grow
            }
            Repeater {
                model: won.clean ? [0, 90] : []
                Rectangle {
                    required property real modelData
                    anchors.centerIn: parent
                    width: won.width * 2.1
                    height: Math.max(1.5, won.width * 0.07)
                    radius: height / 2
                    rotation: modelData + 45 + 90 * won.shine
                    color: Qt.lighter(won.color, 1.8)
                    opacity: won.grow * (0.5 + 0.5 * Math.sin(Math.PI * won.shine))
                }
            }
            Gem {
                anchors.fill: parent
                shape: won.shape
                color: won.color
                notches: won.notches
                light: won.clean ? 1 : 0.8
                rotation: 360 * won.spin
            }
            Repeater {
                model: won.clean ? 0 : 2 + 2 * won.notches
                Rectangle {
                    required property int index
                    readonly property real k: (index * 0.618) % 1
                    width: Math.max(1.5, won.width * 0.1)
                    height: width
                    rotation: 45 + 70 * index
                    color: "#8C8A86"
                    x: won.width * (0.15 + 0.7 * k) - width / 2
                    y: won.height * (0.55 + (1.2 + 0.6 * k) * ((won.shine + k * 0.5) % 1))
                    opacity: won.phase === "hold" ? 1 - ((won.shine + k * 0.5) % 1) : 0
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.top
                anchors.bottomMargin: parent.height * 0.4
                scale: 1 / Math.max(0.01, won.scale)
                text: won.clean ? "CLEAN CUT" : "CHIPPED"
                color: won.clean ? Qt.lighter(won.color, 1.5) : "#A8A49C"
                style: Text.Outline
                styleColor: "#000000"
                font.pixelSize: 13
                font.bold: true
                font.letterSpacing: 1
                opacity: won.grow * (1 - won.drop)
            }
            property bool _landed: false
            function _land() {
                if (_landed) return
                _landed = true
                landed()
            }
            Component.onDestruction: _land()
            SequentialAnimation {
                running: true
                ParallelAnimation {
                    NumberAnimation { target: won; property: "rise"; to: 1; duration: won.cfg.wonRise * 1000; easing.type: Easing.OutCubic }
                    NumberAnimation { target: won; property: "spin"; to: 1; duration: won.cfg.wonRise * 1000; easing.type: Easing.InOutQuad }
                }
                ScriptAction { script: won.phase = "fly" }
                ParallelAnimation {
                    NumberAnimation { target: won; property: "fly"; to: 1; duration: won.cfg.wonFly * 1000; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: won; property: "grow"; to: 1; duration: won.cfg.wonFly * 1000; easing.type: Easing.OutBack }
                }
                ScriptAction { script: won.phase = "hold" }
                NumberAnimation { target: won; property: "shine"; to: 1; duration: won.cfg.wonHold * 1000 }
                ScriptAction { script: won.phase = "drop" }
                NumberAnimation { target: won; property: "drop"; to: 1; duration: won.cfg.wonDrop * 1000; easing.type: Easing.InQuad }
                ScriptAction { script: { won._land(); won.destroy() } }
            }
        }
    }
    // A gem lost: grey as the stone, it rises a little off the face, shakes,
    // and crumbles into grey shards with the crumble, LOST over it
    Component {
        id: gemLostComponent
        Item {
            id: lost
            objectName: "lostGem"
            property real pixelPerUnit: 1
            property real xWu: 0
            property real yWu: 0
            property real sizeWu: 0.5
            property string shape: "tetrahedron"
            property real rise: 0
            property real shake: 0
            width: sizeWu * pixelPerUnit
            height: width
            x: xWu * pixelPerUnit - width / 2 + Math.sin(shake * Math.PI * 10) * width * 0.08
            y: (parent ? parent.height : 0) - (yWu + 0.5 * rise) * pixelPerUnit - height / 2
            z: 6
            Gem {
                anchors.fill: parent
                shape: lost.shape
                color: "#77736C"
                notches: 2
                light: 0.8
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.top
                anchors.bottomMargin: 4
                text: "LOST"
                color: "#A8A49C"
                style: Text.Outline
                styleColor: "#000000"
                font.pixelSize: 13
                font.bold: true
                font.letterSpacing: 1
            }
            SequentialAnimation {
                running: true
                NumberAnimation { target: lost; property: "rise"; to: 1; duration: 300; easing.type: Easing.OutCubic }
                NumberAnimation { target: lost; property: "shake"; to: 1; duration: 350 }
                ScriptAction { script: { world._gemCrumbled(lost.xWu, lost.yWu + 0.5); lost.destroy() } }
            }
        }
    }
    property var veins: []
    // The dig under way, null when there is none: {vein, t, used, endAt},
    // vein the vein dug; t its seconds of physics steps, used the last
    // close a clean strike took (counted from 1), endAt the t it ends at
    // once the stone split
    property var dig: null
    // The last strike, {clean, t, off, struck}, off its seconds from the
    // nearest close, and the last gem cut, {shape, color, sizeWu, clean,
    // chips, strikes}, for the benches
    property var lastStrike: null
    property var lastGem: null
    // The gems won on their way to the pouch (gemWonComponent), and their
    // shapes, which the HUD counts once they landed
    property var wonGems: []
    property var _gemsFlying: []
    // The veins this node's knight split, by cell, until the gem is won:
    // what the gem won shows ({shape, color, sizeWu, clean, chips, x, y})
    property var _cutsAsked: ({})
    // The dojo's deep room is up
    property bool deepRoomActive: false

    // The gem at depth d: the last of Balance.deep.shapes from at most d
    function gemOf(d) {
        let out = Balance.deep.shapes[0]
        for (let g of Balance.deep.shapes) if (g.from <= d) out = g
        return out
    }
    // The strikes the vein on cell "gx,gy" takes, from the level's seed and
    // the cell alone
    function veinStrikes(cell) {
        let c = cell.split(",").map(Number)
        let rand = createRng(levelSeedNow() ^ 0x7665696e ^ (c[1] * gridWidth + c[0]))
        let r = Balance.deep.strikes
        return r[0] + Math.floor(rand() * (r[1] - r[0] + 1))
    }
    // A gem's size in wu, by the share of its strikes that were clean
    function gemSize(clean, strikes) {
        let g = Balance.deep.gemSize
        return g[0] + (g[1] - g[0]) * Math.max(0, Math.min(1, clean / Math.max(1, strikes)))
    }
    // The wall face round each vein's cell ("gx,gy") is rough rock, a
    // miners' face (issue #169): rockCells cells to each side of it as far
    // as the face runs, merged where they meet, ragged over rockRagged wu
    // at an end where the bricks go on. Laid over the bricks before the
    // torches, which stand on it
    property var rockFaces: []
    function _isFace(gx, gy) {
        return gx >= 0 && gx < gridWidth && gy >= 1 && gy < gridHeight
               && grid[gy][gx] === cellWall && grid[gy - 1][gx] !== cellWall
    }
    function placeRockFaces(cells) {
        let cfg = Balance.deep, rows = {}
        for (let cell of cells) {
            let c = cell.split(",").map(Number)
            if (!_isFace(c[0], c[1])) continue
            let row = rows[c[1]] = rows[c[1]] || {}
            row[c[0]] = true
            for (let dir of [-1, 1])
                for (let k = 1; k <= cfg.rockCells && _isFace(c[0] + dir * k, c[1]); k++)
                    row[c[0] + dir * k] = true
        }
        for (let gy in rows) {
            let xs = Object.keys(rows[gy]).map(Number).sort((a, b) => a - b)
            let y = Number(gy)
            for (let i = 0; i < xs.length; ) {
                let from = xs[i]
                while (i + 1 < xs.length && xs[i + 1] === xs[i] + 1) i++
                let to = xs[i] + 1
                i++
                let left = _isFace(from - 1, y) ? cfg.rockRagged : 0
                let right = _isFace(to, y) ? cfg.rockRagged : 0
                let f = wallFaceComponent.createObject(world.room, {
                    xWu: from * cellSize - left, yWu: y * cellSize + wallFaceWu,
                    widthWu: (to - from) * cellSize + left + right, heightWu: wallFaceWu,
                    color: cfg.rockColor, faceStyle: "rock", raggedLeft: left, raggedRight: right,
                    shadow: false, objectName: "rockFace",
                    pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
                    visible: Qt.binding(() => world.fx)
                })
                if (!f) continue
                rockFaces.push(f)
                dungeonObjects.push(f)
            }
        }
    }
    // A vein on the wall cell (gx, gy), whose face looks onto the floor
    // south of it
    function placeVein(gx, gy) {
        let g = gemOf(dangerDepth)
        let cell = gx + "," + gy
        let v = veinComponent.createObject(world.room, {
            cxWu: (gx + 0.5) * cellSize, cyWu: (gy + 0.5) * cellSize, sizeWu: cellSize,
            faceWu: wallFaceWu, cell: cell, shape: g.shape, gemColor: g.color, selfLit: g.selfLit === true,
            strikes: veinStrikes(cell), seed: createRng(gx * 7349 + gy * 3571)(),
            glowParent: glowParent(), pixelPerUnit: Qt.binding(() => world.pixelPerUnit)
        })
        if (!v) return null
        veins.push(v)
        dungeonObjects.push(v)
        return v
    }
    function _knightCentre() {
        return { x: player.xWu + player.widthWu / 2, y: player.yWu - player.heightWu / 2 }
    }
    // Whether knight p is free to dig: no shield up or wanted (also one
    // out of mana), no swing, no charge and no dash
    function _canDig(p) {
        return !p.isBlocking && !p.shieldWanted && !p.isAttacking && !p.isCharging && !p.isDashing
    }
    // Where the mouse aims, in wu: the point under it in the world, a
    // pad's aim (padAimWu) or a bench's aimOverride ({x, y})
    property var aimOverride: null
    function aimWu() {
        if (aimOverride) return aimOverride
        if (knightPad.aiming && player) return padAimWu()
        let p = mouseInput.mapToItem(world.room, mouseInput.mouseX, mouseInput.mouseY)
        return { x: p.x / world.pixelPerUnit, y: (world.room.height - p.y) / world.pixelPerUnit }
    }
    // A pad aims a direction, not a point: the first whole vein or pond
    // water on the knight's facing within padAimReach wu, else the point
    // that far out
    readonly property real padAimReach: Balance.fishing.castMax
    function padAimWu() {
        let c = _knightCentre(), r = player.facingAngle * Math.PI / 180
        let ponds = fishing.ponds()
        for (let d = 0.25; d <= padAimReach; d += 0.25) {
            let x = c.x + Math.cos(r) * d, y = c.y + Math.sin(r) * d
            for (let v of veins)
                if (!v.split && Math.abs(x - v.cxWu) <= v.sizeWu / 2 && Math.abs(y - v.cyWu) <= v.sizeWu / 2)
                    return { x: v.cxWu, y: v.cyWu }
            for (let p of ponds)
                if (fishing.inside(p, x, y, 0.92)) return { x: x, y: y }
        }
        return { x: c.x + Math.cos(r) * padAimReach, y: c.y + Math.sin(r) * padAimReach }
    }
    // Whether the aim is on v's cell or within pad wu of it
    function _aimOn(v, pad) {
        let a = aimWu()
        return Math.abs(a.x - v.cxWu) <= v.sizeWu / 2 + pad && Math.abs(a.y - v.cyWu) <= v.sizeWu / 2 + pad
    }
    // The whole vein the mouse aims at (aimPad) with its face within reach
    // of the knight, or null
    function veinAimed() {
        return _aimedOf(veins.filter(v => !v.split))
    }
    // The one of targets the mouse aims at (aimPad), nearest to the aim,
    // with its face within reach of the knight, or null
    function _aimedOf(targets) {
        if (!player) return null
        let c = _knightCentre(), a = aimWu(), out = null, best = Infinity
        for (let v of targets) {
            if (!_aimOn(v, Balance.deep.aimPad)
                    || Math.hypot(v.faceXWu - c.x, v.faceYWu - c.y) > Balance.deep.reach) continue
            let d = Math.hypot(a.x - v.cxWu, a.y - v.cyWu)
            if (d < best) {
                best = d
                out = v
            }
        }
        return out
    }
    // The dig of the vein aimed at begins, while the knight is free to
    // dig (_canDig) and not in a dialogue; the vein dug or null
    function _beginDig() {
        if (!player || fallen || talking || !_canDig(player)) return null
        let t = veinAimed()
        if (!t) return null
        dig = { vein: t, t: 0, used: 0, endAt: -1 }
        player.digging = true
        _aimPick()
        _showRing()
        console.log("[Game] Digging the vein at", t.cell, "-", t.strikes, "strikes")
        return t
    }
    // The left button: aimed at a vein in reach it strikes with the
    // pickaxe, a dig not yet begun (no physics step since the aim came on
    // the vein) begins with it; false when it aims at none, or the knight
    // is not free to dig, and the sword swings
    function pressPick() {
        if (!player || fallen) return false
        if (dig && dig.endAt < 0 && _aimOn(dig.vein, Balance.deep.aimHold)) {
            strikeVein()
            return true
        }
        if (dig) return false
        return _beginDig() !== null
    }
    function endDig() {
        if (!dig) return
        dig.vein.ringShows = false
        dig = null
        if (player) player.digging = false
    }
    function _aimPick() {
        let c = _knightCentre(), v = dig.vein
        player.digAngle = Math.atan2(v.faceYWu - c.y, v.faceXWu - c.x) * 180 / Math.PI
    }
    // The ring of the dig: closing over each ringTime, closed and white for
    // window after a close, white for window before one
    function _showRing() {
        let cfg = Balance.deep, v = dig.vein, t = dig.t
        let k = Math.floor(t / cfg.ringTime + 1e-6), since = Math.max(0, t - k * cfg.ringTime)
        v.ringShows = dig.endAt < 0
        if (k >= 1 && since <= cfg.window + 1e-6) {
            v.ringProgress = 1
            v.ringOpen = true
        } else {
            v.ringProgress = since / cfg.ringTime
            v.ringOpen = cfg.ringTime - since <= cfg.window + 1e-6
        }
    }
    // Each physics step: the dig of a vein aimed at begins; the dig's
    // clock, and its end when the aim or the knight moves off, it raises
    // the shield, swings or dashes, or the stone split a moment ago
    function _stepDig() {
        if (!dig) {
            if (veins.length > 0) _beginDig()
            return
        }
        let p = player
        if (!p || fallen || !dig.vein) {
            endDig()
            return
        }
        dig.t += world.physics.timeStep
        let c = _knightCentre(), v = dig.vein
        if ((dig.endAt >= 0 && dig.t >= dig.endAt - 1e-6)
                || !_canDig(p) || talking
                || (dig.endAt < 0 && !_aimOn(v, Balance.deep.aimHold))
                || Math.hypot(v.faceXWu - c.x, v.faceYWu - c.y) > Balance.deep.leave) {
            endDig()
            return
        }
        _aimPick()
        _showRing()
    }
    // A strike of the pickaxe on the vein dug: clean on a close's window,
    // else a chip
    function strikeVein() {
        let cfg = Balance.deep, v = dig.vein
        if (v.split) return
        let k = Math.round(dig.t / cfg.ringTime)
        let off = dig.t - k * cfg.ringTime
        let clean = k >= 1 && k !== dig.used && Math.abs(off) <= cfg.window + 1e-6
        let before = v.clean
        if (clean) {
            dig.used = k
            v.clean++
        } else {
            v.chips++
        }
        lastStrike = { clean: clean, t: dig.t, off: off, struck: v.struck }
        player.pickStrike()
        // From the face towards the knight
        let c = _knightCentre()
        let len = Math.max(0.01, Math.hypot(c.x - v.faceXWu, c.y - v.faceYWu))
        let nx = (c.x - v.faceXWu) / len, ny = (c.y - v.faceYWu) / len
        if (clean) {
            spawnSparks(v.faceXWu, v.faceYWu, nx, ny, cfg.sparks, v.gemColor)
            _trauma(0.06)
            playChink(0)
            playTink(cfg.phrase[Math.min(before, cfg.phrase.length - 1)])
        } else {
            spawnShards(v.faceXWu, v.faceYWu, nx, ny, cfg.chips, cfg.chipColor, 0.1)
            playChink(cfg.chipPitch)
        }
        console.log("[Game] Vein", v.cell, clean ? "clean" : "chipped", "strike", v.struck, "of", v.strikes,
                    "off the close by", off.toFixed(3), "s")
        if (v.split) _splitVein(v, nx, ny)
    }
    // The last strike split the stone: it crumbles, the gem's size by the
    // clean strikes, and the dig ends a moment later; the gem is won once
    // the game gives it (_veinCut, _gemWon)
    function _splitVein(v, nx, ny) {
        let size = gemSize(v.clean, v.strikes)
        lastGem = { shape: v.shape, color: String(v.gemColor), sizeWu: size,
                    clean: v.clean, chips: v.chips, strikes: v.strikes }
        _cutsAsked[v.cell] = { shape: v.shape, color: v.gemColor, sizeWu: size, clean: v.clean,
                               chips: v.chips, x: v.faceXWu, y: v.faceYWu }
        spawnShards(v.faceXWu, v.faceYWu, nx, ny, 10, "#4E525A", 0.16)
        playCrumble()
        _veinCut(v)
        dig.endAt = dig.t + 0.4
        v.ringShows = false
        console.log("[Game] The vein at", v.cell, "split: a", v.shape, "of", size.toFixed(2), "wu,",
                    v.clean, "of", v.strikes, "strikes clean")
    }
    // Each physics step: a vein in the lantern's reach glints, the brighter
    // the nearer in litLevels steps, so its gems redraw only as it passes
    // one, and shimmers once as the knight comes close
    function _stepVeins() {
        if (veins.length === 0 || !player) return
        let cfg = Balance.deep, c = _knightCentre(), lanterns = knightsHere()
        for (let v of veins) {
            let d = Math.hypot(v.faceXWu - c.x, v.faceYWu - c.y)
            let nearest = d
            for (let k of lanterns) nearest = Math.min(nearest, Math.hypot(v.faceXWu - k.x, v.faceYWu - k.y))
            let lit = Math.max(0, Math.min(1, 2 * (cfg.glintReach - nearest) / cfg.glintReach))
            v.lit = Math.ceil(lit * cfg.litLevels) / cfg.litLevels
            let near = d <= cfg.shimmerReach && !v.split && !player.fallen
            if (near && !v.knightNear) playTink(cfg.shimmerPitch, cfg.shimmerVolume)
            v.knightNear = near
        }
    }

    // --- Veins in the dungeon, the pouch and the smith (issue #156) ---
    // A dungeon's veins are features (Balance.dungeon.kinds.vein), each in
    // the face of the wall north of its cell, its gem the depth's. A gem
    // cut goes into the knight's pouch (Player.pouch, [{shape, value}]),
    // worth by its shape and its clean strikes (gemValue); the HUD shows
    // a count per shape, and the smith buys them all for their worth.
    // Alone the game splits a vein for good on its last strike. In a
    // session each node judges its own knight's strikes and the host
    // decides the rest: the node tells it the vein split and how many of
    // its strikes were clean, the host splits it on every screen (session
    // property "veins", a node that joins later too) and gives the gem of
    // its own vein to the first knight that split it
    property var _cutVeins: []
    function veinAt(cell) {
        return veins.find(v => v.cell === cell) || null
    }
    // The gold a gem of shape is worth, clean of its strikes clean
    function gemValue(shape, clean, strikes) {
        let g = Balance.deep.shapes.find(x => x.shape === shape) || Balance.deep.shapes[0]
        let share = Math.max(0, Math.min(1, clean / Math.max(1, strikes)))
        return Math.round(g.value[0] + (g.value[1] - g.value[0]) * share)
    }
    function gemColorOf(shape) {
        let g = Balance.deep.shapes.find(x => x.shape === shape)
        return g ? g.color : Balance.deep.shapes[0].color
    }
    // This node's knight split v: alone its gem is won, in a session the
    // host is asked for it
    function _veinCut(v) {
        if (session.connected && !deepRoomActive) {
            session.reportCut(levelIndex, v.cell, v.clean)
            return
        }
        if (_cutVeins.indexOf(v.cell) < 0) _cutVeins.push(v.cell)
        let gem = { shape: v.shape, value: gemValue(v.shape, v.clean, v.strikes) }
        _gemCut(v.cell, gem.value)
        _gemWon(v.cell, gem)
    }
    // The gem of the vein on cell is this node's knight's: the chime, and
    // it shows as won (gemWonComponent) on its way into the pouch
    property int gemsWon: 0
    function _gemWon(cell, gem) {
        let cut = _cutsAsked[cell]
        delete _cutsAsked[cell]
        gemsWon++
        addGem(gem)
        if (!player) return
        playChime()
        let c = _knightCentre()
        let w = gemWonComponent.createObject(glowParent(), {
            xWu: cut ? cut.x : c.x, yWu: cut ? cut.y : c.y,
            sizeWu: cut ? cut.sizeWu : Balance.deep.gemSize[0], shape: gem.shape,
            color: cut ? cut.color : gemColorOf(gem.shape), knight: player,
            clean: cut ? cut.chips === 0 : false, notches: cut ? Math.min(3, cut.chips) : 1,
            pixelPerUnit: world.pixelPerUnit
        })
        if (!w) return
        _gemsFlying = _gemsFlying.concat([gem.shape])
        wonGems = wonGems.concat([w])
        w.landed.connect(() => _gemLanded(w, gem.shape))
    }
    // The gem of the vein on cell is not this node's knight's: another
    // knight split it first. A grey gem rises off the face, shakes and
    // crumbles (gemLostComponent)
    property int gemsLost: 0
    function _gemLost(cell) {
        let cut = _cutsAsked[cell]
        delete _cutsAsked[cell]
        gemsLost++
        if (!player) return
        let c = _knightCentre()
        gemLostComponent.createObject(glowParent(), {
            xWu: cut ? cut.x : c.x, yWu: cut ? cut.y : c.y + 0.6,
            sizeWu: cut ? Math.max(cut.sizeWu, 0.5) : 0.5, shape: cut ? cut.shape : gemOf(dangerDepth).shape,
            pixelPerUnit: world.pixelPerUnit
        })
    }
    function _gemCrumbled(x, y) {
        spawnShards(x, y, 0, 1, 9, Balance.deep.chipColor, 0.12)
        playCrumble()
    }
    // A gem won dropped into the pouch: the HUD counts it, its count bumps
    function _gemLanded(w, shape) {
        wonGems = wonGems.filter(x => x !== w)
        let i = _gemsFlying.indexOf(shape)
        if (i < 0) return
        _gemsFlying = _gemsFlying.slice(0, i).concat(_gemsFlying.slice(i + 1))
        _bumpShape = shape
        pouchBumps++
        pouchBump.restart()
    }
    // Host: a node's knight split the vein on that cell of that level, the
    // first one gets its gem; one split already, or on another level than
    // the host's, is refused
    function _hostCut(fromId, level, cell, clean) {
        let v = level === levelIndex && levelType === "dungeon" && _cutVeins.indexOf(cell) < 0 ? veinAt(cell) : null
        if (!v) {
            console.log("[Game] The vein at", cell, "of level", level, "was split by", fromId, "- refused")
            if (fromId === session.nodeId) _gemLost(cell)
            else session.refuseGem(fromId, cell)
            return
        }
        _cutVeins.push(cell)
        session.publishVeins({ seed: session.runSeed, level: levelIndex, cells: _cutVeins.slice() })
        let gem = { shape: v.shape, value: gemValue(v.shape, clean, v.strikes) }
        console.log("[Game] The vein at", cell, "was split by", fromId, "- a", gem.shape, "worth", gem.value)
        _gemCut(cell, gem.value)
        if (fromId === session.nodeId) {
            _gemWon(cell, gem)
            return
        }
        _veinGone(v)
        session.grantGem(fromId, Object.assign({ cell: cell }, gem))
    }
    // The host's veins split in the level: those still whole here split
    function _applyVeins(val) {
        if (!val || !session.connected || session.isHost || levelType !== "dungeon") return
        if (val.seed !== session.runSeed || val.level !== levelIndex) return
        for (let cell of val.cells) {
            let v = veinAt(cell)
            if (v && !v.split) _veinGone(v)
        }
    }
    readonly property var _sessionVeins: session.veins
    on_SessionVeinsChanged: _applyVeins(_sessionVeins)
    // A knight of another screen split v: its stone breaks here too, and
    // a dig of it ends
    function _veinGone(v) {
        v.cut = true
        v.ringShows = false
        spawnShards(v.faceXWu, v.faceYWu, 0, -1, 10, "#4E525A", 0.16)
        if (dig && dig.vein === v) endDig()
    }

    // --- Spawn holes (issue #157) ---
    // A room that holds a vein has one spawn hole low in its north wall
    // (Hole.qml, Balance.deep.hole), laid out after everything else from
    // its own stream of the level's seed, so nothing moves for it. Each
    // gem cut from one of its room's veins wakes it by chance (issue
    // #175), likelier the more the gem is worth, the more its room's
    // miners dug (issue #176) and the more knights the level was built
    // for, the roll from the vein's own stream of the level's seed; woken
    // it goes through its stages, dust and then eyes;
    // telegraph seconds after the eyes creatures of the depth crawl out of
    // its mouth in waves, and then it closes for good. Alone the game
    // rolls and runs it. In a session the host, which decides every cut
    // gem, rolls it, runs every hole, spawns its creatures as it does
    // every enemy, and publishes the holes' stages and waves (session
    // property "holes"), which every screen shows and hears, a node that
    // joins later too. holeEvents lists what the holes did on this screen,
    // for the benches: {cell, what, t}, what "dust", "eyes", "waves",
    // "wave" (each wave), "creature" (one shown here) or "closed", t the
    // holes' physics clock, seconds
    Component { id: holeComponent; Hole {} }
    property var holes: []
    property var holeEvents: []
    property real _holeClock: 0
    // A woken hole's run on the node that runs it, by cell: {t, eyesAt,
    // plan, closeAt, rand}, t its seconds since it woke, eyesAt when its
    // eyes open, plan the creatures still to come [{at, wave}], rand its
    // stream of the level's seed
    property var _holeRuns: ({})
    // The seconds since each awake hole last puffed dust, by cell
    property var _holePuffs: ({})
    readonly property var holeStages: ["rest", "dust", "eyes", "waves", "closed"]

    // The spawn holes of the carved dungeon with its features (list): one
    // for each room but the first that holds a vein, [{gx, gy, veins}],
    // gx, gy its wall cell, veins the cells of its room's veins. Each
    // room draws from its own stream of the level's seed
    function planHoles(levelSeed, list) {
        let out = [], taken = {}, blocked = {}
        for (let f of list) {
            taken[f.gx + "," + f.gy] = true
            if (f.kind === "slit") blocked[(f.gx - f.dx) + "," + (f.gy - f.dy)] = true
        }
        rooms.forEach((room, ri) => {
            if (ri === 0) return
            let veins = list.filter(f => f.kind === "vein" && f.gx >= room.x && f.gx < room.x + room.w
                                         && f.gy >= room.y && f.gy < room.y + room.h)
            if (veins.length === 0) return
            let spot = _holeSpot(room, veins, blocked, _torchCells, _mouthsTaken(taken),
                                 createRng(levelSeed ^ 0x686f6c65 ^ ri))
            if (!spot) {
                console.log("[Game] No spot for the spawn hole of room", ri)
                return
            }
            out.push({ gx: spot.gx, gy: spot.gy, veins: veins.map(v => v.wgx + "," + v.wgy) })
        })
        return out
    }
    // The wall cells over the features' cells, which a hole keeps off
    function _mouthsTaken(taken) {
        let out = {}
        for (let c in taken) {
            let p = c.split(",").map(Number)
            out[p[0] + "," + (p[1] + 1)] = true
        }
        return out
    }
    // The spot of a room's spawn hole, {gx, gy}, or null: a cell of the
    // face of its north wall, not blocked ("gx,gy": a slit), not a torch
    // (torchCells), a secret nor a vein, off its veins' ({wgx, wgy}) rock
    // faces, over a room cell that holds no feature (overFeature, "gx,gy"
    // of the wall cell) and lies beside no corridor; drawn by rand from
    // those at least gap cells from each vein, else from those furthest
    // from them. A small room with no such cell lets go of the rules one
    // after the other until one is left: the rock face, the feature, the
    // corridor, and last the torch, which goes out (placeHole)
    function _holeSpot(room, veins, blocked, torchCells, overFeature, rand) {
        let cfg = Balance.deep, gy = room.y + room.h, spots = []
        for (let relax = 0; relax <= 4 && spots.length === 0; relax++) {
            for (let gx = room.x; gx < room.x + room.w; gx++) {
                if (!_isFace(gx, gy) || blocked[gx + "," + gy] || _secretOf(gx, gy) >= 0) continue
                if (torchCells[gx + "," + gy] && relax < 4) continue
                if (grid[gy - 1][gx] !== cellRoom) continue
                let d = Math.min(...veins.map(v => Math.abs(v.wgx - gx) + Math.abs(v.wgy - gy)))
                if (d === 0 || (d <= cfg.rockCells && relax < 1)) continue
                if (overFeature[gx + "," + gy] && relax < 2) continue
                let corridor = [[1, 0], [-1, 0], [0, -1]].some(n => grid[gy - 1 + n[1]]
                                                             && grid[gy - 1 + n[1]][gx + n[0]] === cellHallway)
                if (corridor && relax < 3) continue
                spots.push({ gx: gx, gy: gy, d: d })
            }
        }
        if (spots.length === 0) return null
        let far = spots.filter(s => s.d >= cfg.hole.gap)
        let top = Math.max(...spots.map(s => s.d))
        let pool = far.length > 0 ? far : spots.filter(s => s.d === top)
        return pool[Math.floor(rand() * pool.length)]
    }
    function placeHoles(list) {
        for (let h of list) placeHole(h.gx, h.gy, h.veins)
    }
    // A spawn hole in the face of the wall cell (gx, gy), woken by the
    // veins on veinCells ("gx,gy"); a torch on the cell goes out
    function placeHole(gx, gy, veinCells) {
        if (_torchCells[gx + "," + gy]) {
            delete _torchCells[gx + "," + gy]
            let row = gy * cellSize
            for (let t of torches.filter(t => Math.floor(t.xWu / cellSize) === gx && t.yWu >= row && t.yWu < row + cellSize)) {
                torches = torches.filter(x => x !== t)
                dungeonObjects = dungeonObjects.filter(x => x !== t)
                t.destroy()
            }
        }
        let h = holeComponent.createObject(world.room, {
            cxWu: (gx + 0.5) * cellSize, cyWu: (gy + 0.5) * cellSize, sizeWu: cellSize,
            faceWu: wallFaceWu, cell: gx + "," + gy, veinCells: veinCells,
            seed: createRng(gx * 7349 + gy * 3571 + 17)(),
            glowParent: glowParent(), pixelPerUnit: Qt.binding(() => world.pixelPerUnit)
        })
        if (!h) return null
        holes.push(h)
        dungeonObjects.push(h)
        console.log("[Game] A spawn hole at", h.cell, "for the veins at", veinCells.join(" "))
        return h
    }
    function holeAt(cell) {
        return holes.find(h => h.cell === cell) || null
    }
    // The hole the vein on cell wakes, or null
    function holeOf(veinCell) {
        return holes.find(h => h.veinCells.indexOf(veinCell) >= 0) || null
    }
    // The chance a gem worth value cut from a vein wakes its room's hole:
    // wakeChance, wakePerGold for each gold it is worth and wakePerDig for
    // each of dug, the strikes its room's miners made while it rested (0
    // when left out), times wakePerKnight more for each knight past the
    // first of knights (the knights the level was built for when left
    // out), at most wakeMost
    function holeWakeChance(value, knights, dug) {
        let cfg = Balance.deep.hole, n = knights === undefined ? partyKnights : knights
        return Math.min(cfg.wakeMost, (cfg.wakeChance + cfg.wakePerGold * value + cfg.wakePerDig * (dug || 0))
                                      * (1 + cfg.wakePerKnight * (n - 1)))
    }
    // The roll of the vein on cell "gx,gy" against holeWakeChance, 0..1,
    // from the level's seed and the cell alone: the same seed and party
    // wake the same holes, and a gem worth more or more dug never wakes
    // fewer
    function holeWakeRoll(cell) {
        let c = cell.split(",").map(Number)
        return createRng(levelSeedNow() ^ 0x77616b65 ^ (c[1] * gridWidth + c[0]))()
    }
    // Whether a gem worth value cut from the vein on cell wakes its hole,
    // for knights (partyKnights when left out) after dug strikes of its
    // room's miners (0 when left out)
    function holeWakes(cell, value, knights, dug) {
        return holeWakeRoll(cell) < holeWakeChance(value, knights, dug)
    }
    // The node that decides a cut (alone the game, in a session the host):
    // the gem worth value cut from the vein on cell rolls whether its
    // room's hole wakes, a hole at rest only, after the strikes its room's
    // miners made
    function _gemCut(cell, value) {
        let h = holeOf(cell)
        if (!h || h.stage !== "rest") return
        let wakes = holeWakes(cell, value, undefined, h.dug)
        console.log("[Game] The gem from", cell, "worth", value, "rolls", holeWakeRoll(cell).toFixed(3), "against",
                    holeWakeChance(value, undefined, h.dug).toFixed(3), "for", partyKnights,
                    partyKnights === 1 ? "knight" : "knights", "and", h.dug, "strikes of its miners:",
                    wakes ? "the hole at " + h.cell + " wakes" : "the hole sleeps on")
        if (wakes) _wakeHole(h)
    }
    // Hole h wakes: dust at once, eyesAfter seconds later its eyes, and
    // its creatures are planned from then; a hole woken already stays as
    // it is
    function _wakeHole(h) {
        if (!h || h.stage !== "rest") return
        let cfg = Balance.deep.hole
        let plan = [], first = cfg.eyesAfter + Math.max(Balance.enemy.minTelegraph, cfg.telegraph)
        for (let w = 0; w < cfg.waves; w++)
            for (let i = 0; i < cfg.perWave; i++)
                plan.push({ at: first + w * cfg.waveGap + i * cfg.crawlGap, wave: w + 1 })
        let c = h.cell.split(",").map(Number)
        _holeRuns[h.cell] = { t: 0, eyesAt: cfg.eyesAfter, plan: plan,
                              closeAt: plan[plan.length - 1].at + cfg.closeAfter,
                              rand: createRng(levelSeedNow() ^ 0x63726177 ^ (c[1] * gridWidth + c[0])) }
        _holeTo(h, "dust")
    }
    // Hole h goes on to stage: its look and its sound, unless quiet (a
    // level built with a hole woken already); the host tells every node
    function _holeTo(h, stage, quiet) {
        if (h.stage === stage) return
        h.stage = stage
        _holeEvent(h, stage)
        console.log("[Game] The spawn hole at", h.cell, "-", stage)
        if (!quiet) {
            if (stage === "dust") {
                _holeDust(h, 10)
                playHoleSound("rumble", h)
            } else if (stage === "eyes") {
                playHoleSound("groan", h)
            } else if (stage === "closed") {
                spawnShards(h.mouthXWu, h.mouthYWu + 0.3, 0, -1, 12, "#5E574E", 0.16)
                _holeDust(h, 8)
                playHoleSound("crumble", h)
            }
        }
        _publishHoles()
    }
    // Wave w of hole h begins
    function _holeWave(h, w, quiet) {
        h.wave = w
        _holeEvent(h, "wave")
        if (!quiet) _holeDust(h, 6)
        _publishHoles()
        if (w === 1) _minersFlee(h)
    }
    function _holeEvent(h, what) {
        holeEvents = holeEvents.concat([{ cell: h.cell, what: what, t: _holeClock }])
    }
    // Dust puffing from hole h's rim, count specks
    function _holeDust(h, count) {
        spawnShards(h.mouthXWu, h.mouthYWu + 0.25, 0, -1, count, Balance.deep.hole.dustColor, 0.09)
    }
    // A creature of the depth crawls out of hole h, in wave w: its kind
    // and tier from the hole's stream, standing in its mouth. It is fodder,
    // weak at weakChance, else normal: a room's lead comes with the
    // dungeon, never out of a hole (issue #269)
    function _holeCreature(h, w, rand) {
        if (w > h.wave) {
            if (h.stage === "eyes") _holeTo(h, "waves")
            _holeWave(h, w)
        }
        let sb = spawnRolls(danger, partyKnights)
        let tier = rand() < sb.weakChance ? 0 : 1
        let g = sb.guardianChance, k = rand()
        let type = k < g ? "guardian" : k < g + sb.spitterChance ? "spitter" : "grunt"
        spawnEnemy(h.mouthXWu - 0.4 + (rand() - 0.5) * 0.4, h.mouthYWu - 0.1, tier, type, partyKnights, h.cell)
        _holeDust(h, 5)
        playHoleSound("rumble", h)
    }
    // Each physics step: an awake hole puffs dust now and then; the node
    // that runs a hole sends its creatures when they are due, and closes
    // it after the last
    function _stepHoles() {
        if (holes.length === 0) return
        let dt = world.physics.timeStep, cfg = Balance.deep.hole
        _holeClock += dt
        for (let h of holes) {
            if (h.awake) {
                let p = (_holePuffs[h.cell] || 0) + dt
                if (p >= cfg.puffEvery) {
                    p = 0
                    _holeDust(h, 3)
                }
                _holePuffs[h.cell] = p
            }
            let run = _holeRuns[h.cell]
            if (!run) continue
            run.t += dt
            if (h.stage === "dust" && run.t >= run.eyesAt - 1e-9) _holeTo(h, "eyes")
            while (run.plan.length > 0 && run.plan[0].at <= run.t + 1e-9)
                _holeCreature(h, run.plan.shift().wave, run.rand)
            if (run.plan.length === 0 && run.t >= run.closeAt - 1e-9) {
                delete _holeRuns[h.cell]
                _holeTo(h, "closed")
            }
        }
    }
    // Host: the holes woken in its level, for every node
    function _publishHoles() {
        if (!session.connected || !session.isHost || deepRoomActive || levelType !== "dungeon") return
        let out = {}
        for (let h of holes)
            if (h.stage !== "rest") out[h.cell] = { stage: h.stage, wave: h.wave }
        session.publishHoles({ seed: session.runSeed, level: levelIndex, holes: out })
    }
    // The host's holes woken in the level: each goes through the stages
    // it missed here in order, its waves before it closes; quiet when the
    // level was just built
    function _applyHoles(val, quiet) {
        if (!val || !session.connected || session.isHost || levelType !== "dungeon") return
        if (val.seed !== session.runSeed || val.level !== levelIndex) return
        for (let cell in val.holes) {
            let h = holeAt(cell), s = val.holes[cell]
            if (!h) continue
            let to = holeStages.indexOf(s.stage), waves = holeStages.indexOf("waves")
            for (let i = holeStages.indexOf(h.stage) + 1; i <= Math.min(to, waves); i++)
                _holeTo(h, holeStages[i], quiet)
            for (let w = h.wave + 1; w <= s.wave; w++) {
                _holeWave(h, w, quiet)
                if (!quiet) playHoleSound("rumble", h)
            }
            if (to > waves) _holeTo(h, holeStages[to], quiet)
        }
    }
    readonly property var _sessionHoles: session.holes
    on_SessionHolesChanged: _applyHoles(_sessionHoles)

    // --- Travellers of the deep (issue #176) ---
    // A room that holds a vein may hold a traveller of the deep
    // (DeepTraveller.qml, Balance.dungeon.travellers, Balance.deep
    // .traveller), a miner or a lost one, on the floor in front of the
    // rock face beside one of its veins, laid out after the holes from its
    // own stream of the level's seed, so nothing moves for it. A lost one
    // sits there afraid. A miner digs beside the vein with its own pick
    // while a knight is near, and each strike while the room's spawn hole
    // rests makes a gem cut there likelier to wake it (hole.dug): a miner
    // is pressure. E talks to either: it says its line and walks off
    // toward the exit, fading; a special (issue #159) says its own and
    // joins the camps for good. A miner still there flees once its hole's
    // first wave comes. Alone the game decides how each goes on. In a
    // session the node whose knight talked to it shows its line at once
    // and tells the host, which refuses a talk to one gone already or on
    // another level; the host decides and publishes every traveller
    // that goes on and how (session property "deepTravellers"), which
    // every screen shows, a node that joins later too, and counts the
    // miners' strikes, as it rolls the holes. deepTravellerEvents lists
    // what they did on this screen, for the benches: {cell, what, t}, what
    // "talked" (this node's knight talked to it), "refused" (the host
    // refused that talk), "leaving", "fleeing" or "gone", t the
    // travellers' physics clock, seconds;
    // deepTravellerSounds the last veinSoundsKept of their sounds, "dig"
    // or "chord", muted too, deepTravellerSoundCount all of them
    Component { id: deepTravellerComponent; DeepTraveller { talkKey: world.talkKey } }
    // The chord plays live from its recipe (sound/cues.json)
    SfxPlayer {
        id: travellerChord
        source: "../sound/sfx/deep_freed.sfx.json"
        volume: muted ? 0 : Balance.deep.traveller.chordVolume * soundVolume
    }
    property var deepTravellers: []
    property var deepTravellerEvents: []
    property var deepTravellerSounds: []
    property int deepTravellerSoundCount: 0
    property real _deepClock: 0
    // A traveller's run on this screen, by cell: {say, dig, swing, path,
    // leave, chord, talked}, say the seconds its line still shows, dig the
    // seconds toward a miner's next strike, swing the seconds into a
    // strike (-1 none), path the points it walks to [{x, y}], leave its
    // seconds since it set off, chord the seconds until the chord (-1
    // none), talked whether this node's knight talked to it
    property var _deepRuns: ({})

    // The travellers of the deep of the carved dungeon with its features
    // (list) and its holes (holeList, planHoles): one with chance in each
    // room but the first that holds a vein, [{gx, gy, kind, special,
    // veins, hole, room}], gx, gy the wall cell of the rock face beside
    // one of the room's veins it is in front of, over a room's cell that
    // holds no feature, off a vein, a hole, a torch, a slit and a secret;
    // kind "miner" or "lost", special the id of the special it is (""
    // none). Each room draws from its own streams of the level's seed
    function planDeepTravellers(levelSeed, list, holeList) {
        let cfg = Balance.dungeon.travellers, band = dangerBand(dangerPosition)
        let out = [], off = {}, floor = {}
        for (let f of list) {
            if (f.kind === "vein") off[f.wgx + "," + f.wgy] = true
            if (f.kind === "slit") off[(f.gx - f.dx) + "," + (f.gy - f.dy)] = true
            floor[f.gx + "," + f.gy] = true
        }
        for (let h of holeList) off[h.gx + "," + h.gy] = true
        rooms.forEach((room, ri) => {
            if (ri === 0) return
            let veins = list.filter(f => f.kind === "vein" && f.gx >= room.x && f.gx < room.x + room.w
                                         && f.gy >= room.y && f.gy < room.y + room.h)
            if (veins.length === 0) return
            let rand = createRng(levelSeed ^ 0x73746f6e ^ ri)
            if (rand() >= cfg.chance[band]) return
            let spots = []
            for (let v of veins)
                for (let k = 1; k <= Balance.deep.rockCells; k++)
                    for (let dir of [-1, 1]) {
                        let gx = v.wgx + dir * k, gy = v.wgy, key = gx + "," + gy
                        if (!_isFace(gx, gy) || off[key] || _torchCells[key] || _secretOf(gx, gy) >= 0
                                || grid[gy - 1][gx] !== cellRoom || floor[gx + "," + (gy - 1)]
                                || spots.some(s => s.key === key)) continue
                        spots.push({ gx: gx, gy: gy, key: key })
                    }
            if (spots.length === 0) return
            let spot = spots[Math.floor(rand() * spots.length)]
            let cells = veins.map(v => v.wgx + "," + v.wgy)
            let hole = holeList.find(h => h.veins.some(c => cells.indexOf(c) >= 0))
            let kind = rand() < cfg.minerShare ? "miner" : "lost", special = ""
            // Rarely one of the specials (issue #159), from a stream of its
            // own and the whole table, so the level is the same whatever
            // the record holds; one already with the camps is there as an
            // ordinary traveller of its kind
            let rare = createRng(levelSeed ^ 0x73706563 ^ ri)
            if (rare() < cfg.specialShare) {
                let table = Balance.deep.specials
                let sp = table[Math.floor(rare() * table.length)]
                kind = sp.kind
                if (campFreed.candidates().some(c => c.id === sp.id)) special = sp.id
            }
            out.push({ gx: spot.gx, gy: spot.gy, kind: kind, special: special,
                       veins: cells, hole: hole ? hole.gx + "," + hole.gy : "", room: ri })
        })
        return out
    }
    function placeDeepTravellers(list) {
        for (let s of list) placeDeepTraveller(s.gx, s.gy, s.kind, s.veins, s.hole, s.room, s.special)
    }
    // Where a traveller of kind in front of the wall cell (gx, gy) is, by
    // the veins on veinCells: {x, y, facing}, its feet on the floor below
    // the face, a lost one sit wu out from it, a miner stand wu, a little
    // toward the vein of its row nearest to it and facing it
    function _deepSpot(gx, gy, kind, veinCells) {
        let cfg = Balance.deep.traveller, x = (gx + 0.5) * cellSize
        if (kind !== "miner") return { x: x, y: gy * cellSize - cfg.sit, facing: 1 }
        let best = null
        for (let cell of veinCells) {
            let c = cell.split(",").map(Number)
            if (c[1] === gy && (best === null || Math.abs(c[0] - gx) < Math.abs(best - gx))) best = c[0]
        }
        let facing = best !== null && best < gx ? -1 : 1
        return { x: x + facing * cfg.toVein, y: gy * cellSize - cfg.stand, facing: facing }
    }
    // A traveller of the deep of kind in front of the wall cell (gx, gy),
    // of the room roomIndex with the veins on veinCells and the spawn hole
    // on holeCell ("" none), the special of that id ("" or left out none)
    function placeDeepTraveller(gx, gy, kind, veinCells, holeCell, roomIndex, special) {
        let cell = gx + "," + gy, at = _deepSpot(gx, gy, kind, veinCells)
        let s = deepTravellerComponent.createObject(world.room, {
            cxWu: at.x, cyWu: at.y + cellSize / 2 - 0.05, sizeWu: cellSize, footXWu: at.x, footYWu: at.y,
            facing: at.facing, cell: cell, kind: kind, veinCells: veinCells, holeCell: holeCell || "",
            roomIndex: roomIndex, special: special || "", seed: createRng(gx * 7349 + gy * 3571 + 29)(),
            glowParent: glowParent(), pixelPerUnit: Qt.binding(() => world.pixelPerUnit)
        })
        if (!s) return null
        deepTravellers.push(s)
        dungeonObjects.push(s)
        _deepRuns[cell] = { say: 0, dig: 0, swing: -1, path: [], leave: 0, chord: -1, talked: false }
        console.log("[Game] A", kind === "miner" ? "miner" : "lost traveller", special ? "(the special " + special + ")" : "",
                    "before", cell, "- its hole", holeCell || "none")
        return s
    }
    function deepTravellerAt(cell) {
        return deepTravellers.find(s => s.cell === cell) || null
    }
    // Whether this screen decides how a traveller of the deep goes on and
    // counts the miners' strikes: alone, in the dojo's deep room, or the
    // host
    function _decidesDeep() {
        return !session.connected || deepRoomActive || session.isHost
    }

    // The traveller this node's knight can talk to: still there, not
    // talked to yet, its middle within talkReach of the knight, the
    // nearest; or null
    function deepTravellerToTalk() {
        if (!player || fallen || talking) return null
        let c = _knightCentre(), out = null, best = Infinity
        for (let s of deepTravellers) {
            let run = _deepRuns[s.cell]
            if (s.outcome !== "" || s.gone || !run || run.talked) continue
            let d = Math.hypot(s.midXWu - c.x, s.midYWu - c.y)
            if (d <= Balance.deep.traveller.talkReach && d < best) {
                best = d
                out = s
            }
        }
        return out
    }
    // E: this node's knight talks to the traveller near it, which says its
    // line at once; alone it leaves, in a session the host decides. False
    // when there is none to talk to
    function talkToDeepTraveller() {
        let s = deepTravellerToTalk()
        if (!s) return false
        _deepRuns[s.cell].talked = true
        s.talkable = false
        _deepEvent(s, "talked")
        _deepSay(s, "leaving")
        console.log("[Game] Talked to the", s.kind, "before", s.cell, "- \"" + s.saying + "\"")
        if (session.connected && !deepRoomActive) session.reportTalk(levelIndex, s.cell)
        else _deepOutcome(s, "leaving")
        return true
    }
    // Host: a node's knight talked to the traveller on cell of that level:
    // it leaves, unless it went on already or is on another level than
    // the host's; then the host refuses the talk, as it refuses a gem
    function _hostTalk(fromId, level, cell) {
        let s = level === levelIndex && levelType === "dungeon" ? deepTravellerAt(cell) : null
        if (!s || s.outcome !== "") {
            console.log("[Game] The talk of", fromId, "to the traveller before", cell, "of level", level, "- refused")
            if (fromId === session.nodeId) _talkRefused(cell)
            else session.refuseTalk(fromId, cell)
            return
        }
        _deepOutcome(s, "leaving")
    }
    // The host refused this node's talk to the traveller on cell: one the
    // host decided already goes on as it decided, any other stops saying
    // its line and can be talked to again
    property int talksRefused: 0
    function _talkRefused(cell) {
        let s = deepTravellerAt(cell), run = s ? _deepRuns[cell] : null
        if (!s || !run || s.outcome !== "") return
        let val = session.deepTravellers
        if (val && val.seed === session.runSeed && val.level === levelIndex && val.travellers[cell]) {
            _deepOutcome(s, val.travellers[cell])
            return
        }
        talksRefused++
        run.talked = false
        run.say = 0
        s.saying = ""
        _deepEvent(s, "refused")
        console.log("[Game] The talk to the", s.kind, "before", s.cell, "was refused by the host: it stays")
    }
    // The line traveller s says as it goes on as outcome: a special's own,
    // else one of its kind's table, from its own stream of the level's
    // seed, so every screen shows the same
    function deepLineOf(s, outcome) {
        let cfg = Balance.deep.traveller
        if (s.special !== "") return campFreed.specialOf(s.special).line
        let c = s.cell.split(",").map(Number)
        let rand = createRng(levelSeedNow() ^ 0x6c696e65 ^ (c[1] * gridWidth + c[0]) ^ outcome.length)
        let lines = outcome === "fleeing" ? cfg.fleeLines : s.kind === "miner" ? cfg.minerLines : cfg.lostLines
        return lines[Math.floor(rand() * lines.length)]
    }
    function _deepSay(s, outcome) {
        s.saying = deepLineOf(s, outcome)
        let run = _deepRuns[s.cell]
        if (run) run.say = Balance.deep.traveller.say
    }
    // Traveller s goes on as outcome, "leaving" or "fleeing": it says its
    // line, unless it says it already, and walks off toward its room's way
    // to the exit; quiet (a level built with it gone already), it is gone
    // at once. The host tells every node. The camps take it in (CampFreed)
    function _deepOutcome(s, outcome, quiet) {
        if (s.outcome !== "") return
        s.outcome = outcome
        s.digging = false
        s.talkable = false
        _deepEvent(s, outcome)
        console.log("[Game] The", s.kind, "before", s.cell, "-", outcome)
        campFreed.goneOn(levelIndex + ":" + s.cell, s.kind, outcome, s.special, _decidesDeep())
        let run = _deepRuns[s.cell]
        if (quiet || !run) {
            s.gone = true
            s.saying = ""
            delete _deepRuns[s.cell]
        } else {
            if (s.saying === "") _deepSay(s, outcome)
            run.swing = -1
            run.path = _wayOut(s.roomIndex, s.footXWu, s.footYWu)
            run.leave = 0
            run.chord = outcome === "leaving" ? Balance.deep.traveller.chordDelay : -1
        }
        _publishDeep()
    }
    // Hole h sent its first wave: the miners still in its room flee
    function _minersFlee(h) {
        if (!_decidesDeep()) return
        for (let s of deepTravellers)
            if (s.holeCell === h.cell && s.kind === "miner" && s.outcome === "") _deepOutcome(s, "fleeing")
    }
    function _deepEvent(s, what) {
        deepTravellerEvents = deepTravellerEvents.concat([{ cell: s.cell, what: what, t: _deepClock }])
    }
    function _deepSound(name) {
        deepTravellerSounds = deepTravellerSounds.slice(1 - veinSoundsKept).concat([name])
        deepTravellerSoundCount++
    }
    // How loud traveller s is to this knight: gain at its side, down to
    // nothing at reach wu
    function _deepGain(s, gain, reach) {
        if (!player) return gain
        let c = _knightCentre()
        return gain * Math.max(0, 1 - Math.hypot(s.midXWu - c.x, s.midYWu - c.y) / reach)
    }
    // The way out of room ri toward the exit: a corridor's cell beside it,
    // the northmost, then the nearest to the exit's column, as the points
    // to walk [{x, y}] from inside the room out into it; from a room with
    // none (the dojo's deep room), straight down from (x, y)
    function _wayOut(ri, x, y) {
        let room = rooms[ri], best = null
        if (room) {
            let edge = []
            for (let gx = room.x; gx < room.x + room.w; gx++) {
                edge.push([gx, room.y + room.h, gx, room.y + room.h - 1])
                edge.push([gx, room.y - 1, gx, room.y])
            }
            for (let gy = room.y; gy < room.y + room.h; gy++) {
                edge.push([room.x - 1, gy, room.x, gy])
                edge.push([room.x + room.w, gy, room.x + room.w - 1, gy])
            }
            for (let e of edge) {
                if (!grid[e[1]] || grid[e[1]][e[0]] !== cellHallway) continue
                if (!best || e[1] > best[1] || (e[1] === best[1] && Math.abs(e[0] - exitGridX) < Math.abs(best[0] - exitGridX)))
                    best = e
            }
        }
        let at = (gx, gy) => ({ x: (gx + 0.5) * cellSize, y: (gy + 0.5) * cellSize })
        if (!best) return [{ x: x, y: y - 3 * cellSize }]
        let inside = at(best[2], best[3]), out = at(best[0], best[1])
        return [inside, out, { x: out.x + (out.x - inside.x) * 2, y: out.y + (out.y - inside.y) * 2 }]
    }
    // A strike of miner s's pick on the rock beside its vein: the tink,
    // a few chips, and on the node that decides, one more strike its
    // room's hole counts while it rests
    function _minerStrike(s) {
        let cfg = Balance.deep.traveller
        s.digs++
        spawnShards(s.pickXWu, s.pickYWu, -s.facing, 0.4, 2, Balance.deep.chipColor, 0.06)
        let gain = _deepGain(s, cfg.digVolume, cfg.hearReach)
        if (gain > 0.005) {
            tinkSound.play(gain / Balance.deep.tinkVolume, cfg.digPitch)
            logSound("sfx/deep_tink", "minerDig", cfg.digPitch, _distTo(s.pickXWu, s.pickYWu), gain / Balance.deep.tinkVolume)
            _deepSound("dig")
        }
        if (!_decidesDeep()) return
        let h = s.holeCell !== "" ? holeAt(s.holeCell) : null
        if (h && h.stage === "rest") h.dug++
    }
    // Each physics step: a lost one waits, afraid; a miner digs while a
    // knight of any screen is within digReach of it; one that goes on says
    // its line, the chord plays, and it walks off fading. "[E] Talk" shows
    // over the one this node's knight can talk to
    function _stepDeepTravellers() {
        if (deepTravellers.length === 0) return
        let cfg = Balance.deep.traveller, dt = world.physics.timeStep
        _deepClock += dt
        let knights = knightsHere(), near = deepTravellerToTalk()
        for (let s of deepTravellers) {
            let run = _deepRuns[s.cell]
            s.talkable = s === near
            if (!run || s.gone) continue
            if (run.say > 0) {
                run.say -= dt
                if (run.say <= 0) s.saying = ""
            }
            if (s.outcome === "") {
                if (s.kind !== "miner") continue
                s.digging = knights.some(k => Math.hypot(k.x - s.midXWu, k.y - s.midYWu) <= cfg.digReach)
                if (s.digging) {
                    run.dig += dt
                    if (run.dig >= cfg.digEvery && run.swing < 0) {
                        run.dig -= cfg.digEvery
                        run.swing = 0
                    }
                }
                // A strike: the pick raised over raise seconds, then down
                // on the rock in a tenth of one
                if (run.swing >= 0) {
                    run.swing += dt
                    let raise = cfg.raise
                    if (run.swing < raise) {
                        s.swing = 1 - run.swing / raise
                    } else if (run.swing < raise + 0.1) {
                        s.swing = (run.swing - raise) / 0.1
                    } else {
                        s.swing = 1
                        run.swing = -1
                        _minerStrike(s)
                    }
                }
                continue
            }
            // Going: the chord, the walk, the fade
            s.swing = 1
            if (run.chord >= 0) {
                run.chord -= dt
                if (run.chord < 0) {
                    let g = Math.max(Balance.deep.hole.quietest, _deepGain(s, 1, Balance.deep.hole.hearReach))
                    travellerChord.play(g)
                    logSound("sfx/deep_freed", "chord", 0, _distTo(s.xWu, s.yWu), g)
                    _deepSound("chord")
                }
            }
            if (run.path.length > 0) {
                let p = run.path[0], dx = p.x - s.footXWu, dy = p.y - s.footYWu
                let d = Math.hypot(dx, dy), stepWu = cfg.leaveSpeed * dt
                s.walking = true
                if (Math.abs(dx) > 0.02) s.facing = dx > 0 ? 1 : -1
                if (d <= stepWu) {
                    s.footXWu = p.x
                    s.footYWu = p.y
                    run.path.shift()
                } else {
                    s.footXWu += dx / d * stepWu
                    s.footYWu += dy / d * stepWu
                }
            } else {
                s.walking = false
            }
            run.leave += dt
            if (run.leave > cfg.fadeAfter) s.fade = Math.max(0, 1 - (run.leave - cfg.fadeAfter) / cfg.fade)
            if (s.fade <= 0) {
                s.gone = true
                s.walking = false
                s.saying = ""
                delete _deepRuns[s.cell]
                _deepEvent(s, "gone")
                console.log("[Game] The", s.kind, "from before", s.cell, "is gone toward the exit")
            }
        }
    }
    // Host: the travellers of the deep that go on in its level and how,
    // for every node
    function _publishDeep() {
        if (!session.connected || !session.isHost || deepRoomActive || levelType !== "dungeon") return
        let out = {}
        for (let s of deepTravellers)
            if (s.outcome !== "") out[s.cell] = s.outcome
        session.publishDeepTravellers({ seed: session.runSeed, level: levelIndex, travellers: out })
    }
    // The host's travellers that go on in the level: each still here goes
    // on as the host decided; quiet when the level was just built
    function _applyDeep(val, quiet) {
        if (!val || !session.connected || session.isHost || levelType !== "dungeon") return
        if (val.seed !== session.runSeed || val.level !== levelIndex) return
        for (let cell in val.travellers) {
            let s = deepTravellerAt(cell)
            if (s) _deepOutcome(s, val.travellers[cell], quiet)
        }
    }
    readonly property var _sessionDeep: session.deepTravellers
    on_SessionDeepChanged: _applyDeep(_sessionDeep)

    // The pouch: a gem into it
    function addGem(gem) {
        if (!player) return
        player.pouch = player.pouch.concat([{ shape: gem.shape, value: gem.value }])
        console.log("[Game] A", gem.shape, "worth", gem.value, "into the pouch,", player.pouch.length, "gems in it")
    }
    // The gems of a pouch per shape, in the table's order and only those
    // it holds: [{shape, color, count}]
    function pouchCounts(pouch) {
        let out = []
        for (let g of Balance.deep.shapes) {
            let n = (pouch || []).filter(x => x.shape === g.shape).length
            if (n > 0) out.push({ shape: g.shape, color: g.color, count: n })
        }
        return out
    }
    function pouchWorth(pouch) {
        return (pouch || []).reduce((a, g) => a + g.value, 0)
    }
    // A pouch as text and back, "shape:value,shape:value", for the network
    function pouchText(pouch) {
        return (pouch || []).map(g => g.shape + ":" + g.value).join(",")
    }
    function pouchOf(text) {
        if (!text) return []
        return String(text).split(",").map(t => {
            let p = t.split(":")
            return { shape: p[0], value: Number(p[1]) }
        })
    }

    // The smith buys the gems: his ware while the pouch holds any, the
    // whole pouch for its worth
    function gemWare() {
        if (!player || player.pouch.length === 0) return null
        let n = player.pouch.length
        return { id: "gems", sell: true, price: pouchWorth(player.pouch),
                 label: "Sell your " + (n === 1 ? "gem" : n + " gems") }
    }
    // The innkeeper buys the fish: his ware while the creel holds any, the
    // whole creel for the kinds' gold
    function fishWare() {
        if (!player || player.creel.length === 0) return null
        let n = player.creel.length
        let price = player.creel.reduce((s, f) => s + Balance.fishing.kinds[f.kind].gold, 0)
        return { id: "fish", sell: true, price: price,
                 label: "Sell your " + (n === 1 ? "fish" : n + " fish") }
    }
    function sellFish() {
        let offer = fishWare()
        if (!offer || player.fallen) return false
        player.gold += offer.price
        player.creel = []
        dialoguePanel.note = "Fresh from the pond? They'll go in the pan tonight. " + offer.price + " gold."
        dialoguePanel.wares = _offered(dialoguePanel.wares)
        Qt.callLater(_clink)
        return true
    }
    // The cave cat takes a fish (E, within Balance.fishing.catReach): the
    // smallest in the creel; it eats and purrs
    function feedCat() {
        if (!player || !campCat || player.creel.length === 0) return false
        let c = _knightCentre()
        if (Math.hypot(campCat.xWu - c.x, campCat.yWu - c.y) > Balance.fishing.catReach + campCat.sizeWu / 2)
            return false
        let creel = player.creel.slice(), at = 0
        for (let i = 1; i < creel.length; i++) if (creel[i].size < creel[at].size) at = i
        let fish = creel.splice(at, 1)[0]
        player.creel = creel
        campCat.feed(Balance.fishing.kinds[fish.kind].color)
        spawnDamageNumber(campCat.xWu, campCat.yWu + 0.5, "*purrs*", "#E8D8B0")
        purrSound.play()
        logSound("sfx/cat_purr", "purr", 0, _distTo(campCat.xWu, campCat.yWu), 1)
        return true
    }
    SfxPlayer {
        id: purrSound
        source: "../sound/sfx/cat_purr.sfx.json"
        volume: muted ? 0 : 0.8 * soundVolume
    }
    function sellGems() {
        let offer = gemWare()
        if (!offer || player.fallen) return false
        player.gold += offer.price
        player.pouch = []
        dialoguePanel.note = "Fine stones, cut clean. " + offer.price + " gold, and fair."
        dialoguePanel.wares = _offered(dialoguePanel.wares)
        Qt.callLater(_clink)
        console.log("[Game] Sold the gems for", offer.price, "gold,", player.gold, "now")
        return true
    }

    // A fallen knight's pouch lies where it fell (PouchDrop): any other
    // knight that walks over it or lifts the fallen one up takes it. In a
    // session the host owns it as it owns the gold: a replicated object
    // every node claims for its own knight, given to the first claim
    Component { id: pouchDropComponent; PouchDrop {} }
    FloorClaims {
        id: pouchClaims
        component: pouchDropComponent
        room: world.room
        link: session
        extra: props => {
            let best = pouchOf(props.gems).reduce((a, g) => !a || g.value > a.value ? g : a, null)
            return { gemColor: best ? gemColorOf(best.shape) : "#F2B33D",
                     pixelPerUnit: Qt.binding(() => world.pixelPerUnit) }
        }
        grantOf: drop => ({ gems: drop.gems })
        take: grant => _takePouch(grant.gems)
        claimOf: objectId => session.claimPouch(objectId)
        despawnOf: objectId => session.despawnPouch(objectId)
        grantTo: (nodeId, grant) => session.grantPouch(nodeId, grant)
    }
    readonly property var pouchDrops: pouchClaims.drops
    // This node's knight fell: its pouch drops where it lies. In a session
    // it leaves the knight once the host laid it on the floor; the gems
    // asked for, until it answers (_pouchDropAnswered)
    property int _pouchDropAsked: 0
    property int pouchDropsRefused: 0
    function _dropPouch() {
        if (!player || player.pouch.length === 0 || (_pouchDropAsked > 0 && session.connected)) return
        _pouchDropAsked = 0
        let c = _knightCentre()
        let props = { xWu: c.x, yWu: c.y, gems: pouchText(player.pouch) }
        console.log("[Game] The pouch drops with", player.pouch.length, "gems at", c.x.toFixed(2), c.y.toFixed(2))
        if (session.connected) {
            _pouchDropAsked = player.pouch.length
            session.dropPouch(Object.assign({ level: levelIndex }, props))
            return
        }
        player.pouch = []
        pouchClaims.make(props)
    }
    function _pouchDropAnswered(ok) {
        let n = _pouchDropAsked
        _pouchDropAsked = 0
        if (!ok) {
            pouchDropsRefused++
            console.log("[Game] The host is on another level: the pouch stays with the knight")
            return
        }
        if (player && n > 0) player.pouch = player.pouch.slice(n)
    }
    // Host: a node's knight dropped its pouch on that level; on another
    // level than the host's it stays with the knight
    function _hostDropPouch(fromId, props) {
        let ok = screen === "game" && levelType === "dungeon" && props.level === levelIndex
        if (ok) session.spawnPouch({ xWu: props.xWu, yWu: props.yWu, gems: props.gems, owner: fromId })
        else console.log("[Game] A pouch dropped on level", props.level, "by", fromId, "- refused")
        session.answerPouchDrop(fromId, ok)
    }
    // Each step: a pouch this node's knight stands on is its, or claimed
    // from the host in a session
    function _pickUpPouches() {
        if (!player || player.fallen || pouchDrops.length === 0) return
        let c = _knightCentre()
        pouchClaims.claimNear(c.x, c.y, Balance.deep.pouchReach)
    }
    // This node's knight lifted that node's knight up: its pouch too
    function _claimPouchesOf(nodeId) {
        for (let drop of pouchDrops.slice())
            if (drop && drop.owner === nodeId) pouchClaims.claim(drop)
    }
    function _takePouch(gems) {
        if (!player) return
        let got = pouchOf(gems)
        player.pouch = player.pouch.concat(got)
        spawnDamageNumber(player.xWu, player.yWu, "+" + got.length + (got.length === 1 ? " gem" : " gems"), "#E8B83A")
        Qt.callLater(_clink)
        console.log("[Game] Took a pouch of", got.length, "gems,", player.pouch.length, "in this one now")
    }

    // The dojo's deep scenario: a walled room with a vein in the middle of
    // its north wall, the gem of the scenario's depth, the knight right
    // below it, in reach, the vein's spawn hole in the same wall, a miner
    // and a lost traveller before its rock face, and a special beside
    // them
    function enterDeepRoom() {
        console.log("[Game] Entering the deep room")
        clearDungeon()
        deepRoomActive = true
        let size = 11
        let ox = Math.floor((gridWidth - size) / 2), oy = Math.floor((gridHeight - size) / 2)
        let gx = ox + Math.floor(size / 2), gy = oy + size
        let a = _buildArena(size, [gx + "," + gy])
        placeVein(gx, gy)
        // Its spawn hole on the nearest free spot gap cells or more off
        // the vein, in sight of the knight
        for (let k = Balance.deep.hole.gap; k < size; k++) {
            let hx = [gx + k, gx - k].find(x => _isFace(x, gy) && !_torchCells[x + "," + gy])
            if (hx === undefined) continue
            placeHole(hx, gy, [gx + "," + gy])
            break
        }
        // A miner and a lost traveller before the vein's rock face, one
        // each side of it
        let hole = holes.length > 0 ? holes[0].cell : ""
        placeDeepTraveller(gx - 1, gy, "miner", [gx + "," + gy], hole, 0)
        placeDeepTraveller(gx + 1, gy, "lost", [gx + "," + gy], hole, 0)
        // And a special beside the lost one: the first not yet with the
        // camps, else the first (issue #159)
        let sp = campFreed.candidates()[0] || Balance.deep.specials[0]
        placeDeepTraveller(gx + 2, gy, sp.kind, [gx + "," + gy], hole, 0, sp.id)
        spawnPlayer((gx + 0.5) * cellSize - 0.5, gy * cellSize - 0.4)
        _bindKnight()
    }

    // --- Fight Room ---
    // lineup is who stands in it, as Balance.spawn.fightRoom; its roster
    // (fightRoomRoster) when left out
    function enterFightRoom(lineup) {
        console.log("[Game] Entering fight room")
        clearDungeon()
        _fightLineup = lineup || null
        fightRoomActive = true
        let a = _buildArena(15)

        // Spawn player at center
        let cx = (a.ox + a.size / 2) * cellSize
        let cy = (a.oy + a.size / 2) * cellSize
        _fightRoomCx = cx
        _fightRoomCy = cy
        spawnPlayer(cx, cy)
        _bindKnight()

        // Spawn the fight room's enemies
        _spawnFightRoomEnemies()
    }

    // A walled square room of size cells in the middle of the grid, all of
    // it explored, with its floor, walls, torches and motes: {ox, oy, size},
    // its lower left cell and its size
    function _buildArena(size, rockCells) {
        let ox = Math.floor((gridWidth - size) / 2)
        let oy = Math.floor((gridHeight - size) / 2)

        // Initialize grid and carve room
        initializeGrid()
        initExploredCells()
        for (let y = oy; y < oy + size; y++)
            for (let x = ox; x < ox + size; x++) {
                grid[y][x] = cellRoom
                exploredCells[y][x] = true
            }

        // Build walls and floor
        let floorObj = floorComponent.createObject(world.room, {
            xWu: 0, yWu: yWuMax, widthWu: xWuMax, heightWu: yWuMax,
            pixelPerUnit: Qt.binding(() => world.pixelPerUnit),
            fx: Qt.binding(() => world.fx),
            style: levelType === "village" && !fightRoomActive ? "earth" : "stone",
            seed: (levelIndex * 0.137) % 1
        })
        dungeonObjects.push(floorObj)
        createMergedWalls()
        createBoundaryWalls()
        createWallFaces()
        createWallRims()
        updateOccluders()
        spawnMotes()
        rooms = [{x: ox, y: oy, w: size, h: size}]
        placeRockFaces(rockCells || [])
        placeRoomTorches(createRng(7))
        return { ox: ox, oy: oy, size: size }
    }

    // The keys and the mouse, or a pad, steer the knight, and the camera
    // follows it
    function _bindKnight() {
        if (!player) return
        player.moveX = Qt.binding(() => knightMoveX)
        player.moveY = Qt.binding(() => knightMoveY)
        player.mouseScreenX = Qt.binding(() => mouseInput.mouseX)
        player.mouseScreenY = Qt.binding(() => mouseInput.mouseY)
        player.padAim = Qt.binding(() => knightPad.aiming)
        player.padAimAngle = Qt.binding(() => knightPad.aimAngle)
        player.playerScreenX = Qt.binding(() => playerScreenX)
        player.playerScreenY = Qt.binding(() => playerScreenY)
        gameCamera.target = player
    }

    // The fight room fills again Balance.spawn.fightRoomRespawn seconds
    // after its last enemy fell, on the physics clock: a pause holds it,
    // and so does a bench between the steps it runs
    property real _fightRoomEmptyFor: 0
    function _stepFightRoom(dt) {
        if (!fightRoomActive || !player) { _fightRoomEmptyFor = 0; return }
        for (let e of enemies)
            if (e && e.destroyed === false) { _fightRoomEmptyFor = 0; return }
        _fightRoomEmptyFor += dt
        if (_fightRoomEmptyFor < Balance.spawn.fightRoomRespawn - 1e-6) return
        _fightRoomEmptyFor = 0
        enemies = []
        _spawnFightRoomEnemies()
        console.log("[Game] Fight room: respawned enemies")
    }

    // Who stands in the fight room (as Balance.spawn.fightRoom); a dojo
    // eval can set it to try a fight against one enemy
    property var fightRoomRoster: Balance.spawn.fightRoom
    property var _fightLineup: null
    function _spawnFightRoomEnemies() {
        let lineup = _fightLineup || fightRoomRoster
        // The dojo's boss room: the fight room is the Warden's, no gates
        if (lineup.some(e => e.type === "warden"))
            bossFight.beginArena(rooms[0], bossAppearance(depth))
        for (let e of lineup)
            spawnEnemy(_fightRoomCx + e.dx, _fightRoomCy + e.dy, e.tier, e.type)
    }

    function exitFightRoom() {
        console.log("[Game] Exiting fight room")
        fightRoomActive = false
        clearDungeon()
        generateDungeon()
    }

    // --- Dojo scenarios: land a reload directly in the scene under test ---
    // A fixed seed keeps the layout identical across reloads, so before/after
    // captures compare the same room.
    readonly property int scenarioSeed: 424242
    // "features" is the dungeon with every feature kind at its showcase
    // count (Balance.dungeon), to try a kind right after a reload
    // "deep" is a walled room with a vein in its north wall and the knight
    // in reach of it, its gem the depth's (Balance.deep.shapes), its spawn
    // hole, a miner and a lost traveller before its rock face and a special
    // "flow" and "duel" are the fight room with the pacing bench's rooms
    // (Balance.pacing): fodder only, and a room's lead alone, a grunt;
    // "guardianduel" the same with a guardian lead (Balance.pacing
    // .guardianDuel), "spitterduel" with a spitter lead (.spitterDuel),
    // "ballduel" with a slinger lead (.ballDuel, issue #322), "watchduel"
    // with a grunt lead that watches its fodder fight first (.watchDuel,
    // issue #366)
    // "boss" is the fight room with the Hollow Warden alone (Balance.pacing
    // .boss), "bossroom" the dungeon at the boss depth's danger with the
    // knight at the Warden's door (Balance.boss)
    function scenarios() { return ["dungeon", "village", "fight", "flow", "duel", "guardianduel", "spitterduel", "ballduel", "watchduel", "boss", "bossroom", "features", "deep"] }
    // atDanger (0 when left out) is the danger the dungeon, the village or
    // the fight room is at: its depth and, after the point, its position
    // in the depth's range, e.g. applyScenario("dungeon", 4.8) through eval
    // for a dungeon high in depth 4's range. A whole number is the bottom.
    // seed (scenarioSeed when left out) is the run's seed it is built on
    function applyScenario(name, atDanger, seed) {
        _scenario = name
        let dg = Math.max(0, Number(atDanger) || 0)
        let d = Math.floor(dg)
        // The Warden's room is in a boss dungeon: the first at or past d
        if (name === "bossroom")
            while (!isBossDepth(d)) { d++; dg++ }
        _setDanger(Math.min(Balance.danger.top, dg - d), dg - d)
        _setKnights(knightsNow())
        muted = true
        masterSeed = seed === undefined ? scenarioSeed : seed
        if (player) clearDungeon()
        master = null
        featureShowcase = name === "features"
        fallen = false
        fightRoomActive = false
        // Generate before leaving the title: with a player in place,
        // _tryStartGame() does not build a second level on top.
        let type = name === "village" ? "village" : "dungeon"
        // Landing at a depth is no descent past the record: no banner
        recordPassed = true
        levelIndex = levelIndexOf(d, type)
        levelType = type
        _startLevelSound()
        _startRunRecord()
        if (name === "fight")
            enterFightRoom()
        else if (name === "flow" || name === "duel" || name === "boss")
            enterFightRoom(Balance.pacing[name])
        else if (name === "guardianduel")
            enterFightRoom(Balance.pacing.guardianDuel)
        else if (name === "spitterduel")
            enterFightRoom(Balance.pacing.spitterDuel)
        else if (name === "ballduel")
            enterFightRoom(Balance.pacing.ballDuel)
        else if (name === "watchduel")
            enterFightRoom(Balance.pacing.watchDuel)
        else if (name === "bossroom") {
            generateDungeon()
            toBossDoor()
        }
        else if (name === "deep")
            enterDeepRoom()
        else if (name === "village")
            generateVillage()
        else
            generateDungeon()
        screen = "game"
        minimap.requestPaint()
        world.forceActiveFocus()
    }
    // The level type's music and ambience, as a game started from the
    // title plays them: a level type the game was in already starts none
    function _startLevelSound() {
        if (levelType === "village") { villageAmbience.start(); villageMusic.start() }
        else { dungeonAmbience.start(); dungeonMusic.start() }
    }

    // --- A reload in the dojo keeps the fight (issue #385) ---
    // The dojo reloads the game on every save of its code. The game keeps
    // its part of the scene's state (Clayground's SceneState, "game"): the
    // run as the session describes it (runNow), which room of the level
    // it is in, the knight - what it carries, its place and its record of
    // the level -, every enemy still standing as it describes itself
    // (Enemy.describe), the Warden's fight and the positions of the
    // level's random numbers. After the reload it builds that level and
    // that room again and makes the knight and the enemies again under
    // their names; the world's part (ClayWorld2d) then puts each of them
    // where it stood, at the speed it had. A reload asked for with fresh
    // starts the scenario from its beginning; one into another scenario
    // lands in that one. Nothing is kept in a session, which ends with
    // the scene, outside a run, nor with the knight down
    // The scenario applied last in this scene, "" for none
    property string _scenario: ""
    // Whether the game's part came back in this scene's restore
    property bool _restored: false
    readonly property var _recordKeys: ["damageDealt", "damageTaken", "parries", "blocks", "perfectBlocks",
        "ripostes", "crushed", "whirlwinds", "whirlHits", "stuns", "stunFrozen", "stunInterrupted", "bolts",
        "boltHits", "strongSpecials", "shotsBack", "shotBackHits", "ballsBack", "ballsAimed", "ballBackHits",
        "kills", "chains", "longestChain", "chainBlows", "chainExtra", "chainPeak", "deaths", "lifts",
        "lifted", "seconds", "clearSeconds"]
    SceneState {
        name: "game"
        save: () => world._keepState()
        load: (s) => world._putState(s)
    }
    function _keepState() {
        if (screen !== "game" || !player || fallen || session.connected) return null
        let record = {}
        for (let k of _recordKeys) record[k] = fightRecord[k]
        return {
            scenario: _scenario,
            run: runNow(),
            room: { fight: fightRoomActive ? (_fightLineup || fightRoomRoster) : null,
                    deep: deepRoomActive, showcase: featureShowcase },
            knight: { carries: knightCarries(), xWu: player.xWu, yWu: player.yWu,
                      facingAngle: player.facingAngle, record: record },
            runRecord: { kills: runKills, seconds: runSeconds, secrets: runSecrets,
                         startRecord: runStartRecord, passed: recordPassed },
            physicsSeconds: physicsSeconds,
            enemies: enemies.filter(e => e && e.destroyed === false).map(e => e.describe()),
            enemySerial: _enemySerial,
            rng: { level: rng ? rng.position() : null, attack: _attackRng ? _attackRng.position() : null },
            boss: bossFight.keep()
        }
    }
    function _putState(s) {
        _restored = false
        if (!s || !s.run || session.connected) return
        if (_scenario !== "" && s.scenario !== _scenario) {
            console.log("[Game] Reloaded into the scenario", _scenario, "- the run in", s.scenario || "none", "is not kept")
            return
        }
        clearDungeon()
        _takeRun(s.run)
        _scenario = s.scenario
        menuOpen = false
        knightPanelOpen = false
        fallen = false
        partyFallen = false
        resetting = false
        fightRoomActive = false
        featureShowcase = s.room.showcase === true
        recordPassed = true
        if (s.room.fight) enterFightRoom(s.room.fight)
        else if (s.room.deep) enterDeepRoom()
        else if (levelType === "village") generateVillage()
        else generateDungeon()
        // A dungeon built sets where the next one stands; the run says it
        _setDanger(s.run.pos, s.run.next)
        // The enemies the level was built with make way for those that stood
        for (let e of enemies.slice()) {
            if (!e || e.destroyed) continue
            e.objectName = ""
            e.destroyed = true
            try { e.destroy() } catch(err) {}
        }
        enemies = []
        _enemyById = ({})
        bossFight.restore(s.boss)
        let k = s.knight
        _giveKnight(k.carries)
        if (player) {
            player.xWu = k.xWu
            player.yWu = k.yWu
            player.facingAngle = k.facingAngle
        }
        for (let key of _recordKeys) if (k.record[key] !== undefined) fightRecord[key] = k.record[key]
        runKills = s.runRecord.kills
        runSeconds = s.runRecord.seconds
        runSecrets = s.runRecord.secrets
        runStartRecord = s.runRecord.startRecord
        recordPassed = s.runRecord.passed
        physicsSeconds = s.physicsSeconds
        _enemySerial = Math.max(_enemySerial, s.enemySerial)
        for (let d of s.enemies) {
            let e = _makeEnemy(d.props)
            if (e) e.restore(d)
        }
        if (s.rng.level !== null) rng = createRng(s.rng.level)
        _attackRng = s.rng.attack !== null ? createRng(s.rng.attack) : null
        // A level built again has no descent intro
        introLevel = -1
        _startLevelSound()
        screen = "game"
        revealAroundPlayer()
        snapCamera()
        minimap.requestPaint()
        world.forceActiveFocus()
        _restored = true
        console.log("[Game] Back where the reload found the run: level", levelIndex,
                    fightRoomActive ? "fight room" : levelType, "knight HP", player ? player.hp : -1,
                    "enemies", enemies.length)
    }
    // The scene's state for the dojo's reload: every part's, the world's
    // with only the entities the game makes again - the knight and the
    // enemies -, so no other entity takes a place kept for one of them
    // (a game-side workaround: Clayground's world keeps an entity by its
    // objectName, which the game's critters, shots and travellers share)
    function viewState() {
        let s = Clayground.captureState()
        let w = s[stateName]
        if (w && w.entities) {
            let names = enemies.filter(e => e && e.destroyed === false).map(e => e.objectName)
            if (player) names.push(player.objectName)
            let kept = {}
            for (let n of names) if (w.entities[n] !== undefined) kept[n] = w.entities[n]
            w.entities = kept
        }
        return s
    }
    // The game's part first, which makes the knight and the enemies again,
    // then the others, the world's among them; the world's only when the
    // game's came back. A part that failed fails the call, so the dojo
    // reports the restore as failed
    function applyViewState(s) {
        if (!s || typeof s !== "object") return
        let rest = Object.assign({}, s)
        delete rest.game
        let gameOk = Clayground.applyState({ game: s.game })
        if (!_restored) delete rest[stateName]
        let restOk = Clayground.applyState(rest)
        if (!gameOk || !restOk)
            throw new Error("the reload's state did not all come back:"
                            + (gameOk ? "" : " the game's part failed")
                            + (restOk ? "" : " another part failed"))
    }

    // The level's attack rolls - whether a tough enemy winds up a crushing
    // blow - from the run's seed and the level, so a seed plays the same
    // fight; only where the AI runs. Seeded anew with each level
    property var _attackRng: null
    function rollAttack() {
        if (!_attackRng) _attackRng = createRng(levelSeedNow() ^ 0x6372)
        return _attackRng()
    }

    // --- Seeded PRNG (mulberry32) ---
    // Its position can be read, rand.position(), and createRng(position)
    // goes on from there with the same numbers: a reload in the dojo keeps
    // the run's numbers going (issue #385)
    function createRng(seed) {
        let s = seed | 0
        let rand = function() {
            s = (s + 0x6D2B79F5) | 0
            var t = Math.imul(s ^ (s >>> 15), 1 | s)
            t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
            return ((t ^ (t >>> 14)) >>> 0) / 4294967296
        }
        rand.position = () => s
        return rand
    }

    function deriveSeed(master, index) {
        return (master * 2654435761 + index * 2246822519) | 0
    }

    // --- Line-of-sight (Bresenham on grid) ---
    function hasLineOfSight(x1Wu, y1Wu, x2Wu, y2Wu) {
        if (doors.length > 0 && _shutBetween(x1Wu, y1Wu, x2Wu, y2Wu)) return false
        let gx0 = Math.floor(x1Wu / cellSize)
        let gy0 = Math.floor(y1Wu / cellSize)
        let gx1 = Math.floor(x2Wu / cellSize)
        let gy1 = Math.floor(y2Wu / cellSize)

        let dx = Math.abs(gx1 - gx0)
        let dy = Math.abs(gy1 - gy0)
        let sx = gx0 < gx1 ? 1 : -1
        let sy = gy0 < gy1 ? 1 : -1
        let err = dx - dy

        while (true) {
            if (gx0 < 0 || gx0 >= gridWidth || gy0 < 0 || gy0 >= gridHeight)
                return false
            if (grid[gy0][gx0] === cellWall)
                return false
            if (gx0 === gx1 && gy0 === gy1)
                return true
            let e2 = 2 * err
            if (e2 > -dy) { err -= dy; gx0 += sx }
            if (e2 < dx)  { err += dx; gy0 += sy }
        }
    }

    // --- Paths on the grid: Clayground's GridPathfinder (issue #127) ---
    // The pathfinder holds the grid's walls and the breakables still
    // standing as blocked. It is fed the grid turned half a turn: its
    // neighbour order is then the one of the game's own A* it replaced, so
    // a seed takes the same paths and the fight bench the same numbers
    GridPathfinder { id: pathfinder }
    // The grid the pathfinder was filled from; another one fills it anew
    property var _pathGrid: null
    function _pathCell(gx, gy) {
        return { x: gridWidth - 1 - gx, y: gridHeight - 1 - gy }
    }
    function _syncPathfinder() {
        if (_pathGrid === grid) return
        let data = new Array(gridWidth * gridHeight)
        for (let gy = 0; gy < gridHeight; gy++)
            for (let gx = 0; gx < gridWidth; gx++) {
                let c = _pathCell(gx, gy)
                data[c.y * gridWidth + c.x] = grid[gy][gx] === cellWall
                    || _propCells[gy * gridWidth + gx] ? 1 : 0
            }
        pathfinder.columns = gridWidth
        pathfinder.rows = gridHeight
        pathfinder.walkableData = data
        _pathGrid = grid
    }
    // Whether the pathfinder takes cell (gx, gy) as walkable, once filled
    function _setPathCell(gx, gy, walkable) {
        if (_pathGrid !== grid) return
        let c = _pathCell(gx, gy)
        pathfinder.setWalkable(c.x, c.y, walkable)
    }
    function _blockedCell(gx, gy) {
        return grid[gy][gx] === cellWall || _propCells[gy * gridWidth + gx] === true
    }
    // The cells from (sx, sy) to (ex, ey), [{x, y}] in grid cells; a
    // breakable on either end is no obstacle. shut: the closed doors
    // between are, as rock
    function _cellPath(sx, sy, ex, ey, shut) {
        _syncPathfinder()
        let ends = [[sx, sy], [ex, ey]].filter(c => _blockedCell(c[0], c[1]))
        for (let c of ends) _setPathCell(c[0], c[1], true)
        let closed = (shut ? doors.filter(d => d.shut) : []).map(d => d.cell.split(",").map(Number))
                         .filter(c => !(c[0] === sx && c[1] === sy) && !(c[0] === ex && c[1] === ey))
        for (let c of closed) _setPathCell(c[0], c[1], false)
        let a = _pathCell(sx, sy), b = _pathCell(ex, ey)
        let path = pathfinder.findPath(a.x, a.y, b.x, b.y)
        for (let c of ends) _setPathCell(c[0], c[1], false)
        for (let c of closed) _setPathCell(c[0], c[1], true)
        return path.map(c => ({ x: gridWidth - 1 - c.x, y: gridHeight - 1 - c.y }))
    }
    // The cells from (sx, sy) to (ex, ey) with a closed door as
    // doorPathCost cells more. GridPathfinder knows walkable or not, no
    // cost (clayground#423): the way through the closed doors is taken
    // unless the way around them is no longer than it and their cost
    function _costPath(sx, sy, ex, ey) {
        let path = _cellPath(sx, sy, ex, ey, false)
        let shut = path.filter(c => doorShut(c.x + "," + c.y)).length
        if (shut === 0) return path
        let around = _cellPath(sx, sy, ex, ey, true)
        return around.length > 0 && around.length <= path.length + shut * Balance.dungeon.doorPathCost
            ? around : path
    }
    // The way from one point to another in wu, cell centres as waypoints;
    // [] when there is none
    function findPath(x1Wu, y1Wu, x2Wu, y2Wu) {
        let sx = Math.floor(x1Wu / cellSize)
        let sy = Math.floor(y1Wu / cellSize)
        let ex = Math.floor(x2Wu / cellSize)
        let ey = Math.floor(y2Wu / cellSize)

        // Clamp to grid
        sx = Math.max(0, Math.min(gridWidth - 1, sx))
        sy = Math.max(0, Math.min(gridHeight - 1, sy))
        ex = Math.max(0, Math.min(gridWidth - 1, ex))
        ey = Math.max(0, Math.min(gridHeight - 1, ey))

        // Snap start/end to nearest walkable cell if on a wall
        function snapToWalkable(cx, cy) {
            if (grid[cy][cx] !== cellWall) return {x: cx, y: cy}
            let dirs = [[0,1],[0,-1],[1,0],[-1,0],[1,1],[1,-1],[-1,1],[-1,-1]]
            for (let d of dirs) {
                let nx = cx + d[0], ny = cy + d[1]
                if (nx >= 0 && nx < gridWidth && ny >= 0 && ny < gridHeight
                    && grid[ny][nx] !== cellWall)
                    return {x: nx, y: ny}
            }
            return null
        }
        let s = snapToWalkable(sx, sy)
        let e = snapToWalkable(ex, ey)
        if (!s || !e) return []
        return _costPath(s.x, s.y, e.x, e.y).map(c => Qt.point(c.x * cellSize + cellSize / 2,
                                                             c.y * cellSize + cellSize / 2))
    }

    // --- Screen Overlays ---

    // Esc menu (over the dungeon, under the fallen screen)
    Loader {
        id: pauseLoader
        anchors.fill: parent
        z: 4400
        active: menuOpen && screen === "game" && !fallen
        sourceComponent: Component {
            PauseMenu {
                visible: !world.controlInputOpen
                inSession: session.connected
                pad: world.padInUse
                padLabels: world.padLabels
                muteKey: controlTable.key("mute")
                musicVolume: world.musicVolume
                soundVolume: world.soundVolume
                duelPace: world.playedDuelPace
                paceByHost: session.connected && !session.isHost
                onVolumeSet: (which, value) => world.setVolume(which, value)
                onDuelPaceSet: (name) => world.setDuelPace(name)
                onResume: world.closeMenu()
                onToTitle: world.backToTitle()
                onControlInput: world.openControlInput()
            }
        }
    }

    // Fallen screen (over the dungeon, under the title)
    Loader {
        id: fallenLoader
        anchors.fill: parent
        z: 4500
        active: fallen && screen === "game"
        sourceComponent: Component {
            FallenScreen {
                pad: world.padInUse
                padLabels: world.padLabels
                depth: world.depth
                kills: world.runKills
                secrets: world.runSecrets
                seconds: world.runSeconds
                recordLine: world.recordLine
                freedLine: campFreed.tonightLine
                joinedLine: campFreed.joinedLine
                newRecord: world.recordPassed
                runs: world.sessionRuns
                canGoAgain: !session.connected || (world.partyFallen && session.isHost)
                waitsForHost: session.connected && world.partyFallen && !session.isHost
                partyFights: session.connected && !world.partyFallen
                partyFallen: world.partyFallen
                onGoAgain: world.newRun()
                onBackToTitle: world.backToTitle()
            }
        }
    }

    // Title screen (covers everything when active)
    Loader {
        id: titleLoader
        anchors.fill: parent
        z: 5000
        active: screen === "title"
        sourceComponent: Component {
            TitleScreen {
                pad: world.padInUse
                padLabels: world.padLabels
                muted: world.muted
                musicVolume: world.musicVolume
                soundVolume: world.soundVolume
                message: world.titleMessage
                padLine: padNotice.titleLine
                recordLine: world.recordLine
                freedLine: campFreed.tonightLine
                joinedLine: campFreed.joinedLine
                dungeonMaster: world.dungeonMaster
                onDungeonMasterToggled: world.setDungeonMaster(!world.dungeonMaster)
                covered: world.controlInputOpen
                onSinglePlayerSelected: screen = "game"
                onMultiplayerSelected: screen = "lobby"
                onControlInputSelected: world.openControlInput()
            }
        }
    }

    // The Control Input page (over the pause menu and the title, under the
    // dungeon master's panel)
    Loader {
        id: controlInputLoader
        anchors.fill: parent
        z: 5100
        active: world.controlInputOpen
        sourceComponent: Component {
            ControlInputPage {
                controls: controlTable
                inSession: session.connected
                pad: world.padInUse
                padLabels: world.padLabels
                padLabel: b => knightPad.label(b)
                padTaking: knightPad.takingPad
                gamepads: gameCtrl.gamepads
                gamepad: gameCtrl.gamepad
                muteKey: controlTable.key("mute")
                onKeyUsed: knightPad.keyboardUsed()
                onClosed: world.closeControlInput()
            }
        }
    }

    // A joiner while the host's dungeon master panel is up, in the lobby,
    // the village or on the fallen screen: the next dungeon is coming
    Rectangle {
        objectName: "masterWaitNote"
        z: 5650
        visible: session.mastering && !session.isHost
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 24
        width: waitText.implicitWidth + 32
        height: waitText.implicitHeight + 16
        radius: 6
        color: "#CC08070C"
        border.color: "#E0B060"
        border.width: 1
        Text {
            id: waitText
            anchors.centerIn: parent
            text: "The dungeon master prepares the next dungeon\u2026"
            color: "#E0B060"
            font.pixelSize: 16
            font.italic: true
        }
    }

    // A gamepad connects or leaves: a notice with its name over every
    // screen (issue #219)
    PadNotice {
        id: padNotice
        anchors.fill: parent
        z: 5700
        controller: gameCtrl
    }

    // The dungeon master's panel (over the lobby and the fallen screen)
    Loader {
        id: masterLoader
        anchors.fill: parent
        z: 5600
        active: world.masterOpen
        sourceComponent: Component {
            DungeonMasterPanel {
                pad: world.padInUse
                padLabels: world.padLabels
                muteKey: controlTable.key("mute")
                depth: world.masterAsk ? world.depthOf(world.masterAsk.index) : 0
                rows: world.masterAsk ? world.masterRows() : []
                preview: world.masterPreview
                note: world.masterNote
                settingsJson: world.masterSettingsJson()
                cellWall: world.cellWall
                cellSize: world.cellSize
                onTurned: (key, steps) => world.masterTurn(key, steps)
                onUnset: (key) => world.masterUnset(key)
                onGenerate: world.masterGenerate()
                onGo: world.masterGo()
                onCopied: world.masterNote = "Settings copied"
                onPasted: (text) => world.masterPaste(text)
            }
        }
    }
}
