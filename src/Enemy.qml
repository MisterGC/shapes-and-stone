import QtQuick
import Box2D
import Clayground.Physics
import Clayground.Behavior
import Clayground.Network

PhysicsItem {
    id: enemy
    // Its own name, "enemy-<n>", Game gives it as it makes it: the 2D
    // world keeps a named entity's place and speed across a reload (issue
    // #385). What it is, the knight's blows and the shots ask isEnemy
    objectName: "enemy"
    readonly property bool isEnemy: true

    property var gameWorld: null

    Component.onCompleted: {
        console.log("[Enemy] Created - xWu:", xWu, "yWu:", yWu)
        _spawnXWu = xWu
        _spawnYWu = yWu
    }

    property bool destroyed: false

    // In a session the host runs every enemy and the other nodes show it
    // (issue #13): objectId is its replicated object, network the session's
    // Network, and remote is true where another node runs its AI. A remote
    // enemy is moved by the host's states and passes this node's knight's
    // blows on to the host.
    property string objectId: ""
    property var network: null
    property bool remote: false
    // How far in the past a remote enemy is shown, in ms
    readonly property real renderDelayMs: replica.interpolator.effectiveDelayMs
    // The AI thinks here: only where the enemy is not remote
    readonly property bool thinks: aiTimer.running

    // The host sends a state when one of these changes; a remote enemy
    // renders them in the past by the delay the interpolator sizes from
    // the jitter it sees (autoDelay), as RemotePlayer does; the stop and
    // settle copies of an enemy that stands and is hit no longer stretch
    // it (clayground#374). An enemy that stops dead (a lunge lands, a
    // stagger) stops in place on the other screens: clayground sends its
    // last state once more right after the stop.
    ReplicatedObject {
        id: replica
        network: enemy.network
        objectId: enemy.objectId
        properties: ["xWu", "yWu", "aiState", "facingAngle", "hp", "parryWindow", "targetId",
                     "windUpLength", "lead", "stance", "opening", "stringName", "feintHold",
                     "windUps", "phase", "dormant"]
        interpolate: true
        interpolator.autoDelay: true
        // HP switches with its state, never blended between two of the
        // host's (clayground#368); so do a wind-up's length, a lead's
        // stance, a feint's hold and the count of wind-ups, and the
        // Warden's phase
        steppedProperties: ["hp", "windUpLength", "stance", "feintHold", "windUps", "phase"]
        interpolator.angleKeys: ["facingAngle"]
    }

    // What it is and how it stands, as a session has it: the properties
    // Game spawns it with (spawnKeys) and those the host sends every
    // screen (the replica's), with its name and its room. A reload in the
    // dojo keeps it (issue #385): Game makes it again from the description
    // less what belongs to an attack under way (attackKeys) - an enemy in
    // the middle of one goes for the knight anew, and a lead's opening or
    // string ends - and the world puts back its place and speed
    readonly property var spawnKeys: ["xWu", "yWu", "widthWu", "heightWu", "hp", "maxHp", "atk", "def",
                                      "tier", "enemyType", "fromHole", "tempo", "cracks"]
    readonly property var attackKeys: ["aiState", "parryWindow", "windUpLength", "opening", "stringName",
                                       "feintHold"]
    readonly property var restStates: ["patrol", "chase", "watch", "circle", "kite", "idle"]
    function describe() {
        let props = { objectName: objectName }
        for (let k of spawnKeys.concat(replica.properties))
            if (attackKeys.indexOf(k) < 0) props[k] = enemy[k]
        return { props: props, aiState: aiState, roomIndex: roomIndex, awake: _awake, waved: _waved,
                 spawnXWu: _spawnXWu, spawnYWu: _spawnYWu }
    }
    // Made again from d.props (describe()): what it was doing, its room
    // and where it patrols from. A state of an attack under way is the
    // chase; no growl, no step forward, as it stood so before the reload
    function restore(d) {
        roomIndex = d.roomIndex
        _awake = d.awake === true
        _waved = d.waved === true
        _spawnXWu = d.spawnXWu
        _spawnYWu = d.spawnYWu
        let s = restStates.indexOf(d.aiState) >= 0 ? d.aiState : "chase"
        _wasState = s
        aiState = s
    }

    widthWu: 0.8
    heightWu: 0.8
    // A knight's target lock is on it: four arcs round it, each with an arrowhead pointing in, closing
    // in and out slowly
    readonly property bool lockedOn: !!gameWorld && !!gameWorld.player
                                     && gameWorld.player.lockTarget === enemy && !destroyed
    // The one a lock would pick now: the arcs faint, thin and still
    readonly property bool lockPreview: !lockedOn && !!gameWorld
                                        && gameWorld.lockCandidate === enemy && !destroyed
    Canvas {
        id: lockMark
        z: -1
        opacity: enemy.lockedOn ? 1 : enemy.lockPreview ? 0.35 : 0
        onOpacityChanged: requestPaint()
        Behavior on opacity { NumberAnimation { duration: 250 } }
        visible: opacity > 0.01
        width: enemy.width * 3.2; height: enemy.height * 3.2
        anchors.centerIn: parent
        property real pulse: 0
        NumberAnimation on pulse { running: enemy.lockedOn; loops: Animation.Infinite; from: 0; to: 1; duration: 1400 }
        onPulseChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var r = width / 2
            var live = enemy.lockedOn
            var breath = live ? Math.sin(pulse * Math.PI * 2) : 0
            var ring = r * (0.66 - 0.05 * breath)
            var span = 50 * Math.PI / 180
            var head = r * 0.13
            ctx.strokeStyle = "rgba(255, 210, 140, 0.95)"
            ctx.fillStyle = "rgba(255, 210, 140, 0.95)"
            ctx.lineWidth = live ? 2.5 : 1.5
            ctx.lineCap = "round"
            for (var k = 0; k < 4; k++) {
                var mid = Math.PI / 4 + k * Math.PI / 2
                ctx.beginPath()
                ctx.arc(r, r, ring, mid - span / 2, mid + span / 2)
                ctx.stroke()
                if (!live) continue
                // Arrowhead at the arc's middle, pointing at the enemy
                var c = Math.cos(mid), sn = Math.sin(mid)
                var bx = r + c * ring, by = r + sn * ring
                var tx = r + c * (ring - head), ty = r + sn * (ring - head)
                ctx.beginPath()
                ctx.moveTo(tx, ty)
                ctx.lineTo(bx - sn * head * 0.6, by + c * head * 0.6)
                ctx.lineTo(bx + sn * head * 0.6, by - c * head * 0.6)
                ctx.closePath()
                ctx.fill()
            }
        }
    }
    // Where it stands: the centre of its box. Its top-left corner reaches
    // into a wall it is pushed against, its centre does not (issue #184)
    readonly property real centreXWu: xWu + widthWu / 2
    readonly property real centreYWu: yWu - heightWu / 2
    // The centre of a knight's box
    function _centreOf(knight) {
        return Qt.point(knight.xWu + knight.widthWu / 2, knight.yWu - knight.heightWu / 2)
    }
    // Whether it sees the knight, from where it stands to where the
    // knight stands
    function _sees(knight) {
        let c = _centreOf(knight)
        return gameWorld.hasLineOfSight(centreXWu, centreYWu, c.x, c.y)
    }

    // Frozen by a stun, nothing pushes it either: a knight walking into it
    // stops
    bodyType: remote || aiState === "frozen" ? Body.Kinematic : Body.Dynamic
    fixedRotation: true
    gravityScale: 0

    property alias categories: collider.categories
    property alias collidesWith: collider.collidesWith
    property alias sensor: collider.sensor

    // AI target
    property var target: null
    // The node whose knight the target is, the same on every screen; ""
    // without a session or a target
    property string targetId: ""

    // Set by halt() when the knight has fallen: the AI stays idle for good
    property bool halted: false

    // Tier: 0=weak, 1=normal, 2=tough
    property int tier: 1
    // A room's lead (Balance.lead, issue #271): its tough enemy. It takes
    // no knockback and no stagger; its stance, from 1 down to 0, wears
    // under blows and under its strikes a held shield stops, and a parry,
    // a perfect block, a shot sent back or a worn stance breaks it (the
    // Warden's a charged swing into its recovery too): opening is true for
    // the long stagger that follows. In a session the host's lead keeps
    // the stance and every screen shows it
    property bool lead: tier === 2
    property real stance: 1
    property bool opening: false
    // Seconds since a blow last wore the stance; the stance comes back
    // after Balance.lead.regenDelay of them, kept to steps of 1/20 so the
    // host sends a new one only now and then
    property real _stanceRest: 0
    property real _stanceLeft: 1
    // A lead attacks in strings (Balance.lead.strings, issue #272): the
    // beats of the string under way, 1 a strike, 2 a feint, 0 a rest, and
    // the one it is on, -1 between strings. stringName is its name, ""
    // between strings, on every screen. feintHold is the hold of the
    // wind-up under way, 0 for one that is no feint, and windUps counts
    // the wind-ups, so another screen starts a shot's ring anew when the
    // next shot of a string winds up in the same aiState
    property var _string: []
    property int _beat: -1
    property string stringName: ""
    property real feintHold: 0
    property int windUps: 0
    // A blow of a string landed: a lunge ("strike" or "feint") or a shot
    // ("shot"), on beat
    signal struck(int beat, string kind)
    property string enemyType: "grunt"  // "grunt", "guardian", "spitter", "slinger" or "warden"
    // It shoots instead of lunging: it keeps its distance (kite), winds up
    // a shot (aiState "shoot") and its strings are shots
    readonly property bool ranged: enemyType === "spitter" || enemyType === "slinger"
    // The slinger (Balance.ball, issue #322): a lead of iron whose shots
    // are metal balls that bounce off the walls and off a raised shield
    readonly property bool slinger: enemyType === "slinger"
    // The Hollow Warden (Balance.boss, issue #274): a lead of its own type,
    // boss.size a side. tempo is its appearance's, set on spawn; phase 2
    // begins at boss.phaseAt of its max HP and plays boss.phase2Tempo
    // times faster. Dormant it stands and does not think until the boss
    // room shuts (Game's BossFight wakes it). phase and dormant show on
    // every screen. cracks: the defeats before this appearance, each a
    // crack across its stone (issue #323), set on spawn
    readonly property bool boss: enemyType === "warden"
    property int cracks: 0
    property int phase: 1
    property real tempo: 1
    property bool dormant: false
    property bool _waved: false
    // A bigger enemy reaches as far past its own outline as a common one:
    // its distances are taken from aimXWu, aimYWu, the corner a common
    // enemy (0.8 wu) at its centre would have, and its reaches grow by
    // bulk. Both are its corner and 0 for a common enemy
    readonly property real bulk: Math.max(0, (widthWu - 0.8) / 2)
    readonly property real aimXWu: xWu + bulk
    readonly property real aimYWu: yWu - bulk
    // How much faster than its table it plays, and a beat of its strings
    readonly property real speedUp: tempo * (phase === 2 ? Balance.boss.phase2Tempo : 1)
    readonly property real beatLen: (boss ? Balance.boss.beat : Balance.lead.beat) * pace / speedUp
    // The duel pace (Balance.pace, issue #361): how many times slower than
    // the table a room's lead - the Warden too, on its own beat and tempo
    // (issue #368) - plays its side of a duel, the game's duelPaceFactor;
    // 1 for every other enemy. Its wind-ups, feint holds and recoveries
    // last pace times as long, it walks pace times slower, and against it
    // the knight's parry and perfect-block windows are pace times as many
    // steps: parryFrames, parryStart, perfectFrames and riposteFrames
    readonly property real pace: lead && gameWorld && gameWorld.duelPaceFactor > 0
                                 ? gameWorld.duelPaceFactor : 1
    readonly property int parryFrames: Math.round(Balance.enemy.parryFrames * pace)
    readonly property int parryStart: Math.round(Balance.lead.parryStart * pace)
    readonly property int perfectFrames: Math.round(Balance.knight.perfectBlockFrames * pace)
    // The riposte (Balance.lead.riposte, issue #365): whether a knight's
    // swing right after its held shield stopped a strike of this enemy's
    // is one - a room's lead's, the Warden's too (issue #368) -, and the
    // physics steps it has to begin in
    readonly property bool riposteable: lead
    readonly property int riposteFrames: Math.round(Balance.lead.riposte.frames * pace)
    // The spawn hole it crawled out of, "gx,gy"; "" for one the dungeon
    // was built with (issue #157)
    property string fromHole: ""
    property real facingAngle: 0          // Guardian tracks player direction
    readonly property real shieldArc: Balance.enemy.shieldArc
    readonly property real shieldRotSpeed: Balance.enemy.shieldTurnSpeed / pace

    // Stats, from the balance table; hp, atk and def are set on spawn
    readonly property var _typeStats: Balance.enemy[enemyType] || Balance.enemy.grunt
    readonly property real chaseSpeed: _typeStats.chaseSpeed / pace
    readonly property real patrolSpeed: _typeStats.patrolSpeed / pace
    property real _lungeSpeed: 0  // Calculated per attack
    readonly property real windUpSpeed: Balance.enemy.windUpSpeed / pace
    readonly property real windUpDuration: Balance.enemy.windUp * pace
    readonly property real crushWindUp: Balance.enemy.crushWindUp * pace
    readonly property real shootWindUp: Balance.enemy.shootWindUp * pace
    // A lead's string's first wind-up: the Warden's its own (boss.countIn),
    // pace times as long as any lead's
    readonly property real countIn: boss ? Balance.boss.countIn * pace : windUpDuration
    readonly property real lungeDuration: Balance.enemy.lungeDuration
    readonly property real lungeRange: Balance.enemy.lungeRange
    property int hp: Balance.enemy.tierHp[1]
    property int maxHp: Balance.enemy.tierHp[1]
    property int atk: Balance.enemy.grunt.atk
    property int def: Balance.enemy.grunt.def

    // Spitter-specific
    readonly property real preferredDist: Balance.enemy.preferredDist
    readonly property real shootRange: Balance.enemy.shootRange
    readonly property real kiteSpeed: Balance.enemy.kiteSpeed / pace
    readonly property real shootCooldown: Balance.enemy.shootCooldown
    property real _shootTimer: 0

    // Combat state
    property real attackCooldown: 0
    // Thawed from a stun and not yet thought since (updateAI)
    property bool _thawed: false
    property real _attackTimer: 0
    // Circling the knight (Balance.enemy.circle...): the time left, the way
    // round (1 or -1), and whether it has made up its mind to go in
    property real _circleT: 0
    property int _circleDir: 1
    property bool _committed: false
    property real _dirToTargetX: 0
    property real _dirToTargetY: 0
    property bool parryWindow: false
    property int _lungeSteps: 0     // physics steps until the lunge lands

    // AI state: patrol, chase, telegraph, crush, lunge, stagger, recovery,
    // kite, shoot, frozen (a knight's stun, Balance.stun), retreat (a
    // lead's after its string, Balance.lead.retreat), watch (a lead
    // watching its room's other enemies fight, Balance.lead.watch)
    property string aiState: "patrol"
    // The state before the last change, for the lead's growl
    property string _wasState: "patrol"

    // The room it was spawned in, an index of Game's rooms, -1 for none;
    // set by Game as it spawns it
    property int roomIndex: -1
    // A room's lead watches (Balance.lead.watch, issue #366): it spots
    // the knight while another enemy of its room still stands, and stands
    // back instead of going for it - no string, no shot -, until the last
    // of them falls or a blow lands on it; it steps forward then with its
    // growl. Woken once it watches no more. The Warden never watches
    readonly property bool watcher: lead && !boss
    property bool _awake: false
    readonly property bool watching: aiState === "watch"

    // The crushing blow (issue #80): a tough grunt or guardian winds one up
    // instead of a lunge at this share of its attacks - aiState "crush",
    // a longer telegraph - and lunges as usual, with no parry window. Its
    // own chance, so a bench can set it; 0 for every other enemy
    property real crushChance: tier === 2 && !ranged && enemyType !== "warden"
                               ? Balance.enemy.crushChance : 0
    // The attack under way is a crushing blow, from its wind-up to its
    // landing; on every screen, from the replicated aiState
    property bool crushing: false

    // The parry ring (issue #78): while it winds up, a ring closes on it
    // and reaches its outline on the step the lunge's parry window opens,
    // or as a shot leaves. ringProgress runs from 0 to 1 on the physics
    // steps, so a pause or a hit stop holds it. windUpLength is the
    // telegraph or shot wind-up under way, in seconds, sent to the other
    // screens: there the ring counts its own steps from the host's
    // telegraph and closes when the host's parryWindow opens
    property real windUpLength: 0
    property real _ringT: 0
    // The step length the ring counts a lunge's steps in: the world's at
    // the start of the wind-up, never 0 as it is in a full hit stop
    property real _ringStep: 1 / 60
    readonly property bool ringShows: aiState === "telegraph" || aiState === "crush"
                                      || aiState === "shoot" || aiState === "lunge"
                                      || aiState === "bash"
    readonly property color ringColor: parryWindow ? Balance.parryRing.flashColor
        : crushing ? Balance.crush.ringColor
        : ranged ? "#F2D13A" : "#FF8C00"
    // Seconds of a lunge after its first step until the parry window opens
    readonly property real _ringLunge: aiState === "shoot" || aiState === "bash" ? 0
        : Math.max(0, lungeStepCount(_ringStep) - 1 - parryFrames) * _ringStep
    readonly property real ringProgress: {
        if (!ringShows) return 0
        if (parryWindow) return 1
        let total = windUpLength + _ringLunge
        if (total <= 0) return 1
        let base = total - feintHold
        if (base <= 0) return 1
        return Math.max(0, Math.min(1, 1 - _feintLeft(_ringLeft(total), base) / base))
    }
    // Seconds until the ring closes, of total
    function _ringLeft(total) {
        return remote ? total - _ringT
            : aiState === "lunge" ? Math.max(0, _lungeSteps - parryFrames) * _ringStep
            : _attackTimer + _ringLunge
    }
    // A feint's wind-up is feintHold longer than its ring (base): the ring
    // closes as for a strike up to lead.feintRing, holds there feintHold
    // seconds, then closes. It holds in the wind-up, never into the
    // lunge. The seconds left as the ring shows them
    function _feintCut(base) {
        return Math.max((1 - Balance.lead.feintRing) * base, _ringLunge)
    }
    function _feintLeft(left, base) {
        if (feintHold <= 0) return left
        let cut = _feintCut(base)
        return left > cut + feintHold ? left - feintHold : Math.min(left, cut)
    }
    // A feint holds: its ring stands at lead.feintRing, the lead still
    readonly property bool feinting: {
        if (feintHold <= 0 || (aiState !== "telegraph" && aiState !== "shoot")) return false
        let total = windUpLength + _ringLunge
        let base = total - feintHold
        if (base <= 0) return false
        let left = _ringLeft(total), cut = _feintCut(base)
        return left > cut && left <= cut + feintHold
    }
    Connections {
        target: enemy.world
        enabled: enemy.remote && enemy.ringShows
        function onStepped() { enemy._ringT += enemy.world.timeStep }
    }
    // The next shot of a string, wound up where the AI runs
    onWindUpsChanged: if (remote) _ringT = 0

    // Internal state
    property real _spawnXWu: 0
    property real _spawnYWu: 0
    property var _lastKnownTargetPos: null
    // Seconds the chased knight has been out of sight (Balance.enemy.giveUpAfter)
    property real _unseenT: 0
    property real _pathRecalcTimer: 0

    // Contact shadow: grounds the shape on the floor
    Rectangle {
        z: -1
        visible: enemy._fx
        width: parent.width * 0.92
        // Kept inside the body's bounds: a child reaching outside inflates
        // childrenRect and skews the physics debug draw
        height: parent.height * 0.32
        radius: height / 2
        x: (parent.width - width) / 2
        y: parent.height * 0.68
        color: "#000000"
        opacity: 0.38
    }

    // A lead retreats (Balance.lead.retreat): on every screen, from the
    // replicated aiState; its look reads this
    readonly property bool retreating: aiState === "retreat"

    // Tough enemy glow ring; gone while a lead retreats, its guard down
    Rectangle {
        objectName: "toughRing"
        visible: tier === 2 && !enemy.boss && !enemy.retreating
        anchors.centerIn: parent
        width: parent.width * 1.4
        height: parent.height * 1.4
        radius: width * 0.5
        color: "transparent"
        border.color: "#CC6644"
        border.width: 2
        opacity: 0.6
    }

    // Frozen by a knight's stun (Balance.stun): a rim of ice round it, on
    // every screen, from the replicated aiState
    Rectangle {
        objectName: "frostRim"
        visible: enemy.aiState === "frozen"
        anchors.centerIn: parent
        width: parent.width * 1.25
        height: parent.height * 1.25
        radius: width * 0.5
        color: "transparent"
        border.color: Balance.stun.rimColor
        border.width: 2
        opacity: 0.85
    }

    // Life: breathing at rest, a bob while moving (visual only)
    property real _lifeT: Math.random() * 10
    NumberAnimation on _lifeT {
        running: enemy._fx
        from: enemy._lifeT; to: enemy._lifeT + 1000; duration: 1000000
        loops: Animation.Infinite
    }
    readonly property real _speed: enemy.linearVelocity
        ? Math.min(1, Math.sqrt(enemy.linearVelocity.x * enemy.linearVelocity.x
                                + enemy.linearVelocity.y * enemy.linearVelocity.y) / 3) : 0
    // Frozen by a stun it holds its breath
    readonly property real _breath: aiState === "frozen" ? 0 : Math.sin(_lifeT * 2.1) * (1 - _speed)
    readonly property real _bob: Math.abs(Math.sin(_lifeT * 12)) * _speed

    // Its body's colour, by its state (visual): on every screen, from the
    // replicated aiState
    readonly property color bodyColor: {
        let isSpitter = enemyType === "spitter"
        // The slinger's iron: grey steel, colder as it hunts
        if (enemy.slinger && ["patrol", "chase", "kite", "recovery", "idle"].indexOf(enemy.aiState) >= 0) {
            let iron = enemy.aiState === "patrol" || enemy.aiState === "idle" ? "#6E7A86"
                : enemy.aiState === "chase" ? "#7F8C99" : "#93A1AE"
            return tier === 0 ? Qt.darker(iron, 1.4) : tier === 2 ? Qt.lighter(iron, 1.2) : iron
        }
        let base
        switch (enemy.aiState) {
        // A lead's retreat dims it, its own colour whatever its kind
        case "retreat": return Balance.lead.retreat.color
        case "patrol": base = isSpitter ? "#6B8E4A" : "#8B3A3A"; break
        case "chase": base = isSpitter ? "#7BA854" : "#CC4444"; break
        case "circle": base = "#B84040"; break
        case "kite": base = "#8EBB5A"; break
        // A spitter winding up its shot turns warm yellow: an attack
        // coming, like the melee telegraph, and far from its kiting green
        case "shoot": base = "#F2D13A"; break
        case "telegraph": base = "#FF8C00"; break
        // A crushing blow winds up white-hot
        case "crush": return Balance.crush.glow
        case "lunge": base = "#FF4444"; break
        case "stagger": base = "#666666"; break
        // Frozen by a knight's stun: ice
        case "frozen": base = Balance.stun.color; break
        default: base = isSpitter ? "#6B8E4A" : "#8B3A3A"
        }
        return tier === 0 ? Qt.darker(base, 1.4) : tier === 2 ? Qt.lighter(base, 1.2) : base
    }

    // Visual
    Rectangle {
        id: visual
        objectName: "enemyBody"
        visible: !enemy.boss
        transform: [
            Scale {
                origin.x: visual.width / 2; origin.y: visual.height
                xScale: enemy._fx ? 1 - 0.025 * enemy._breath + 0.03 * enemy._bob : 1
                yScale: enemy._fx ? 1 + 0.035 * enemy._breath - 0.05 * enemy._bob : 1
            },
            Translate { y: enemy._fx ? -enemy._bob * visual.height * 0.06 : 0 }
        ]
        anchors.centerIn: parent
        anchors.fill: parent
        // The slinger is a block of iron with rounded corners, every other
        // enemy round
        radius: enemy.slinger ? width * 0.22 : width * .5
        opacity: tier === 0 ? 0.6 : 1.0
        color: enemy.bodyColor
        Behavior on color { ColorAnimation { duration: 100 } }

        BodyShade {
            visible: enemy._fx
            baseColor: visual.color
        }

        Canvas {
            id: goblinIcon
            anchors.centerIn: parent
            width: parent.width * 0.7
            height: parent.height * 0.7
            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                var w = width, h = height
                var dark = Qt.darker(visual.color, 1.8)
                ctx.fillStyle = dark
                ctx.strokeStyle = dark
                ctx.lineWidth = w * 0.06

                if (enemy.slinger) {
                    // A visor's slit across, two rivets above it and a
                    // round muzzle below, the bore dark
                    ctx.fillRect(w * 0.16, h * 0.34, w * 0.68, h * 0.11)
                    ctx.beginPath()
                    ctx.arc(w * 0.16, h * 0.14, w * 0.055, 0, Math.PI * 2)
                    ctx.arc(w * 0.84, h * 0.14, w * 0.055, 0, Math.PI * 2)
                    ctx.fill()
                    ctx.lineWidth = w * 0.08
                    ctx.beginPath()
                    ctx.arc(w * 0.5, h * 0.72, w * 0.16, 0, Math.PI * 2)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.arc(w * 0.5, h * 0.72, w * 0.07, 0, Math.PI * 2)
                    ctx.fill()
                } else if (enemyType === "spitter") {
                    // Big central eye
                    ctx.beginPath()
                    ctx.arc(w * 0.5, h * 0.4, w * 0.22, 0, Math.PI * 2)
                    ctx.fill()
                    // Pupil (lighter)
                    ctx.fillStyle = visual.color
                    ctx.beginPath()
                    ctx.arc(w * 0.5, h * 0.4, w * 0.1, 0, Math.PI * 2)
                    ctx.fill()
                    // Open mouth (spitting)
                    ctx.fillStyle = dark
                    ctx.beginPath()
                    ctx.arc(w * 0.5, h * 0.72, w * 0.14, 0, Math.PI * 2)
                    ctx.fill()
                } else {
                    // Pointy ears
                    ctx.beginPath()
                    ctx.moveTo(w * 0.05, h * 0.45)
                    ctx.lineTo(w * -0.05, h * 0.05)
                    ctx.lineTo(w * 0.25, h * 0.35)
                    ctx.closePath()
                    ctx.fill()

                    ctx.beginPath()
                    ctx.moveTo(w * 0.95, h * 0.45)
                    ctx.lineTo(w * 1.05, h * 0.05)
                    ctx.lineTo(w * 0.75, h * 0.35)
                    ctx.closePath()
                    ctx.fill()

                    // Eyes
                    ctx.beginPath()
                    ctx.arc(w * 0.33, h * 0.42, w * 0.09, 0, Math.PI * 2)
                    ctx.fill()
                    ctx.beginPath()
                    ctx.arc(w * 0.67, h * 0.42, w * 0.09, 0, Math.PI * 2)
                    ctx.fill()

                    // Jagged mouth
                    ctx.beginPath()
                    ctx.moveTo(w * 0.25, h * 0.7)
                    ctx.lineTo(w * 0.35, h * 0.62)
                    ctx.lineTo(w * 0.45, h * 0.72)
                    ctx.lineTo(w * 0.55, h * 0.62)
                    ctx.lineTo(w * 0.65, h * 0.72)
                    ctx.lineTo(w * 0.75, h * 0.62)
                    ctx.stroke()
                }
            }

            Connections {
                target: visual
                function onColorChanged() { goblinIcon.requestPaint() }
            }
        }
    }


    // The Hollow Warden's look (Balance.boss): a hexagon of stone, hollow,
    // a frame turning slowly inside the hollow; its rim takes the
    // telegraph's colours as an enemy's body does. In phase 2 its core
    // glows in the hollow, above the darkness as the eyes are, and the
    // frame turns faster. Dormant it is darker; in its retreat (Balance.
    // lead.retreat, issue #368) its rim dims to the retreat's colour and
    // its stone darkens, its guard down
    readonly property color _wardenRim: {
        switch (aiState) {
        case "telegraph": return "#FF8C00"
        case "lunge": return "#FF4444"
        case "stagger": return "#666666"
        case "retreat": return Balance.lead.retreat.color
        default: return dormant ? Qt.darker(Balance.boss.hexColor, 1.6) : Qt.lighter(Balance.boss.hexColor, 1.5)
        }
    }
    Item {
        id: wardenLook
        objectName: "wardenLook"
        visible: enemy.boss
        anchors.fill: parent
        scale: visual.scale
        // The stone: a hexagon with a hexagonal hollow, lit from the top
        Canvas {
            id: wardenStone
            anchors.fill: parent
            onPaint: {
                let ctx = getContext("2d")
                ctx.reset()
                let w = width, h = height, cx = w / 2, cy = h / 2
                let hex = (r) => {
                    ctx.beginPath()
                    for (let i = 0; i < 6; i++) {
                        let a = Math.PI / 6 + i * Math.PI / 3
                        let x = cx + Math.cos(a) * r, y = cy + Math.sin(a) * r
                        if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y)
                    }
                    ctx.closePath()
                }
                let stone = enemy.dormant || enemy.retreating ? Qt.darker(Balance.boss.hexColor, 1.4)
                    : Balance.boss.hexColor
                let r = w * 0.5
                // The hexagon, the hollow cut out of it
                hex(r * 0.98)
                ctx.fillStyle = stone
                ctx.fill()
                hex(r * 0.5)
                ctx.fillStyle = "#08080B"
                ctx.fill()
                // Its faces: the upper ones lit, the lower ones in shade
                for (let i = 0; i < 6; i++) {
                    let a0 = Math.PI / 6 + i * Math.PI / 3, a1 = a0 + Math.PI / 3
                    ctx.beginPath()
                    ctx.moveTo(cx + Math.cos(a0) * r * 0.98, cy + Math.sin(a0) * r * 0.98)
                    ctx.lineTo(cx + Math.cos(a1) * r * 0.98, cy + Math.sin(a1) * r * 0.98)
                    ctx.lineTo(cx + Math.cos(a1) * r * 0.5, cy + Math.sin(a1) * r * 0.5)
                    ctx.lineTo(cx + Math.cos(a0) * r * 0.5, cy + Math.sin(a0) * r * 0.5)
                    ctx.closePath()
                    let up = -Math.sin(a0 + Math.PI / 6)
                    ctx.fillStyle = up > 0.3 ? Qt.lighter(stone, 1.25) : up < -0.3 ? Qt.darker(stone, 1.35) : stone
                    ctx.fill()
                }
                // The cracks of an old stone
                ctx.strokeStyle = Qt.darker(stone, 1.9)
                ctx.lineWidth = Math.max(1, w * 0.02)
                ctx.beginPath()
                ctx.moveTo(cx + r * 0.62, cy - r * 0.2)
                ctx.lineTo(cx + r * 0.78, cy - r * 0.05)
                ctx.lineTo(cx + r * 0.86, cy + r * 0.12)
                ctx.moveTo(cx - r * 0.55, cy + r * 0.5)
                ctx.lineTo(cx - r * 0.66, cy + r * 0.62)
                ctx.stroke()
                // A crack for every defeat before (Balance.boss.cracks): from
                // the rim into the hollow, a jag and a fork, each at its own
                // angle, the golden angle on from the one before; the
                // core's ember shows in it
                let jag = [[0.97, 0], [0.83, 0.17], [0.7, -0.1], [0.6, 0.15], [0.5, 0]]
                for (let k = 0; k < Math.min(enemy.cracks, Balance.boss.cracks); k++) {
                    let a0 = -Math.PI / 2 + k * 2.39996, side = k % 2 === 0 ? 1 : -1
                    let pts = jag.map(q => [cx + Math.cos(a0 + side * q[1]) * r * q[0],
                                            cy + Math.sin(a0 + side * q[1]) * r * q[0]])
                    let f = a0 - side * 0.3
                    for (let pass = 0; pass < 2; pass++) {
                        ctx.strokeStyle = pass === 0 ? "#050507" : Balance.boss.coreColor
                        ctx.globalAlpha = pass === 0 ? 1 : 0.75
                        ctx.lineWidth = pass === 0 ? Math.max(2, w * 0.06) : Math.max(1, w * 0.02)
                        ctx.lineJoin = "miter"
                        ctx.beginPath()
                        ctx.moveTo(pts[0][0], pts[0][1])
                        for (let i = 1; i < pts.length; i++) ctx.lineTo(pts[i][0], pts[i][1])
                        ctx.moveTo(pts[1][0], pts[1][1])
                        ctx.lineTo(cx + Math.cos(f) * r * 0.74, cy + Math.sin(f) * r * 0.74)
                        ctx.stroke()
                    }
                    ctx.globalAlpha = 1
                }
                // The rim, in the telegraph's colours
                hex(r * 0.98)
                ctx.strokeStyle = enemy._wardenRim
                ctx.lineWidth = Math.max(1.5, w * 0.05)
                ctx.stroke()
                hex(r * 0.5)
                ctx.strokeStyle = Qt.darker(stone, 2.2)
                ctx.lineWidth = Math.max(1, w * 0.025)
                ctx.stroke()
            }
            Connections {
                target: enemy
                function on_WardenRimChanged() { wardenStone.requestPaint() }
                function onDormantChanged() { wardenStone.requestPaint() }
                function onRetreatingChanged() { wardenStone.requestPaint() }
                function onCracksChanged() { wardenStone.requestPaint() }
                function onWidthChanged() { wardenStone.requestPaint() }
            }
        }
        // The frame inside the hollow, turning
        Canvas {
            id: wardenFrame
            anchors.centerIn: parent
            width: parent.width * 0.4
            height: width
            property real turn: 0
            rotation: turn
            NumberAnimation on turn {
                running: enemy.boss && enemy._fx && !enemy.dormant
                from: 0; to: 360
                duration: enemy.phase === 2 ? 2600 : 7000
                loops: Animation.Infinite
            }
            onPaint: {
                let ctx = getContext("2d")
                ctx.reset()
                let w = width, cx = w / 2, r = w * 0.42
                ctx.beginPath()
                for (let i = 0; i < 6; i++) {
                    let a = i * Math.PI / 3
                    let x = cx + Math.cos(a) * r, y = cx + Math.sin(a) * r
                    if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y)
                }
                ctx.closePath()
                ctx.strokeStyle = Qt.lighter(Balance.boss.hexColor, 1.15)
                ctx.lineWidth = Math.max(1, w * 0.09)
                ctx.stroke()
            }
            Component.onCompleted: requestPaint()
            onWidthChanged: requestPaint()
        }
    }
    // Its core, in phase 2: in the hollow, pulsing, above the darkness
    Item {
        objectName: "wardenCore"
        parent: enemy._fx && gameWorld && gameWorld.glowParent ? gameWorld.glowParent() : enemy
        visible: enemy.boss && enemy.phase === 2 && !enemy.destroyed
        readonly property real size: enemy.width * 0.34 * visual.scale
        x: (parent === enemy ? 0 : enemy.x) + (enemy.width - size) / 2
        y: (parent === enemy ? 0 : enemy.y) + (enemy.height - size) / 2
        width: size
        height: size
        property real pulse: 0
        SequentialAnimation on pulse {
            running: enemy.boss && enemy.phase === 2 && enemy._fx
            loops: Animation.Infinite
            NumberAnimation { to: 1; duration: 420; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0; duration: 420; easing.type: Easing.InOutSine }
        }
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * (1.9 + 0.4 * parent.pulse)
            height: width
            radius: width / 2
            color: Balance.boss.coreColor
            opacity: 0.22
        }
        Rectangle {
            anchors.centerIn: parent
            width: parent.width
            height: width
            radius: width / 2
            color: Balance.boss.coreColor
            border.color: "#FFD2A0"
            border.width: Math.max(1, width * 0.12)
            opacity: 0.75 + 0.25 * parent.pulse
        }
    }

    // Squash on a hit, crouch while winding up, stretch into the lunge,
    // sag in a lead's retreat
    property real _poseScale: !_fx ? 1
        : aiState === "telegraph" || aiState === "crush" || aiState === "shoot" || aiState === "bash" ? 0.8
        : aiState === "lunge" ? 1.15 : retreating ? Balance.lead.retreat.pose : 1
    Behavior on _poseScale { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
    property real _squash: 1
    SequentialAnimation {
        id: hitSquash
        NumberAnimation { target: enemy; property: "_squash"; to: 0.7; duration: 40 }
        NumberAnimation { target: enemy; property: "_squash"; to: 1; duration: 220; easing.type: Easing.OutBack; easing.overshoot: 3 }
    }
    Binding { target: visual; property: "scale"; value: enemy._poseScale * enemy._squash }

    // Eyes: they sit on the icon's eyes and blink now and then. Drawn
    // under the darkness like the body, so an enemy beyond the lantern and
    // the torches is not seen at all until the light reaches it.
    Item {
        id: glowEyes
        objectName: "enemyEyes"
        visible: enemy._fx && enemy.aiState !== "stagger" && !enemy.boss
        width: enemy.width
        height: enemy.height
        scale: visual.scale
        readonly property bool spitter: enemy.enemyType === "spitter"
        // The slinger's one eye is its visor's slit, cold blue
        readonly property bool slit: enemy.slinger
        readonly property color eyeColor: slit ? "#BFE6FF" : spitter ? "#D8FF80"
            : enemy.aiState === "telegraph" || enemy.aiState === "crush" || enemy.aiState === "lunge"
            ? "#FFF2C0" : "#FFB040"
        // In a lead's retreat they close to a slit and dim
        readonly property real shut: enemy.retreating ? Balance.lead.retreat.eyes : 1
        opacity: enemy.retreating ? Balance.lead.retreat.eyesOpacity : 1
        property real open: 1
        SequentialAnimation on open {
            loops: Animation.Infinite
            PauseAnimation { duration: 2200 + Math.random() * 2600 }
            NumberAnimation { to: 0.1; duration: 60 }
            NumberAnimation { to: 1; duration: 90 }
        }
        Repeater {
            model: glowEyes.spitter || glowEyes.slit ? [0.5] : [0.381, 0.619]
            Item {
                required property var modelData
                x: enemy.width * modelData
                y: enemy.height * (glowEyes.slit ? 0.42 : 0.44)
                // Halo, then the eye itself
                Rectangle {
                    width: enemy.width * (glowEyes.slit ? 0.6 : glowEyes.spitter ? 0.5 : 0.36)
                    height: width * (glowEyes.slit ? 0.3 : 1) * (0.4 + 0.6 * glowEyes.open) * glowEyes.shut
                    radius: height / 2
                    x: -width / 2; y: -height / 2
                    color: glowEyes.eyeColor
                    opacity: 0.18
                }
                Rectangle {
                    width: enemy.width * (glowEyes.slit ? 0.44 : glowEyes.spitter ? 0.18 : 0.13)
                    height: width * (glowEyes.slit ? 0.14 : 1) * glowEyes.open * glowEyes.shut
                    radius: width / 2
                    x: -width / 2; y: -height / 2
                    color: glowEyes.eyeColor
                }
            }
        }
    }

    Rectangle {
        id: hitFlash
        anchors.fill: visual
        radius: visual.radius
        scale: visual.scale
        color: "white"
        opacity: 0
        SequentialAnimation {
            id: hitFlashAnimation
            PropertyAnimation {
                target: hitFlash; property: "opacity"
                from: 0.8; to: 0; duration: 150
                easing.type: Easing.OutQuad
            }
        }
    }

    // Parry window flash
    Rectangle {
        id: parryFlash
        anchors.fill: visual
        radius: visual.radius
        color: "white"
        opacity: parryWindow ? 0.4 : 0
        Behavior on opacity { NumberAnimation { duration: 50 } }
    }

    // The parry ring: above the darkness with fx on, as the eyes are, in
    // the telegraph colour, white while the parry window is open
    Rectangle {
        id: parryRing
        objectName: "parryRing"
        parent: enemy._fx && gameWorld && gameWorld.glowParent ? gameWorld.glowParent() : enemy
        visible: enemy.ringShows
        readonly property real size: enemy.width * visual.scale
            * (Balance.parryRing.from - (Balance.parryRing.from - 1) * enemy.ringProgress)
        width: size
        height: size
        radius: size / 2
        x: (parent === enemy ? 0 : enemy.x) + (enemy.width - size) / 2
        y: (parent === enemy ? 0 : enemy.y) + (enemy.height - size) / 2
        color: "transparent"
        border.width: Math.max(1.5, enemy.width * Balance.parryRing.thickness)
            * (enemy.crushing ? Balance.crush.thickness : 1)
        border.color: enemy.ringColor
        opacity: Balance.parryRing.opacity
    }
    // A crushing blow's ring is doubled: a second one around the first
    Rectangle {
        objectName: "crushRing"
        parent: parryRing.parent
        visible: enemy.ringShows && enemy.crushing
        readonly property real size: parryRing.size * Balance.crush.gap
        width: size
        height: size
        radius: size / 2
        x: parryRing.x + (parryRing.size - size) / 2
        y: parryRing.y + (parryRing.size - size) / 2
        color: "transparent"
        border.width: parryRing.border.width
        border.color: enemy.ringColor
        opacity: Balance.parryRing.opacity
    }
    // And the enemy glows white-hot while it winds one up, above the
    // darkness as the eyes are
    Rectangle {
        objectName: "crushGlow"
        parent: parryRing.parent
        visible: enemy.aiState === "crush"
        readonly property real size: enemy.width * visual.scale * Balance.crush.halo
        width: size
        height: size
        radius: size / 2
        x: (parent === enemy ? 0 : enemy.x) + (enemy.width - size) / 2
        y: (parent === enemy ? 0 : enemy.y) + (enemy.height - size) / 2
        color: Balance.crush.glow
        opacity: Balance.crush.haloOpacity
    }

    // Stagger wobble animation
    SequentialAnimation {
        id: staggerWobble
        loops: Animation.Infinite
        PropertyAnimation { target: enemy; property: "rotation"; to: 10; duration: 80 }
        PropertyAnimation { target: enemy; property: "rotation"; to: -10; duration: 80 }
    }

    // Health bar
    Rectangle {
        id: healthBarBg
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.top
        anchors.bottomMargin: 4
        width: parent.width * 1.2
        height: 4
        color: "#333333"
        visible: hp < maxHp

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width * (hp / maxHp)
            color: hp > maxHp * 0.5 ? "#22CC22" : (hp > maxHp * 0.25 ? "#CCCC22" : "#CC2222")
            Behavior on width { NumberAnimation { duration: 100 } }
            Behavior on color { ColorAnimation { duration: 200 } }
        }
    }

    // A lead's stance (Balance.lead): a bar under it, full at 1. While it
    // is open the bar is empty and blinks
    Rectangle {
        id: stanceBar
        objectName: "stanceBar"
        visible: enemy.lead && !enemy.destroyed
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.bottom
        anchors.topMargin: 3
        width: parent.width * 1.2
        height: 3
        color: "#333333"
        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width * enemy.stance
            color: Balance.lead.barColor
            Behavior on width { NumberAnimation { duration: 100 } }
        }
        Rectangle {
            anchors.fill: parent
            color: Balance.lead.flashColor
            opacity: 0
            SequentialAnimation on opacity {
                running: enemy.opening
                loops: Animation.Infinite
                alwaysRunToEnd: true
                NumberAnimation { to: 0.9; duration: 120 }
                NumberAnimation { to: 0; duration: 120 }
            }
        }
    }
    // An opening flashes the lead and swells a ring off it, on every
    // screen, with the word over it
    Rectangle {
        id: openFlash
        objectName: "openFlash"
        parent: parryRing.parent
        readonly property real size: enemy.width * visual.scale * (1 + 1.4 * grow)
        property real grow: 0
        width: size
        height: size
        radius: size / 2
        x: (parent === enemy ? 0 : enemy.x) + (enemy.width - size) / 2
        y: (parent === enemy ? 0 : enemy.y) + (enemy.height - size) / 2
        color: "transparent"
        border.width: Math.max(2, enemy.width * 0.1)
        border.color: Balance.lead.flashColor
        opacity: 0
        visible: opacity > 0.01
        ParallelAnimation {
            id: openFlashAnimation
            NumberAnimation { target: openFlash; property: "grow"; from: 0; to: 1; duration: 350
                              easing.type: Easing.OutQuad }
            NumberAnimation { target: openFlash; property: "opacity"; from: 1; to: 0; duration: 350 }
            SequentialAnimation {
                PropertyAction { target: hitFlash; property: "color"; value: Balance.lead.flashColor }
                NumberAnimation { target: hitFlash; property: "opacity"; from: 1; to: 0; duration: 300 }
                PropertyAction { target: hitFlash; property: "color"; value: "white" }
            }
        }
    }
    onOpeningChanged: {
        if (!opening) return
        openFlashAnimation.restart()
        if (gameWorld && gameWorld.spawnWord)
            gameWorld.spawnWord(xWu, yWu + 0.5, Balance.lead.word, Balance.lead.flashColor)
        // The song's sting and the slow motion, on every screen near it
        // (Balance.duel)
        if (gameWorld && gameWorld.leadOpened) gameWorld.leadOpened(enemy)
    }

    // Guardian shield arc; in a lead's retreat it hangs low, close in and
    // faint: its guard is down
    Canvas {
        id: guardianShield
        objectName: "guardianShield"
        visible: enemyType === "guardian" && aiState !== "stagger"
        opacity: enemy.retreating ? Balance.lead.retreat.shieldOpacity : 1
        readonly property real shieldSize: enemy.width * 0.8
        readonly property real orbitRadius: enemy.width * (enemy.retreating ? Balance.lead.retreat.shieldOrbit : 0.5)
        readonly property real angleRad: facingAngle * Math.PI / 180
        width: shieldSize
        height: shieldSize
        x: enemy.width / 2 - width / 2 + Math.cos(angleRad) * orbitRadius
        y: enemy.height / 2 - height / 2 - Math.sin(angleRad) * orbitRadius
        rotation: -facingAngle
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var w = width, h = height
            ctx.beginPath()
            ctx.arc(w / 2, h / 2, w * 0.4, -Math.PI * 0.4, Math.PI * 0.4)
            ctx.strokeStyle = "#CC6644"
            ctx.lineWidth = w * 0.25
            ctx.stroke()
        }

        Connections {
            target: enemy
            function onFacingAngleChanged() { guardianShield.requestPaint() }
        }
        Component.onCompleted: requestPaint()
    }

    // Mechanics debug hint
    Text {
        visible: gameWorld ? gameWorld.debugMechanics : false
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.top
        anchors.bottomMargin: hp < maxHp ? 14 : 6
        text: enemyType === "guardian" ? "Flank/Push" : enemy.slinger ? "Shield it back"
            : (enemyType === "spitter" ? "Close/Shield" : "Block/Counter")
        color: enemyType === "guardian" ? "#CC6644" : enemy.slinger ? "#93A1AE"
            : (enemyType === "spitter" ? "#6B8E4A" : "#AAAAAA")
        font.pixelSize: 9
        font.bold: true
        style: Text.Outline
        styleColor: "#000000"
    }

    fixtures: [
        Circle {
            id: collider
            radius: enemy.width * 0.35
            x: enemy.width / 2
            y: enemy.height / 2
            density: 1.0
            friction: 0.0
            restitution: 0.0
            onBeginContact: (other) => enemy.onCollision(other)
        }
    ]

    // FollowPath for both patrol and chase navigation
    // Manage FollowPath.running imperatively — a declarative binding gets
    // broken by FollowPath's internal "running = false" on path completion.
    onAiStateChanged: {
        followPath.running = !remote && (aiState === "patrol" || aiState === "chase")
        // A crushing blow from its wind-up to its landing; it growls as
        // it winds up, on every screen. A lunge's wind-up screams; the
        // Warden's tolls instead, and its lunge setting off tolls again
        if (boss) {
            if ((aiState === "telegraph" || aiState === "lunge")
                    && gameWorld && gameWorld.playWardenToll)
                gameWorld.playWardenToll(xWu, yWu, aiState === "lunge" ? "strike" : "windUp")
        } else if (aiState === "telegraph" && !ranged
                && gameWorld && gameWorld.playScream)
            gameWorld.playScream(xWu, yWu, tier)
        if (aiState === "crush") {
            crushing = true
            if (gameWorld && gameWorld.playCrushGrowl) gameWorld.playCrushGrowl(xWu, yWu)
        } else if (aiState !== "lunge") {
            crushing = false
        }
        // A lead's retreat sighs, on every screen (Balance.lead.retreat)
        if (aiState === "retreat" && gameWorld && gameWorld.playLeadRetreat)
            gameWorld.playLeadRetreat(xWu, yWu)
        // A room's lead growls as it spots the knight: from its patrol into
        // the hunt, on every screen (Balance.duel); one that watched
        // (Balance.lead.watch) as it steps forward, none as it begins to
        // watch
        let hunts = lead && aiState !== "patrol" && aiState !== "idle" && aiState !== "watch"
        if (hunts && (_wasState === "patrol" || _wasState === "watch")
                && gameWorld && gameWorld.playLeadGrowl)
            gameWorld.playLeadGrowl(xWu, yWu)
        // A lead that watched steps forward - its fodder down or a blow
        // woke it: the knight of every screen locked on nothing locks on
        // it (Balance.focus, issue #367)
        if (hunts && _wasState === "watch" && !destroyed && gameWorld && gameWorld.leadSteppedForward)
            gameWorld.leadSteppedForward(enemy)
        _wasState = aiState
        // A wind-up starts the parry ring: its length where the AI runs, a
        // count of steps where it is shown
        if (aiState === "telegraph" || aiState === "crush" || aiState === "shoot" || aiState === "bash") {
            if (world && world.timeStep > 0) _ringStep = world.timeStep
            if (remote) _ringT = 0
            else windUpLength = _attackTimer
        }
        // A remote enemy wobbles while the host's staggers
        if (remote) {
            if (aiState === "stagger") staggerWobble.restart()
            else if (staggerWobble.running) { staggerWobble.stop(); rotation = 0 }
        }
    }
    // A remote enemy flashes when the host's loses HP, unless this node's
    // knight struck it a moment ago and it flashes already
    property int _shownHp: hp
    onHpChanged: {
        if (remote && hp < _shownHp && !hitFlashAnimation.running) {
            hitFlashAnimation.restart()
            if (_fx) hitSquash.restart()
        }
        _shownHp = hp
    }
    onEnemyTypeChanged: goblinIcon.requestPaint()

    FollowPath {
        id: followPath
        world: enemy.gameWorld
        actor: enemy
        debug: gameWorld ? gameWorld.debugBehavior : false
        desiredSpeed: enemy.aiState === "chase" ? enemy.chaseSpeed : enemy.patrolSpeed
        repeat: enemy.aiState === "patrol"
        onArrived: {
            if (enemy.aiState === "chase") {
                if (target && gameWorld && _sees(target)) {
                    _recalcChasePath()
                    followPath.running = true
                } else {
                    _giveUp()
                }
            }
        }
    }

    // The AI thinks on the game clock: a pause, a single step or a hit stop
    // holds a telegraph, a lunge or a cooldown with the world (issue #33)
    PhysicsTimer {
        id: aiTimer
        world: enemy.world
        interval: Balance.enemy.thinkInterval * 1000
        running: !enemy.remote
        repeat: true
        onTriggered: updateAI(interval / 1000.0)
    }

    // Knockback: a shove along the blow that the AI does not steer against
    // until it has died down (README: "push 0.25 tiles in hit direction").
    readonly property bool _fx: gameWorld ? gameWorld.fx === true : false
    property real _lastHitDx: 0
    property real _lastHitDy: 0
    property real _knockT: 0
    property real _knockVx: 0
    property real _knockVy: 0
    readonly property real knockDuration: Balance.enemy.knockbackDuration
    function knockback(dx, dy, speed) {
        // A room's lead stands its ground: no blow, shove or shield moves
        // it; nor one frozen by a stun
        if (lead || aiState === "frozen") return
        let len = Math.sqrt(dx * dx + dy * dy)
        if (len < 0.001) return
        _knockVx = dx / len * speed
        _knockVy = dy / len * speed
        _knockT = knockDuration
        followPath.running = false
        hitSquash.restart()
    }
    Connections {
        target: enemy.world
        enabled: enemy._knockT > 0
        function onStepped() {
            let k = enemy._knockT / enemy.knockDuration
            enemy.body.linearVelocity = Qt.point(enemy._knockVx * k, -enemy._knockVy * k)
            enemy._knockT -= enemy.world.timeStep
            if (enemy._knockT <= 0) {
                enemy._knockT = 0
                enemy.body.linearVelocity = Qt.point(0, 0)
                followPath.running = (enemy.aiState === "patrol" || enemy.aiState === "chase")
            }
        }
    }

    // A shove along (dx, dy) at speed, from the knight's shield push. It
    // runs as a knockback: a velocity set once lasted only until the AI's
    // next think, which stops an enemy in recovery or stagger, so the
    // shove went anywhere from 0 to 2 Wu
    function shove(dx, dy, speed) {
        if (remote) {
            if (gameWorld) gameWorld.strikeEnemy(enemy, {kind: "push", dx: dx, dy: dy, speed: speed})
            return
        }
        knockback(dx, dy, speed)
    }

    // An attack runs on the physics steps, not on the AI's think ticks: a
    // telegraph lasts its wind-up to the step, and the parry window is open
    // for exactly parryFrames steps (issue #35)
    Connections {
        target: enemy.world
        enabled: !enemy.halted && !enemy.remote
        function onStepped() { enemy._stepAttack(enemy.world.timeStep) }
    }

    // Seconds a telegraph of this length is drawn out to
    function telegraphTime(seconds) {
        return Math.max(Balance.enemy.minTelegraph, seconds)
    }

    function _stepAttack(dt) {
        if (_knockT > 0) return
        // Counted down per step; what is left of a step's rounding is none
        if (_attackTimer > 0)
            _attackTimer = _attackTimer - dt < 1e-6 ? 0 : _attackTimer - dt
        switch (aiState) {
        case "telegraph":
        case "crush":
            if (_attackTimer <= 0) _startLunge()
            else if (feinting) body.linearVelocity = Qt.point(0, 0)
            break
        case "shoot":
            if (_attackTimer <= 0) {
                fireProjectile()
                if (_beat >= 0) {
                    struck(_beat, feintHold > 0 ? "feint" : "shot")
                    _nextBeat("")
                } else {
                    aiState = "kite"
                }
            }
            break
        case "recovery":
            // A rest of a string: the next beat when it is over
            if (_beat >= 0 && _attackTimer <= 0) _nextBeat("")
            break
        case "retreat":
            _stepRetreat()
            break
        case "lunge":
            _stepLunge()
            break
        case "frozen":
            // Thawed on the step its freeze is over: it goes for the knight
            if (_attackTimer <= 0) {
                aiState = "chase"
                _recalcChasePath()
                _thawed = true
            } else {
                body.linearVelocity = Qt.point(0, 0)
            }
            break
        case "bash":
            // Opened meanwhile, or wound up: through it, on the chase
            if (!gameWorld.doorShut(_bashCell)) _endBash()
            else if (_attackTimer <= 0) {
                gameWorld.bashDoor(_bashCell)
                _endBash()
            }
            break
        }
    }

    // A closed door on its way (issue #127): it stands, winds up
    // Balance.dungeon.doorBash seconds with the ring and bursts it open
    property string _bashCell: ""
    function _startBash(cell) {
        _bashCell = cell
        _attackTimer = Balance.dungeon.doorBash
        body.linearVelocity = Qt.point(0, 0)
        aiState = "bash"
    }
    // The chase goes on through the door, with time again to find the
    // knight behind it
    function _endBash() {
        _bashCell = ""
        _unseenT = 0
        _recalcChasePath()
        aiState = "chase"
    }
    // Its path's waypoints, for the game to find a door on them. FollowPath
    // keeps those already passed too; the game has it plan anew when a
    // door closes
    function pathAhead() { return followPath.wpsWu }

    function _startLunge() {
        if (!target) {
            _clearString()
            aiState = "chase"
            return
        }
        // Lunge speed to reach the knight where it stands now
        let lungeDx = target.xWu - aimXWu
        let lungeDy = target.yWu - aimYWu
        let lungeDist = Math.sqrt(lungeDx * lungeDx + lungeDy * lungeDy)
        let len = Math.max(0.01, lungeDist)
        _dirToTargetX = lungeDx / len
        _dirToTargetY = lungeDy / len
        _lungeSpeed = lungeDist / lungeDuration
        _lungeSteps = lungeStepCount(world.timeStep)
        aiState = "lunge"
        _stepLunge()
    }

    // Physics steps a lunge takes at steps of this length, the first one
    // included
    function lungeStepCount(step) {
        return Math.max(1, Math.round(lungeDuration / step))
    }

    // Dash forward, the last parryFrames steps open to a parry - none of a
    // crushing blow's - then land
    function _stepLunge() {
        // Negate Y for world-to-screen
        body.linearVelocity = Qt.point(
            _dirToTargetX * _lungeSpeed,
            -_dirToTargetY * _lungeSpeed)
        _lungeSteps--
        if (_lungeSteps > 0) {
            parryWindow = !crushing && _lungeSteps <= parryFrames
            return
        }
        parryWindow = false
        body.linearVelocity = Qt.point(0, 0)
        let beat = _beat
        performAttack()
        // A blow blocked perfectly staggered it: no recovery over that
        if (aiState !== "lunge") return
        if (beat >= 0) {
            struck(beat, feintHold > 0 ? "feint" : "strike")
            _nextBeat("")
            return
        }
        aiState = "recovery"
        attackCooldown = lead ? Balance.lead.recovery * pace : Balance.enemy.recovery
    }

    // ---- a lead's strings (Balance.lead, issue #272) ----
    // A string begins: string i of its type, or one rolled from the
    // level's attack rolls for i -1, so a seed plays the same fight.
    // punish: it strikes first, at a knight holding a charge within
    // lead.reach - its first wind-up enemy.minTelegraph; otherwise the
    // first wind-up is the count-in, enemy.windUp (a shot's shootWindUp),
    // each pace times as long
    function beginString(i, punish) {
        let list = Balance.lead.strings[enemyType] || []
        if (list.length === 0) return false
        if (i === undefined || i < 0) {
            let roll = gameWorld && gameWorld.rollAttack ? gameWorld.rollAttack() : Math.random()
            i = Math.min(list.length - 1, Math.floor(roll * list.length))
        }
        _string = list[i].beats
        stringName = list[i].name
        _beat = -1
        _committed = false
        _nextBeat(punish === true ? "punish" : "first")
        return true
    }
    // The next beat of the string, or its end. first is "first" for the
    // string's first beat, "punish" for the first of one that strikes
    // first, "" for every later one. A strike or a feint winds up only at
    // a knight it still reaches - lead.reach, a spitter's shootRange in
    // sight -, else the string is over
    function _nextBeat(first) {
        _beat++
        if (_beat >= _string.length) {
            _endString()
            return
        }
        let b = _string[_beat]
        let l = Balance.lead
        if (b === 0) {
            feintHold = 0
            _attackTimer = beatLen
            body.linearVelocity = Qt.point(0, 0)
            aiState = "recovery"
            return
        }
        let shot = ranged
        let dx = target ? target.xWu - aimXWu : 0, dy = target ? target.yWu - aimYWu : 0
        let dist = Math.sqrt(dx * dx + dy * dy)
        if (!target || dist > (shot ? shootRange : l.reach + bulk) || (shot && !_sees(target))) {
            _endString()
            return
        }
        if (shot) {
            aimShot(target)
        } else {
            let len = Math.max(0.01, dist)
            _dirToTargetX = dx / len
            _dirToTargetY = dy / len
        }
        // A punishing blow comes at once: no feint
        let hold = b === 2 && first !== "punish" ? l.feintHold * pace / speedUp : 0
        let w = first === "punish" ? Balance.enemy.minTelegraph * pace
            : first === "first" ? (shot ? shootWindUp : countIn) / speedUp
            : beatLen - (shot ? 0 : lungeDuration)
        if (shot) {
            body.linearVelocity = Qt.point(0, 0)
            feintHold = hold
            _attackTimer = telegraphTime(w) + hold
            windUpLength = _attackTimer
            windUps++
            aiState = "shoot"
        } else {
            windUp(w, hold)
        }
    }
    // The string is over: it retreats (Balance.lead.retreat), the Warden
    // too (issue #368), then goes for the knight again. A spitter shoots
    // again after its cooldown
    function _endString() {
        _clearString()
        if (ranged) _shootTimer = shootCooldown
        body.linearVelocity = Qt.point(0, 0)
        _retreat()
    }
    // The retreat (Balance.lead.retreat, issue #363): one beat of its pace,
    // counted on the physics steps. It steps back along (_backX, _backY),
    // back the way its last blow came - a lunge ends on the knight, so
    // where the knight stands says little -, back wu over the first step
    // of the beat, then stands; it strikes nobody until the beat is over,
    // and goes for the knight then
    property real _backX: 0
    property real _backY: 0
    property real _retreatLen: 0
    function _retreat() {
        let len = Math.sqrt(_dirToTargetX * _dirToTargetX + _dirToTargetY * _dirToTargetY)
        _backX = len > 0.01 ? -_dirToTargetX / len : 0
        _backY = len > 0.01 ? -_dirToTargetY / len : 0
        _retreatLen = beatLen
        _attackTimer = beatLen
        attackCooldown = 0
        aiState = "retreat"
    }
    function _stepRetreat() {
        if (_attackTimer <= 0) {
            body.linearVelocity = Qt.point(0, 0)
            aiState = "chase"
            _recalcChasePath()
            return
        }
        let r = Balance.lead.retreat
        let stepT = r.step * _retreatLen
        let speed = stepT > 0 ? r.back / stepT : 0
        // Negate Y for world-to-screen
        body.linearVelocity = _retreatLen - _attackTimer < stepT - 1e-6
            ? Qt.point(_backX * speed, -_backY * speed) : Qt.point(0, 0)
    }
    function _clearString() {
        _string = []
        _beat = -1
        stringName = ""
        feintHold = 0
    }
    // A knight holding a charge, filling or full - this node's, or
    // another node's as its replicated action says
    function _holdsCharge(knight) {
        return !!knight && (knight.isCharging === true
                            || knight.actionState === 4 || knight.actionState === 5)
    }
    // Whether a lead strikes first: at its knight, in sight within
    // lead.reach, holding a charge, as soon as it may attack - not in a
    // rest of a string, its recovery or its retreat (issue #363), the
    // Warden's too (issue #368)
    function _punishes(dist, canSee) {
        return lead && canSee && attackCooldown <= 0 && dist <= Balance.lead.reach + bulk
            && _holdsCharge(target)
    }
    // An attack at the knight: a lead's string, any other enemy's lunge
    function _attack() {
        if (!lead || !beginString(-1, false)) windUp(windUpDuration)
    }

    // The knight has fallen: drop the target, stand still and stop thinking.
    // A lunge or shot still winding up never lands.
    function halt() {
        halted = true
        target = null
        _clearString()
        if (opening) {
            opening = false
            _setStance(1)
        }
        aiState = "idle"
        staggerWobble.stop()
        rotation = 0
        body.linearVelocity = Qt.point(0, 0)
    }

    // Its knight's player left the session: the knight is gone, and so is
    // an attack wound up against it. The next think picks the nearest
    // knight still there
    function dropTarget() {
        target = null
        targetId = ""
        parryWindow = false
        _attackTimer = 0
        _clearString()
        if (["telegraph", "crush", "lunge", "shoot", "chase", "kite", "bash"].indexOf(aiState) >= 0) {
            aiState = "patrol"
            followPath.running = false
            followPath.wpsWu = []
            if (_knockT <= 0) body.linearVelocity = Qt.point(0, 0)
        }
    }

    function updateAI(dt) {
        if (halted) return
        if (_knockT > 0) return
        // The Warden asleep: it stands until its room shuts
        if (dormant) {
            body.linearVelocity = Qt.point(0, 0)
            return
        }
        // In a session it goes for the nearest knight still standing; an
        // attack under way stays on the knight it wound up against
        if (gameWorld && gameWorld.enemiesChooseTarget
            && aiState !== "telegraph" && aiState !== "crush" && aiState !== "lunge"
            && aiState !== "shoot" && aiState !== "bash") {
            target = gameWorld.nearestKnight(xWu, yWu)
            targetId = gameWorld.knightIdOf(target)
        }
        if (!target || !gameWorld) {
            aiState = "patrol"
            return
        }

        if (attackCooldown > 0) attackCooldown -= dt
        if (_shootTimer > 0) _shootTimer -= dt
        _pathRecalcTimer -= dt
        if (lead && !opening) _restStance(dt)

        let dx = target.xWu - aimXWu
        let dy = target.yWu - aimYWu
        let dist = Math.sqrt(dx * dx + dy * dy)
        let canSee = _sees(target)
        if (canSee) {
            _unseenT = 0
            _lastKnownTargetPos = _centreOf(target)
        } else {
            _unseenT += dt
        }

        // Thawed from a stun (Balance.stun) since its last thought: it
        // chases, and its next attack waits for the thought after, so a
        // think that falls on the thaw's own step does not wind up out of
        // the freeze (issue #325, found with the swift boots)
        if (_thawed) {
            _thawed = false
            if (aiState === "chase") return
        }

        switch (aiState) {
        case "patrol":
            if (canSee && dist <= Balance.enemy.sightRange) {
                console.log("[Enemy] Spotted player!")
                if (_watches()) {
                    _watch()
                    break
                }
                if (watcher) _awake = true
                aiState = "chase"
                _recalcChasePath()
            } else if (followPath.wpsWu.length === 0) {
                _setupPatrol()
            } else if (!followPath.running) {
                followPath.running = true
            }
            break

        case "chase":
            if (_unseenT >= Balance.enemy.giveUpAfter) {
                _giveUp()
                break
            }
            {
                let door = gameWorld.closedDoorAhead ? gameWorld.closedDoorAhead(enemy) : ""
                if (door !== "") {
                    _startBash(door)
                    break
                }
            }
            if (ranged) {
                // A shooter turns to kiting when in range with LOS
                if (canSee && dist < shootRange) {
                    aiState = "kite"
                } else if (_pathRecalcTimer <= 0) {
                    _recalcChasePath()
                    _pathRecalcTimer = Balance.enemy.repathInterval
                }
            } else {
                if (enemyType === "guardian") _lerpFacing(dy, dx, dt)
                if (_punishes(dist, canSee)) {
                    beginString(-1, true)
                    break
                }
                if (enemyType === "grunt" && !_committed && canSee && dist < Balance.enemy.circleRange) {
                    // Rolled from the level's attack rolls, so a seed
                    // circles the same way every time
                    let ct = Balance.enemy.circleTime
                    let roll = gameWorld && gameWorld.rollAttack ? () => gameWorld.rollAttack() : Math.random
                    _circleT = ct[0] + roll() * (ct[1] - ct[0])
                    _circleDir = roll() < 0.5 ? 1 : -1
                    aiState = "circle"
                    break
                }
                if (dist < lungeRange + bulk && canSee) {
                    _committed = false
                    // Capture direction to target for wind-up/lunge
                    let len = Math.max(0.01, dist)
                    _dirToTargetX = dx / len
                    _dirToTargetY = dy / len
                    _attack()
                } else if (_pathRecalcTimer <= 0) {
                    _recalcChasePath()
                    _pathRecalcTimer = Balance.enemy.repathInterval
                }
            }
            break

        case "watch":
            // A lead watching its room's other enemies fight: it steps
            // forward once the last of them is down
            if (!_watches()) {
                _stepForward()
                break
            }
            _standBack(dx, dy, dist, dt)
            break

        case "circle":
            // Grunt: round the knight at circleDist, sizing it up
            if (!canSee) {
                aiState = "chase"
                _recalcChasePath()
                break
            }
            _circleT -= dt
            if (_punishes(dist, canSee)) {
                beginString(-1, true)
                break
            }
            if (dist < lungeRange * Balance.enemy.circleStrikeIn && attackCooldown <= 0) {
                let len = Math.max(0.01, dist)
                _dirToTargetX = dx / len
                _dirToTargetY = dy / len
                _committed = false
                _attack()
                break
            }
            if (_circleT <= 0) {
                // Its mind made up: in it goes
                _committed = true
                aiState = "chase"
                _recalcChasePath()
                break
            }
            {
                let len = Math.max(0.01, dist)
                let ndx = dx / len, ndy = dy / len
                let s = Balance.enemy.circleSpeed
                let radial = Math.max(-1, Math.min(1, (dist - Balance.enemy.circleDist) * 1.5))
                let vx = -ndy * _circleDir * s + ndx * radial * s
                let vy = ndx * _circleDir * s + ndy * radial * s
                body.linearVelocity = Qt.point(vx, -vy)
            }
            break

        case "kite":
            // Spitter: maintain distance, retreat if too close, advance if too far
            if (!canSee) {
                aiState = "chase"
                _recalcChasePath()
                break
            }
            {
                let len = Math.max(0.01, dist)
                let ndx = dx / len
                let ndy = dy / len
                if (dist < preferredDist * Balance.enemy.tooClose) {
                    // Too close — retreat
                    body.linearVelocity = Qt.point(
                        -ndx * kiteSpeed, ndy * kiteSpeed)
                } else if (dist > preferredDist * Balance.enemy.tooFar) {
                    // Too far — approach
                    body.linearVelocity = Qt.point(
                        ndx * chaseSpeed, -ndy * chaseSpeed)
                } else {
                    // Good range — strafe slightly
                    body.linearVelocity = Qt.point(
                        -ndy * patrolSpeed, -ndx * patrolSpeed)
                }
            }
            // A lead: a charge in reach is shot at once, and it
            // shoots in strings
            if (_punishes(dist, canSee)) {
                beginString(-1, true)
                break
            }
            if (lead && _shootTimer <= 0 && dist <= shootRange && attackCooldown <= 0
                    && beginString(-1, false))
                break
            // Shoot when cooldown ready
            if (_shootTimer <= 0 && dist <= shootRange) {
                _shootTimer = shootCooldown
                _attackTimer = telegraphTime(shootWindUp)
                aimShot(target)
                aiState = "shoot"
            }
            break

        case "shoot":
        case "bash":
            // Holds still while the shot or the bash winds up; _stepAttack
            // fires it
            body.linearVelocity = Qt.point(0, 0)
            break

        case "telegraph":
        case "crush":
            // Pull backward (wind-up) — negate Y for world-to-screen;
            // _stepAttack starts the lunge, which it also runs. A feint
            // stands still while it holds
            body.linearVelocity = feinting ? Qt.point(0, 0) : Qt.point(
                -_dirToTargetX * windUpSpeed,
                _dirToTargetY * windUpSpeed)
            break

        case "frozen":
            // A knight's stun (stun): it stands; _stepAttack thaws it
            body.linearVelocity = Qt.point(0, 0)
            break

        case "stagger":
            body.linearVelocity = Qt.point(0, 0)
            if (_attackTimer <= 0) {
                staggerWobble.stop()
                enemy.rotation = 0
                if (opening) {
                    opening = false
                    _setStance(1)
                }
                aiState = "chase"
            }
            break

        case "recovery":
            // After an attack, or a rest of a string (_stepAttack runs
            // it), which stands its beat whatever the knight does, the
            // Warden's too (issue #363, #368)
            body.linearVelocity = Qt.point(0, 0)
            if (enemyType === "guardian") _lerpFacing(dy, dx, dt)
            if (attackCooldown <= 0 && _beat < 0)
                aiState = "chase"
            break
        }
    }

    // Winds up a lunge of seconds, or now and then a crushing blow of
    // crushWindUp; the roll is the level's, so a seed plays
    // the same fight. A feint holds hold seconds more; a crushing blow is
    // no feint
    function windUp(seconds, hold) {
        let crush = crushChance > 0 && gameWorld && gameWorld.rollAttack
            && gameWorld.rollAttack() < crushChance
        feintHold = crush || !(hold > 0) ? 0 : hold
        _attackTimer = telegraphTime(crush ? crushWindUp : seconds) + feintHold
        windUps++
        aiState = crush ? "crush" : "telegraph"
    }

    function _lerpFacing(dy, dx, dt) {
        let targetAngle = Math.atan2(dy, dx) * 180 / Math.PI
        let diff = targetAngle - facingAngle
        while (diff > 180) diff -= 360
        while (diff < -180) diff += 360
        let maxRot = shieldRotSpeed * dt
        facingAngle += Math.max(-maxRot, Math.min(maxRot, diff))
    }

    // ---- a lead watching (Balance.lead.watch, issue #366) ----
    // Whether it watches now: a room's lead, no Warden, never woken, with
    // another enemy of its room still standing (Game.roomFellows)
    function _watches() {
        return watcher && !_awake && roomIndex >= 0 && !!gameWorld && !!gameWorld.roomFellows
            && gameWorld.roomFellows(enemy) > 0
    }
    function _watch() {
        followPath.running = false
        body.linearVelocity = Qt.point(0, 0)
        aiState = "watch"
    }
    // It stands, facing the knight; a knight within watch.keep wu it backs
    // away from at its patrol speed
    function _standBack(dx, dy, dist, dt) {
        if (enemyType === "guardian") _lerpFacing(dy, dx, dt)
        let w = Balance.lead.watch
        if (dist >= w.keep || dist < 0.01) {
            body.linearVelocity = Qt.point(0, 0)
            return
        }
        // Negate Y for world-to-screen
        body.linearVelocity = Qt.point(-dx / dist * patrolSpeed, dy / dist * patrolSpeed)
    }
    // Its watch is over: it goes for the knight, woken for good, and
    // growls (onAiStateChanged)
    function _stepForward() {
        _awake = true
        body.linearVelocity = Qt.point(0, 0)
        _unseenT = 0
        if (target) _lastKnownTargetPos = _centreOf(target)
        aiState = "chase"
        _recalcChasePath()
        console.log("[Enemy] The lead steps forward")
    }

    // The knight out of sight, the hunt is over: back to the patrol
    function _giveUp() {
        console.log("[Enemy] Lost target, returning to patrol")
        aiState = "patrol"
        _unseenT = 0
        _setupPatrol()
    }

    // The chase heads for the knight while it is seen, else for where it
    // was seen last
    function _recalcChasePath() {
        if (!target || !gameWorld) return
        let goal = _unseenT > 0 && _lastKnownTargetPos ? _lastKnownTargetPos
                                                       : _centreOf(target)
        let path = gameWorld.findPath(centreXWu, centreYWu, goal.x, goal.y)
        if (path.length > 1) {
            // Skip first waypoint (our current cell)
            followPath.wpsWu = path.slice(1)
        } else if (path.length === 1) {
            followPath.wpsWu = path
        }
        // If no path found, keep current path (or stop)
    }

    // Patrol near its spawn: from the cell there to up to two cells beside
    // it and back, each a straight walk between cell centres, which its
    // centre can reach. A cell beside is one it walks to straight: no
    // wall, no breakable, no shut door between. Pushed away from its spawn
    // behind a wall, it patrols round the cell it stands in (issue #184)
    function _setupPatrol() {
        if (!gameWorld) return
        let cs = gameWorld.cellSize
        let cellCentre = (x, y) => Qt.point(Math.floor(x / cs) * cs + cs / 2,
                                            Math.floor(y / cs) * cs + cs / 2)
        let open = (from, to) => {
            let gx = Math.floor(to.x / cs), gy = Math.floor(to.y / cs)
            return gx >= 0 && gx < gameWorld.gridWidth && gy >= 0 && gy < gameWorld.gridHeight
                && gameWorld.grid[gy][gx] !== gameWorld.cellWall
                && !(gameWorld.breakableAt && gameWorld.breakableAt(gx + "," + gy))
                && gameWorld.hasLineOfSight(from.x, from.y, to.x, to.y)
        }
        let here = Qt.point(centreXWu, centreYWu)
        let home = cellCentre(_spawnXWu + widthWu / 2, _spawnYWu - heightWu / 2)
        if (!open(here, home)) home = cellCentre(here.x, here.y)
        let r = Balance.enemy.patrolRadius
        let offsets = [
            Qt.point(home.x - r, home.y),
            Qt.point(home.x + r, home.y),
            Qt.point(home.x, home.y + r),
            Qt.point(home.x, home.y - r)
        ]
        // Home first, the walk there straight from where it stands
        let wps = [home]
        for (let p of offsets) {
            let c = cellCentre(p.x, p.y)
            if (open(home, c)) wps.push(c, home)
            if (wps.length >= 5) break
        }
        followPath.wpsWu = wps
    }

    function performAttack() {
        // Another node's knight: that node checks the reach and takes the hit
        if (target && !target.takeDamage && target.nodeId !== undefined) {
            if (gameWorld) gameWorld.strikeKnight(target, enemy, atk, xWu, yWu)
            return
        }
        if (target && target.takeDamage) {
            let dx = target.xWu - aimXWu
            let dy = target.yWu - aimYWu
            let dist = Math.sqrt(dx * dx + dy * dy)
            if (dist < Balance.enemy.lungeHitRange + bulk) {
                let result = target.takeDamage(atk, xWu, yWu, widthWu, crushing,
                                               _dirToTargetX, _dirToTargetY, perfectFrames)
                // A blocked blow throws it back, a perfect block staggers
                // it, a crushing blow's for the full stagger; the knight
                // sounds its own block or hurt, so the lunge plays nothing
                // here
                if (result === "blocked") recoil(target)
                if (result === "perfect") perfectBlocked()
                strikeMet(result)
                // A lead's blow the held shield stopped: a riposte's
                // window opens (Balance.lead.riposte, issue #365)
                if (result === "blocked" && target.riposteOpen) target.riposteOpen(enemy)
                if (result !== "hit") return
                console.log("[Enemy] Lunge hit! Dealt", atk, "damage")
            }
        }
    }

    // Thrown back off a knight's shield that stopped its blow, by
    // Balance.block.recoil wu. A knockback fades out step by step, so it
    // covers speed times the sum of its steps' shares of the speed
    function recoil(knight) {
        if (Balance.block.recoil <= 0) return
        // A hit stop steps the world by 0 s (issue #138): the sum runs on
        // a normal step then, or it never ends
        let dt = world.timeStep > 0 ? world.timeStep : 1 / 60, per = 0
        for (let t = knockDuration; t > 1e-9; t -= dt) per += t / knockDuration * dt
        shove(xWu - knight.xWu, yWu - knight.yWu, Balance.block.recoil / per)
    }

    // How long a perfect block of the attack under way staggers it
    function perfectStagger() {
        return crushing ? Balance.enemy.stagger : Balance.knight.perfectBlockStagger
    }
    // A knight blocked its blow perfectly: a lead's stance breaks, any
    // other enemy staggers
    function perfectBlocked() {
        if (lead) open("perfect")
        else stagger(perfectStagger())
    }

    // A shot flies centre to centre: from its centre at the knight's. Aimed
    // corner to corner it passed a knight standing at a slant up to half
    // its width off its centre, along its side and past the shield's arc
    function aimShot(knight) {
        let c = _centreOf(knight)
        let dx = c.x - centreXWu, dy = c.y - centreYWu
        let len = Math.max(0.01, Math.sqrt(dx * dx + dy * dy))
        _dirToTargetX = dx / len
        _dirToTargetY = dy / len
    }
    function fireProjectile() {
        // A slinger's shot is a metal ball, from its centre (Balance.ball)
        if (slinger) {
            if (gameWorld && gameWorld.spawnBall)
                gameWorld.spawnBall(centreXWu, centreYWu, _dirToTargetX, _dirToTargetY, atk, perfectFrames, enemy)
            return
        }
        if (gameWorld && gameWorld.spawnProjectile) {
            let half = Balance.projectile.size / 2
            gameWorld.spawnProjectile(centreXWu - half, centreYWu + half, _dirToTargetX, _dirToTargetY, atk,
                                      perfectFrames, enemy)
            if (gameWorld.playSpitShot) gameWorld.playSpitShot(xWu, yWu)
            console.log("[Enemy] Spitter fired projectile!")
        }
    }

    // Staggered for seconds, for the table's enemy.stagger without them.
    // A room's lead does not flinch: only an opening (open) staggers it.
    // One frozen by a stun stays frozen until it thaws
    function stagger(seconds) {
        if (lead) return
        let t = seconds === undefined ? Balance.enemy.stagger : seconds
        if (remote) {
            if (gameWorld) gameWorld.strikeEnemy(enemy, {kind: "stagger", seconds: t})
            return
        }
        if (aiState === "frozen") return
        parryWindow = false
        _attackTimer = t
        aiState = "stagger"
        staggerWobble.restart()
    }

    // A knight's stun (Balance.stun, issue #318) reached it: a weak or
    // normal enemy freezes for seconds, stun.freeze without them - it
    // neither moves nor strikes, an attack under way is over, and a
    // stun on a frozen one freezes it anew -; a room's lead or the Warden
    // loses the wind-up it is in (interrupt). Where it is remote the host
    // applies it, judging a lead's wind-up by its own state, and every
    // screen shows it. Returns what it does: "frozen", "interrupted", or
    // "" for nothing - where it is remote, as the state shown here tells
    signal stunned(string what)
    function stun(seconds) {
        if (destroyed || dormant || halted || _held()) return ""
        let t = seconds === undefined ? Balance.stun.freeze : seconds
        let what = !lead ? "frozen" : _windingUp() ? "interrupted" : ""
        if (remote) {
            if (gameWorld) gameWorld.strikeEnemy(enemy, {kind: "stun", seconds: t})
            return what
        }
        if (what === "interrupted") _interrupt()
        else if (what === "frozen") _freeze(t)
        if (what !== "") stunned(what)
        return what
    }
    // A wind-up at the knight is under way: a strike's, a crushing
    // blow's or a shot's
    function _windingUp() {
        return aiState === "telegraph" || aiState === "crush" || aiState === "shoot"
    }
    function _freeze(t) {
        parryWindow = false
        crushing = false
        _knockT = 0
        _bashCell = ""
        _clearString()
        body.linearVelocity = Qt.point(0, 0)
        _attackTimer = Math.max(aiState === "frozen" ? _attackTimer : 0, t)
        if (aiState === "stagger") {
            staggerWobble.stop()
            rotation = 0
        }
        aiState = "frozen"
        console.log("[Enemy] Frozen for", t, "s")
    }
    // The lead's wind-up is over before its blow: no blow comes of it, its
    // string ends, and it goes for the knight again at once - no recovery,
    // so a charged swing finds no opening, and no stagger: its stance
    // stays as it was
    function _interrupt() {
        parryWindow = false
        crushing = false
        _clearString()
        _attackTimer = 0
        body.linearVelocity = Qt.point(0, 0)
        aiState = "chase"
        _recalcChasePath()
        console.log("[Enemy] Lead's wind-up interrupted")
    }

    // A lead's stance breaks (issue #271): cause is what broke it,
    // "parry", "perfect", "heavy", "worn", "shot" (a shot sent back,
    // Balance.projectile) or "ball" (a metal ball a shield bounced,
    // Balance.ball). It staggers for Balance.lead.openingTime, every
    // blow then doing openingDamage times its damage, and its attack under
    // way is over. Where it is remote the
    // host breaks it, and every screen shows the opening. An enemy that is
    // no lead, or a lead already open, stays as it is
    signal opened(string cause)
    function open(cause) {
        if (!lead || opening || destroyed) return
        if (remote) {
            if (gameWorld) gameWorld.strikeEnemy(enemy, {kind: "open", cause: cause})
            return
        }
        parryWindow = false
        crushing = false
        _knockT = 0
        _clearString()
        body.linearVelocity = Qt.point(0, 0)
        _setStance(0)
        opening = true
        _attackTimer = Balance.lead.openingTime
        aiState = "stagger"
        staggerWobble.restart()
        console.log("[Enemy] Lead opened by", cause)
        opened(cause)
    }
    // The stance, kept to steps of 1/20 where it shows
    function _setStance(v) {
        _stanceLeft = Math.max(0, Math.min(1, v))
        stance = Math.round(_stanceLeft * 20) / 20
    }
    // A blow outside an opening wears the stance, a charged swing more; a
    // worn stance breaks. A bolt's (spare) wears it, but never below one
    // wear, so it never breaks it (Balance.bolt)
    function _wearStance(heavy, spare) {
        let w = Balance.lead
        let left = _stanceLeft - (heavy === true ? w.heavyWear : w.wear)
        if (spare === true) left = Math.max(left, Math.min(_stanceLeft, w.wear))
        _wear(left)
    }
    function _wear(left) {
        _stanceRest = 0
        _setStance(left)
        if (_stanceLeft <= 1e-6) open("worn")
    }
    // What a knight made of a strike of its - a lunge, a shot or a metal
    // ball -, result as Player.takeDamage says it (issue #364): a held
    // shield that stopped it ("blocked")
    // wears a lead's stance by Balance.lead.blockWear, and a worn one
    // breaks; a strike that hit the knight steadies it, Balance.lead.steady
    // of it back, the Warden's too (issue #368). A perfect block opens it
    // (perfectBlocked). Where it is remote the host applies it, and every
    // screen shows the stance
    function strikeMet(result) {
        if (!lead || opening || destroyed) return
        if (result !== "blocked" && result !== "hit") return
        if (remote) {
            if (gameWorld) gameWorld.strikeEnemy(enemy, {kind: "met", result: result})
            return
        }
        if (result === "blocked") _wear(_stanceLeft - Balance.lead.blockWear)
        else _setStance(_stanceLeft + Balance.lead.steady)
    }
    // No blow for regenDelay seconds: the stance comes back
    function _restStance(dt) {
        _stanceRest += dt
        if (_stanceLeft < 1 && _stanceRest >= Balance.lead.regenDelay)
            _setStance(_stanceLeft + Balance.lead.regen * dt)
    }
    // Whether a blow breaks a lead's stance, judged on the striker's
    // screen: a parry. A charged swing in a rest or the retreat lands
    // whole and opens nothing (issue #364), on the Warden too (issue
    // #368). Its cause, or "" for a blow that does not
    function _opens(heavy, parried) {
        if (!lead || opening) return ""
        if (parried === true) return "parry"
        return ""
    }
    // The share of a blow a lead takes outside an opening, by the moment it
    // lands in, judged on the striker's screen as the number over it shows
    // it (Balance.lead, issue #364): guard of it into its guard, all of it
    // in a rest of its string, its recovery or its retreat, the Warden as
    // any lead (issue #368)
    function leadShare() {
        return aiState === "recovery" || aiState === "retreat" ? 1 : Balance.lead.guard
    }

    function onCollision(other) {}

    function _isShieldFacing(attackerX, attackerY) {
        let dx = attackerX - xWu
        let dy = attackerY - yWu
        let angleToAttacker = Math.atan2(dy, dx) * 180 / Math.PI
        let angleDiff = angleToAttacker - facingAngle
        while (angleDiff > 180) angleDiff -= 360
        while (angleDiff < -180) angleDiff += 360
        return Math.abs(angleDiff) <= shieldArc
    }

    // What a blow of amount from (attackerX, attackerY) does: the damage
    // and whether a guardian's shield took it. A heavy blow (the knight's
    // charged swing) goes through the shield, and a lead's retreat has it
    // down (Balance.lead.retreat). On a lead (Balance.lead) a
    // blow in an opening does openingDamage times as much, the one that
    // opens it (opens, its cause) all of it, a riposte (whole,
    // Balance.lead.riposte) all of it and past the shield, any other its
    // share by the moment it lands in (leadShare)
    function _blow(amount, attackerX, attackerY, heavy, opens, whole) {
        let finalDamage = Math.max(Balance.minDamage, amount - def)
        // Guardian frontal shield
        let blocked = false
        if (enemyType === "guardian" && aiState !== "stagger" && aiState !== "frozen"
            && aiState !== "retreat" && heavy !== true && whole !== true
            && attackerX !== undefined && _isShieldFacing(attackerX, attackerY)) {
            finalDamage = Math.floor(finalDamage * Balance.enemy.blockedShare)
            blocked = true
        }
        if (lead && opening)
            finalDamage = Math.floor(finalDamage * Balance.lead.openingDamage)
        else if (lead && !opens && whole !== true)
            finalDamage = Math.max(Balance.minDamage, Math.round(finalDamage * leadShare()))
        return {damage: finalDamage, blocked: blocked}
    }

    // The impact a blow makes: a heavy one its own
    function _hitKind(blocked, heavy) {
        return blocked ? "enemyBlocked" : heavy === true ? "heavyHit" : "enemyHit"
    }

    // The descent intro holds the world: no blow lands (issue #316)
    function _held() { return !!gameWorld && gameWorld.introHeld === true }
    // This node's knight struck the enemy; heavy for its charged swing,
    // parried for a swing into its parry window, riposte for a riposte
    // (Balance.lead.riposte, issue #365), which lands whole on a lead,
    // the Warden too (issue #368). This screen judges whether the blow
    // breaks a lead's stance. Returns the damage it does
    function takeDamage(amount, attackerX, attackerY, heavy, parried, riposte) {
        return _struck(amount, attackerX, attackerY, heavy, _opens(heavy, parried), false,
                       riposte === true && riposteable)
    }
    // A shot this node's knight sent back with a perfect block hit it
    // (Balance.projectile, issue #283), or a metal ball its shield bounced
    // (Balance.ball, issue #322, cause "ball"), coming from (attackerX,
    // attackerY): a blow of amount that opens a lead, as a parry does,
    // landing whole. Returns the damage it does
    function takeShot(amount, attackerX, attackerY, cause) {
        return _struck(amount, attackerX, attackerY, false, lead && !opening ? (cause || "shot") : "")
    }
    // This node's knight's bolt hit it (Balance.bolt, issue #319), coming
    // from (attackerX, attackerY): a blow of amount as any other, but on a
    // lead's stance it never breaks it (spare). Returns the damage it does
    function takeBolt(amount, attackerX, attackerY) {
        return _struck(amount, attackerX, attackerY, false, "", true)
    }
    // This node's knight's blow, opens the cause it breaks a lead's
    // stance with, or ""; spare for a bolt's, which wears it but never
    // breaks it; whole for a riposte's, which lands whole
    function _struck(amount, attackerX, attackerY, heavy, opens, spare, whole) {
        if (_held()) return 0
        if (dormant) return _glance(attackerX, attackerY)
        if (!remote) return _takeBlow(amount, attackerX, attackerY, "", heavy, opens, spare, whole)
        // Remote: the hit looks and counts here, the host applies it
        let b = _blow(amount, attackerX, attackerY, heavy, opens, whole)
        let hdx = attackerX !== undefined ? xWu - attackerX : 0
        let hdy = attackerY !== undefined ? yWu - attackerY : 0
        if (gameWorld) {
            gameWorld.countFight("dealt", b.damage)
            gameWorld.impact(_hitKind(b.blocked, heavy), xWu, yWu, hdx, hdy, visual.color)
            gameWorld.strikeEnemy(enemy, {kind: "damage", amount: amount, x: attackerX, y: attackerY,
                                          heavy: heavy === true, opens: opens, spare: spare === true,
                                          whole: whole === true})
        }
        hitFlashAnimation.restart()
        if (_fx) hitSquash.restart()
        return b.damage
    }

    // A blow off the sleeping Warden's stone: a blocked hit's sparks on
    // this screen, no damage
    function _glance(attackerX, attackerY) {
        if (gameWorld && gameWorld.impact)
            gameWorld.impact("enemyBlocked", xWu, yWu, attackerX !== undefined ? xWu - attackerX : 0,
                             attackerY !== undefined ? yWu - attackerY : 0, Balance.boss.hexColor)
        return 0
    }

    // Host: the knight of node byId struck the enemy; that node drew the
    // hit and counted it, and judged whether it opens a lead (opens);
    // spare for a bolt's blow, whole for a riposte's
    function takeRemoteBlow(amount, attackerX, attackerY, byId, heavy, opens, spare, whole) {
        _takeBlow(amount, attackerX, attackerY, byId, heavy, opens || "", spare === true,
                  whole === true && riposteable)
    }

    // A blow from this node's knight (byId "") or another node's; opens
    // the cause it breaks a lead's stance with, or ""; spare for a bolt's,
    // which wears a lead's stance but never breaks it; whole for a
    // riposte's, which lands whole (Balance.lead.riposte)
    function _takeBlow(amount, attackerX, attackerY, byId, heavy, opens, spare, whole) {
        // Asleep, the Warden's stone takes nothing: its fight begins when
        // its room shuts, not with a blow from a knight its room let in
        // while another waits outside
        if (dormant || _held()) return 0
        if (opens && (!lead || opening)) opens = ""
        let b = _blow(amount, attackerX, attackerY, heavy, opens, whole)
        let finalDamage = b.damage
        let blocked = b.blocked
        let own = byId === ""

        hp = Math.max(0, hp - finalDamage)
        // A blow wakes a lead watching, or one patrolling, for good
        // (Balance.lead.watch)
        if (watcher) _awake = true
        if (aiState === "watch") _stepForward()
        if (gameWorld && own) gameWorld.countFight("dealt", finalDamage)
        console.log("[Enemy] Took", finalDamage, "damage, HP:", hp, blocked ? "(blocked)" : "")
        hitFlashAnimation.restart()
        let hdx = attackerX !== undefined ? xWu - attackerX : 0
        let hdy = attackerY !== undefined ? yWu - attackerY : 0
        _lastHitDx = hdx
        _lastHitDy = hdy
        if (gameWorld && own) {
            if (gameWorld.impact)
                gameWorld.impact(_hitKind(blocked, heavy), xWu, yWu, hdx, hdy, visual.color)
            else
                gameWorld.shake(blocked ? 0.5 : 1.5)
        }
        if (!blocked && hp > 0 && _fx)
            knockback(hdx, hdy, Balance.enemy.knockbackSpeed
                                * (heavy === true ? Balance.knight.heavyKnockback : 1))

        // Guardian counter-attacks after blocking
        if (blocked && aiState !== "telegraph" && aiState !== "crush" && aiState !== "lunge"
                && _beat < 0) {
            if (target) {
                let dx = target.xWu - xWu
                let dy = target.yWu - yWu
                let len = Math.max(0.01, Math.sqrt(dx * dx + dy * dy))
                _dirToTargetX = dx / len
                _dirToTargetY = dy / len
                // Faster counter, but no shorter than any telegraph; a
                // tough one may wind up a crushing blow instead
                windUp(windUpDuration * Balance.enemy.counterWindUp)
            }
        }

        // Getting hit while patrolling triggers chase
        if (aiState === "patrol" && target) {
            console.log("[Enemy] Hit while patrolling — chasing attacker!")
            _unseenT = 0
            _lastKnownTargetPos = _centreOf(target)
            aiState = "chase"
            _recalcChasePath()
        }

        if (hp <= 0) {
            die(byId)
            return finalDamage
        }
        if (boss) _bossMarks()
        // A lead: the blow breaks its stance, or wears it
        if (opens) open(opens)
        else if (lead && !opening) _wearStance(heavy, spare)
        return finalDamage
    }

    // The Warden's HP passed a mark of Balance.boss: phaseAt begins its
    // phase 2, waveAt calls its second wave; Game's BossFight brings the
    // adds and the zones
    function _bossMarks() {
        let b = Balance.boss
        if (phase === 1 && hp <= maxHp * b.phaseAt) {
            phase = 2
            console.log("[Enemy] The Warden's phase 2")
            if (gameWorld && gameWorld.bossMark) gameWorld.bossMark(enemy, "phase")
        }
        if (phase === 2 && !_waved && hp <= maxHp * b.waveAt) {
            _waved = true
            if (gameWorld && gameWorld.bossMark) gameWorld.bossMark(enemy, "wave")
        }
    }

    // byId: the node whose knight killed it, "" for this node's
    function die(byId) {
        console.log("[Enemy] Died!")
        let own = !byId
        destroyed = true
        // Gold where it fell; in a session only the host's enemies die here
        if (gameWorld && gameWorld.dropGold && !remote && !boss) gameWorld.dropGold(xWu, yWu, tier)
        // The Warden fell: its room opens, its gold and the victory
        if (gameWorld && gameWorld.bossFell && !remote && boss) gameWorld.bossFell(enemy)
        if (gameWorld) {
            // The killer's node draws the death, sounds it, counts the kill
            // and its chain
            if (!own)
                gameWorld.reportKill(byId, enemy, _lastHitDx, _lastHitDy, String(visual.color))
            else if (gameWorld.killLanded)
                gameWorld.killLanded(xWu, yWu, _lastHitDx, _lastHitDy, visual.color)
            else {
                gameWorld.spawnDeathParticles(xWu, yWu)
                gameWorld.playDeathBurst(xWu, yWu)
            }
        }
        // A replicated enemy goes on every node; Game destroys this item
        if (objectId !== "" && gameWorld && gameWorld.despawnEnemy(enemy)) return
        destroy()
    }
}
