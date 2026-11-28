pragma Singleton
import QtQuick

// Every fight number in one place: tuning the fight is an edit of this file.
// Distances in world units (wu), speeds in wu per second, times in seconds,
// angles in degrees from the facing direction. In the inspector,
// `eval JSON.stringify(Balance)` returns the whole table.
QtObject {

    // Damage taken is (attack - defense), never below this
    readonly property int minDamage: 1

    readonly property var knight: ({
        hp: 120,
        atk: 15,
        def: 5,
        mana: 40,
        moveSpeed: 7.5,
        // Melee: a swing hits in range and within the arc, each enemy once
        attackRange: 2.0,
        attackArc: 60,
        // Radius of the circle that finds melee candidates, in knight widths
        attackSensor: 1.5,
        swingDuration: 0.25,
        // The arc fades this long after the swing; the swing hits until
        // the fade is over
        swingFade: 0.1,
        attackCooldown: 0.5,
        // Damage of a swing, as a multiple of atk
        blockingSwing: 0.85,
        dashingSwing: 1.5,
        parrySwing: 2,
        // Shield: blocks hits from within the arc, lets this share through
        shieldArc: 60,
        blockedShare: 0.3,
        blockSpeed: 0.4,    // share of move and dash speed while blocking
        // Mana pays for what the knight does: a raised shield drains
        // blockDrain per second, a blow it stops costs blockMana, a dash
        // dashMana and a whirlwind whirlMana, its dash included. At 0 the
        // shield drops and does not rise again until a parry or the rest
        // below gives some back. Without the mana a dash does not start and
        // a whirlwind is a heavy swing; the knight shows noManaWord in
        // noManaColor, clicks empty and flashes the mana bar
        blockDrain: 1,
        blockMana: 6,
        dashMana: 8,
        whirlMana: 20,
        noManaWord: "NO MANA",
        noManaColor: "#C080FF",
        parryMana: 10,
        // With the shield down and no mana spent for manaRegenDelay
        // seconds, mana comes back at manaRegen per second: resting gives
        // the block back
        manaRegen: 4,
        manaRegenDelay: 1.5,
        // Perfect block: a shield raised at most this many physics steps
        // before a blow takes it whole - no damage, this much mana back,
        // and a lunging attacker staggers for this many seconds. Only a
        // shield that was down at least perfectBlockRearm steps before it
        // rose counts: one flicked up and down does not keep the window open
        perfectBlockFrames: 8,
        perfectBlockRearm: 12,
        perfectBlockMana: 5,
        perfectBlockStagger: 0.6,
        // Charged heavy swing: the left button released before chargeStart
        // swings at once. Held longer, the knight charges, moving at
        // chargeSpeed of its move speed; at chargeTime the charge is full
        // and a release swings a heavy blow: heavySwing times atk, within
        // heavyArc and heavyRange times attackRange, through a guardian's
        // shield (it staggers), knocking back heavyKnockback times as far.
        // Released before full, a normal swing; full, the charge is kept
        // until the button is let go. A hit cancels it. Once the heavy
        // swing's arc has faded the knight recovers heavyRecovery seconds
        // before it swings again (a parry with it takes that away, as a
        // parry does a swing's cooldown); a heavy swing that hit no enemy
        // leaves it open for that time, no shield and no dash
        chargeStart: 0.2,
        chargeTime: 0.6,
        chargeSpeed: 0.55,
        heavySwing: 2.5,
        heavyArc: 180,
        heavyRange: 1.25,
        heavyKnockback: 2,
        heavyRecovery: 0.5,
        // Whirlwind: Q with full momentum (Balance.momentum) spins the
        // knight forward, whirlSpeed for whirlDuration seconds along its
        // way or facing, no damage taken, and hits every standing enemy
        // within whirlReach of it, centre to centre, once, for whirlSwing
        // times atk, through a guardian's shield. A dash cancels a charge
        whirlDuration: 0.35,
        whirlSpeed: 22.0,
        whirlReach: 1.6,
        whirlSwing: 2,
        // After a hit the shield did not stop, no damage taken for this long
        hurtGrace: 0.5,
        // A landed hit, or a crushing blow through the held shield, throws
        // the knight knockback wu back along the blow, fading out over
        // knockbackDuration seconds; a wall stops it
        knockback: 1.3,
        knockbackDuration: 0.15,
        // Dash: no damage taken while it lasts
        dashSpeed: 40.0,
        dashDuration: 0.15,
        dashCooldown: 0.8,
        // A blocking dash pushes enemies away at this speed
        pushSpeed: 20.0
    })

    // A blow the knight's shield stops reads as a success, not a smaller
    // hit. The shield arc flashes white for flash seconds and swells to
    // bump times its size; the knight's own screen freezes for freeze
    // seconds, takes this much trauma and a kick of kick wu; sparks fly;
    // the shield's clang plays pitch semitones up; the attacker recoils
    // recoil wu off the shield
    readonly property var block: ({
        flash: 0.14,
        bump: 1.25,
        freeze: 0.045,
        trauma: 0.2,
        kick: 0.1,
        sparks: 12,
        pitch: 0,
        recoil: 0.3
    })

    // A perfect block (knight.perfectBlockFrames) reads as more than a
    // block: the shield flashes for flash seconds and swells to bump times
    // its size, the knight glows pale blue for glow seconds; sparks fly
    // around a ring; the knight's own screen freezes for freeze seconds at
    // freezeScale of its speed, takes this much trauma, flashes
    // flashColor for screenFlash seconds at screenFlashOpacity and pulses
    // by pulse over pulseTime seconds; the shield's clang plays pitch
    // semitones up, brighter
    readonly property var perfectBlock: ({
        flash: 0.26,
        bump: 1.5,
        glow: 0.22,
        sparks: 18,
        freeze: 0.09,
        freezeScale: 0.1,
        trauma: 0.28,
        flashColor: "#DDF4FF",
        screenFlash: 0.07,
        screenFlashOpacity: 0.22,
        pulse: 0.5,
        pulseTime: 0.22,
        pitch: 5
    })

    // The charged heavy swing (knight.charge...) reads as a commitment: the
    // sword, held out the way the knight faces, goes from the knight's
    // blade colour to glow as it charges, a shine running along it;
    // when full a ring of ringColor flashes out to ringScale times the
    // knight's size over ring seconds with a tick pitch semitones up. The
    // heavy swing plays the swing sample swingPitch semitones; its hit
    // throws sparks and a ring, and the knight's own screen freezes for
    // freeze seconds with this much trauma and a kick of kick wu
    readonly property var heavy: ({
        glow: "#FFF2C0",
        ringColor: "#FFFFFF",
        ring: 0.2,
        ringScale: 2.2,
        tickPitch: 12,
        swingPitch: -5,
        sparks: 16,
        freeze: 0.09,
        trauma: 0.35,
        kick: 0.2
    })

    // The whirlwind (knight.whirl...) reads as a blade tornado: the blade
    // spins turns times round the knight in glow over the whirl, its
    // smear covering up to smear degrees; as it starts a ring of glow
    // flashes and sparks fly along the dash, and the knight's own screen
    // takes this much trauma and a kick of kick wu. It plays the swing
    // sample swingPitch semitones, and the knight shouts, shoutPitch
    // semitones, at shoutVolume;
    // each enemy it hits takes a heavy hit's impact
    readonly property var whirl: ({
        glow: "#FFF2C0",
        turns: 2,
        smear: 270,
        sparks: 14,
        trauma: 0.3,
        kick: 0.25,
        swingPitch: -8,
        shoutPitch: -3,
        shoutVolume: 0.9
    })

    // A hit that lands reads as a hurt, not as the grace after it: the
    // knight turns color for flash seconds before the white flicker, and
    // the HP it lost stays on the HP bar as a pale chunk that drains away
    // over chunkDrain seconds
    readonly property var hurt: ({
        color: "#FF5040",
        flash: 0.06,
        chunkDrain: 0.4
    })

    // The shield shows how much mana is left. Below lowShare of the
    // knight's mana its arc thins and blinks blink times a second; at 0 it
    // breaks into shards grey pieces that fly apart for shardTime seconds,
    // and the mana bar flashes barColor barFlashes times, each barFlash
    // seconds long - as it does for a right-click with no mana
    readonly property var shieldBreak: ({
        lowShare: 0.25,
        blink: 4,
        shards: 3,
        shardTime: 0.3,
        barColor: "#FF3030",
        barFlashes: 2,
        barFlash: 0.12
    })

    // While an enemy winds up, a ring in its telegraph colour closes from
    // from times its size onto its outline, on the physics steps, and
    // reaches it on the step the lunge's parry window opens. It is
    // thickness of the enemy's width thick, drawn at this opacity, and
    // flashColor while the window is open. A spitter's shot gets the same
    // ring, closing as the shot leaves, without the flash
    readonly property var parryRing: ({
        from: 2,
        thickness: 0.06,
        opacity: 0.9,
        flashColor: "#FFFFFF"
    })

    // Momentum, the whirlwind's price: max pips, earned by blows that land
    // - a swing or a heavy blow that hits swing or heavy (once a swing,
    // however many it hits), a parry parry, a bash that shoves bash, a
    // perfect block perfectBlock. Q with all of them whirls and spends
    // them; short of max it flashes the pips for flash seconds. A fall
    // loses them, a new level keeps them
    readonly property var momentum: ({
        max: 4,
        swing: 1,
        heavy: 1,
        parry: 2,
        bash: 1,
        perfectBlock: 2,
        flash: 0.4,
        color: "#FFC85A"
    })

    // The knight's special (issue #317): one of order, picked for each
    // dungeon before its descent intro counts, let loose with the
    // special's button (Q, R2) for its mana; the smith's balanced blade
    // lowers it (shop.bladeShare). Each has a name, a line of what it
    // does and its mana; momentum: it also needs full momentum, as the
    // whirlwind does. Only the ones ready are in the game and offered;
    // with one the choice does not show and the knight has that one. A
    // choice holds for its dungeon and the camp after it, and the next
    // choice starts on it. The choice's cards are cardWidth px wide; the
    // one under the keys or the stick is drawn in pickColor
    readonly property var specials: ({
        order: ["whirlwind", "stun", "bolt"],
        whirlwind: { name: "Whirlwind", line: "Spin forward through every enemy in reach. Needs full momentum.",
                     mana: knight.whirlMana, momentum: true, ready: true },
        stun: { name: "Stun", line: "Bash with the shield: small enemies around you freeze.",
                mana: stun.mana, momentum: false, ready: true },
        bolt: { name: "Bolt", line: "A blast along your aim hurts the first enemy it meets.",
                mana: bolt.mana, momentum: false, ready: true },
        cardWidth: 220,
        pickColor: "#E8C35A"
    })

    // The stun (issue #318), a special: the knight bashes with its shield
    // for mana, and every weak and normal enemy whose centre is within
    // reach wu of the knight's, all round it, freezes for freeze seconds of
    // the physics clock: it neither moves nor strikes, an attack it had
    // under way is over, a blow does not knock it back and a guardian's
    // shield takes none. A room's lead or the Warden in reach (reach
    // grows by its bulk) loses the wind-up it is in - a strike's, a
    // crushing blow's or a shot's - and goes for the knight again at once,
    // its stance as it was: it is never frozen and never opened. A frozen
    // enemy is drawn in color with a rim of rimColor and stops breathing;
    // the bash rings out to reach in color with sparks sparks round the
    // knight, shakes the screen by trauma and sounds sound/sfx/stun_bash
    // at volume
    readonly property var stun: ({
        mana: 15,
        reach: 2.5,
        freeze: 1.5,
        color: "#9CCFE8",
        rimColor: "#E8F7FF",
        sparks: 16,
        trauma: 0.3,
        volume: 0.8
    })

    // The bolt (issue #319), a special: for mana the knight lets loose a
    // blast from its centre along its aim (its facing). It flies speed wu
    // a second, size wu across, at most reach wu from where it began, and
    // hurts the first enemy it meets for damage times the knight's atk -
    // a blow as any other: a guardian's shield takes it from the front,
    // and a room's lead takes it as it takes a swing (Balance.lead): a
    // share of it into its guard, all of it in a rest or its retreat,
    // more in an opening, the Warden too (issue #368). On a stance it
    // wears it but never breaks it, so the bolt never opens one. A wall or a closed door ends it, past
    // reach it fades out; it passes the breakables, as the shots do, and
    // hurts no knight. It is drawn in color round a core of coreColor,
    // with a light of light wu; where it ends sparks sparks fly, and it
    // sounds sound/sfx/bolt_shot as it leaves and sound/sfx/bolt_hit
    // where it hits an enemy, at shotVolume and hitVolume, and at a wall
    // at wallGain of that. In a session it flies on every screen; only
    // the screen of the knight that fired it deals the blow
    readonly property var bolt: ({
        mana: 15,
        damage: 1.0,
        speed: 16.0,
        size: 0.35,
        reach: 12.0,
        color: "#B98CFF",
        coreColor: "#F4ECFF",
        light: 3.0,
        sparks: 8,
        trauma: 0.15,
        shotVolume: 0.7,
        hitVolume: 0.8,
        wallGain: 0.5
    })

    // The combo (issue #320): a short combo of directions entered with the
    // moves - keys, stick or touch pad, as they are bound - just before the
    // special's button fires the special's stronger version for the same
    // mana. The combo is away from the knight's aim, then towards it: the
    // moves point within cone degrees of the way away from its facing on a
    // physics step, then within cone degrees of its facing no later than
    // gap seconds after the last step they pointed away, the combo entered
    // on that step; moves under deadZone of a full push point nowhere. The
    // button within window seconds of it fires the stronger version, later
    // the normal one; a combo entered the other way round, or away again
    // after it, is none, and so is one the knight was aimed elsewhere in.
    // Away is judged against the facing from before the moves turned it,
    // for at most awayMax seconds of pushing away, so a pad's left stick
    // that aims as the knight walks turns the knight round at once and
    // still enters the combo; pushed away longer, the knight has turned
    // round. The knight walks on through it all. Each
    // special's stronger version has a name, a line of what is stronger
    // and its numbers:
    // - whirlwind: spins duration seconds instead of knight.whirlDuration,
    //   hits every standing enemy within reach instead of
    //   knight.whirlReach for swing times atk instead of knight.whirlSwing;
    //   it still needs full momentum
    // - stun: freezes for freeze seconds instead of stun.freeze, every
    //   weak and normal enemy within reach instead of stun.reach; a lead
    //   or the Warden in it still only loses its wind-up, never opened
    // - bolt: damage times atk instead of bolt.damage, size wu across
    //   instead of bolt.size, at speed instead of bolt.speed; on a lead or
    //   the Warden still the bolt's share, and it never breaks the stance
    // As it fires the knight shows the stronger version's name in
    // wordColor over it, a ring of color out to ring wu and sparks sparks
    // round it, and plays sound/sfx/special_surge at volume over the
    // special's own sound; a stronger whirlwind's blade glows color, a
    // stronger stun's ring and a stronger bolt are drawn in color, and a
    // stronger stun shakes the screen by trauma. In a session every screen
    // sees and hears it
    readonly property var combo: ({
        window: 0.35,
        gap: 0.25,
        cone: 50,
        deadZone: 0.5,
        awayMax: 0.5,
        whirlwind: { name: "Tempest", line: "spins longer and wider, hits harder",
                     duration: 0.5, reach: 2.2, swing: 3 },
        stun: { name: "Quake", line: "freezes further and longer",
                freeze: 2.5, reach: 3.5 },
        bolt: { name: "Lance", line: "a bigger, faster blast, twice the damage",
                damage: 2.0, size: 0.6, speed: 22.0 },
        color: "#FFD45A",
        wordColor: "#FFE89A",
        ring: 1.4,
        sparks: 18,
        trauma: 0.45,
        volume: 0.8
    })

    // The kill chain (issue #270): a kill within window seconds of the
    // knight's last one, on the physics clock, is the next link of its
    // chain; a kill later than that starts a new one, and a hit the knight
    // takes (not one its shield stops) breaks it. Each link's death sound
    // plays the next of pitches, semitones off the burst's own E: the
    // dungeon song's A minor, from its E up; past the last it stays there.
    // A link from the second on gets a crunchy hit stop on the killer's
    // screen alone: freeze seconds, plus freezeStep for each link past the
    // second, at most freezeMax, the world at freezeScale, and trauma for
    // the shake. Every pipEvery-th link adds a momentum pip. A chain is
    // counted (fightRecord.chains) once it reaches two links.
    // While the chain holds - its window not run out, no hit taken - each
    // pip it added makes the knight's blows (every swing, the whirlwind's
    // hits) deal bonusShare more of their damage, at most bonusCap more
    // (issue #321); the HUD shows it in bonusColor beside the special.
    // A chain's kill bursts more the longer the chain, on every screen:
    // each link past the first, up to burstLinks, adds burstShards shards
    // and burstSparks sparks and widens its ring by burstRing wu
    readonly property var chain: ({
        window: 2.5,
        pitches: [0, 1, 3, 5, 7, 8, 10, 12],
        freeze: 0.11,
        freezeStep: 0.02,
        freezeMax: 0.17,
        freezeScale: 0,
        trauma: 0.45,
        pipEvery: 3,
        bonusShare: 0.15,
        bonusCap: 0.45,
        bonusColor: "#FF9A4A",
        burstLinks: 8,
        burstShards: 3,
        burstSparks: 3,
        burstRing: 0.3
    })

    // The sword-and-shield combo: the right button within window seconds of
    // a normal swing's start bashes with the shield. Every standing enemy
    // within reach times the knight's attackRange and in the swing's arc
    // is shoved back at speed wu/s, as the dash push does, and a guardian's
    // guard breaks. It costs mana; without it the shield only rises
    readonly property var bash: ({
        window: 0.35,
        mana: 6,
        reach: 1.2,
        speed: 20.0,
        // A shoved enemy breaks off its attack, staggered this long (a
        // guardian the full enemy.stagger, its guard broken)
        stagger: 0.4,
        // The knight lunges behind its shield: lungeSpeed wu/s along its
        // facing, fading out over lungeTime seconds, the shield up and
        // flashing, sparks sparks off its front
        lungeSpeed: 8.0,
        lungeTime: 0.12,
        sparks: 6,
        word: "BASH",
        wordColor: "#9FD4E8"
    })

    // The knight's footsteps: perSecond of them while it walks, the same
    // beat as the view's step bob; a knight that does not really move, held
    // by a wall, makes none. At volume, the sample pitched by the next of
    // pitches semitones in turn, left and right foot
    readonly property var steps: ({
        perSecond: 2.6,
        volume: 0.15,
        pitches: [0, -2]
    })

    // The dungeon music (sound/music/dungeon.song.json) follows the fight:
    // its intensity is how many enemies within reach world units of the
    // knight are after it - chasing, winding up, striking or frozen by a
    // stun (stun) - out of fullAt, eased up at rise and down at fall per
    // second, so the pulse layer (0.15..0.5) comes in with the first enemy
    // and the battle layer (0.5..1) with the second and third
    readonly property var music: ({
        fullAt: 3,
        reach: 14,
        rise: 1.5,
        fall: 0.2,
        engaged: ["chase", "telegraph", "crush", "lunge", "shoot", "kite", "bash", "frozen"]
    })

    // A grunt or a guardian winding up its lunge screams like a goblin,
    // fading with the distance as the crushing blow's growl does: the
    // sample pitched by tierPitch semitones (weak, normal, tough) at volume
    readonly property var scream: ({
        tierPitch: [0, -3, -6],
        volume: 0.7
    })

    // A crushing blow (enemy.crush...) reads as its own: while it winds up
    // the enemy glows glow, white-hot, a halo of halo times its size at
    // haloOpacity around it; its ring is ringColor, thickness times the
    // parry ring's, with a second one gap times its size, and it growls:
    // the spitter's sample growlPitch semitones down. Its blow on a held
    // shield throws sparks sparks and the shield's shards, and the
    // knight's own screen freezes for freeze seconds with this much
    // trauma and a kick of kick wu
    readonly property var crush: ({
        glow: "#FFF4E0",
        halo: 1.4,
        haloOpacity: 0.45,
        ringColor: "#FF4A1C",
        thickness: 1.6,
        gap: 1.5,
        growlPitch: -12,
        sparks: 14,
        freeze: 0.11,
        trauma: 0.6,
        kick: 0.3
    })

    readonly property var enemy: ({
        // Base HP by tier: weak, normal, tough. Weak and normal fall to
        // one charged swing or two to three swings (pacing.flowHits), at
        // every depth with depth.hp; tough is a room's lead
        tierHp: [20, 26, 238],
        // Per type: HP on top of the tier, attack, defense, speeds, and
        // leadHp: the share of its tough HP (tier and hpBonus) a lead of
        // the type has, rounded to whole points. The melee leads' is set
        // so that the fight bench's person pilot fells them in three to
        // five exchanges at the Standard duel pace (pacing.personExchanges,
        // issue #364): a grunt lead's a third over its tough HP, a
        // guardian lead's, whose shield takes swings from the front, a
        // tenth over. They fell a third sooner than the spitter's before,
        // while only an opening did damage (issue #288)
        grunt: { hpBonus: 2, leadHp: 1.33, atk: 18, def: 2, chaseSpeed: 4.0, patrolSpeed: 1.5 },
        guardian: { hpBonus: 0, leadHp: 1.1, atk: 12, def: 2, chaseSpeed: 4.0, patrolSpeed: 1.5 },
        spitter: { hpBonus: -2, leadHp: 1, atk: 10, def: 0, chaseSpeed: 2.4, patrolSpeed: 0.9 },
        // The slinger (issue #322): a lead of iron that slings metal balls
        // (Balance.ball), only ever a room's lead (spawn.slingerChance);
        // it keeps its distance as the spitter does
        slinger: { hpBonus: -2, leadHp: 1, atk: 14, def: 1, chaseSpeed: 2.4, patrolSpeed: 0.9 },
        // The Hollow Warden (Balance.boss): its HP is the boss table's; its
        // blow is light for a boss, as its strings land many (issue #330)
        warden: { hpBonus: 0, leadHp: 1, atk: 10, def: 2, chaseSpeed: 2.6, patrolSpeed: 0 },
        // How often an enemy decides, and how often a chase re-plans its path
        thinkInterval: 0.1,
        repathInterval: 1.0,
        // Patrol waypoints lie this far from the spawn point
        patrolRadius: 2,
        // A patrolling enemy notices a knight it sees within sightRange wu.
        // Chasing, one it cannot see it hunts where it saw it last, and
        // gives up after giveUpAfter seconds unseen or there, back to its
        // patrol: a room does not follow the knight through the dungeon
        sightRange: 7.0,
        giveUpAfter: 4.0,
        // Lunge: wind up backwards, then dash at the knight
        lungeRange: 2.0,
        windUpSpeed: 4.0,
        windUp: 0.5,
        lungeDuration: 0.35,
        // A grunt closing in circles the knight first, circleDist wu off at
        // circleSpeed, from circleRange on, for circleTime seconds (rolled
        // from the pair), then commits: it goes in and lunges. A knight
        // stepping inside lungeRange * circleStrikeIn meanwhile is struck
        circleRange: 3.6,
        circleDist: 2.8,
        circleSpeed: 2.2,
        circleTime: [0.8, 2.2],
        circleStrikeIn: 0.8,
        // A lunge hits when it ends this close to the knight
        lungeHitRange: 1.2,
        // The last physics steps (1/60 s each) of a lunge in which a swing
        // parries it
        parryFrames: 9,
        // No attack is telegraphed for less than this: a wind-up, a
        // counter or a shot that would be shorter is drawn out to it
        minTelegraph: 0.25,
        recovery: 0.8,
        stagger: 1.0,
        // Pushed back by a hit, not steering against it
        knockbackSpeed: 7,
        knockbackDuration: 0.12,
        // Guardian: a frontal shield that turns toward the knight
        shieldArc: 60,
        shieldTurnSpeed: 120,
        blockedShare: 0.3,
        // After a blocked hit it counters, winding up this share of windUp
        counterWindUp: 0.5,
        // Crushing blow: a tough grunt or guardian winds one up instead of
        // a lunge at crushChance of its attacks, for crushWindUp seconds
        // (aiState "crush"). A held shield breaks against it: crushMana
        // mana gone, the shield down for crushLockout seconds, crushShare
        // of the damage through. A perfect block stops it whole and
        // staggers the enemy for stagger; a dash dodges it; it opens no
        // parry window
        crushChance: 0.3,
        crushWindUp: 0.5,
        crushMana: 15,
        crushLockout: 0.5,
        crushShare: 0.6,
        // A spitter or a slinger: keeps its distance and shoots
        preferredDist: 5.0,
        // Backs off below this share of preferredDist, closes in above the other
        tooClose: 0.7,
        tooFar: 1.3,
        kiteSpeed: 3.0,
        shootRange: 8.0,
        shootCooldown: 1.2,
        shootWindUp: 0.3
    })

    // A spitter's shot: size wu a side, flying from the spitter's centre
    // at the knight's.
    // A perfect block sends it back (issue #283): from the shield back
    // along its line at backSpeed, for lifetime seconds from there. It
    // hurts no knight then, and the first enemy it meets takes backDamage
    // times the swing (atk) of the knight that sent it back. A lead it
    // hits is opened, the blow landing whole (Balance.lead)
    readonly property var projectile: ({
        speed: 5.0,
        lifetime: 3.0,
        size: 0.3,
        backSpeed: 10.0,
        backDamage: 1.0
    })

    // A slinger's metal ball (issue #322): size wu across, flying from the
    // slinger's centre at the knight's at speed. It bounces off the walls
    // and a shut door bounces times, mirrored; the next wall it meets it
    // falls at, lies restTime seconds and is gone. lifetime seconds after
    // it left, or after a shield sent it, it falls where it is. A knight it
    // meets takes the slinger's atk; a dash goes through it. Any raised
    // shield facing it bounces it, at the shield's mana as a blocked shot:
    // a plain block off the shield like a mirror, at least glance degrees
    // off the line it came along, at the speed it had; a perfect block
    // along the way the knight faces at backSpeed. A ball a shield bounced
    // hurts no knight; the first enemy it meets takes backDamage times the
    // swing (atk) of the knight whose shield sent it, and it falls; a lead
    // it hits opens (cause "ball"), the blow landing whole. A shield's
    // bounce is no wall's: it does not count. It is color, a shield's
    // turnedColor; its shot plays at shotVolume, a bounce at bounceVolume,
    // its fall the bounce fallPitch semitones down
    readonly property var ball: ({
        size: 0.36,
        speed: 8.0,
        backSpeed: 12.0,
        bounces: 4,
        glance: 35,
        lifetime: 10.0,
        restTime: 0.6,
        backDamage: 1.0,
        color: "#8A949E",
        turnedColor: "#DDF4FF",
        shotVolume: 0.7,
        bounceVolume: 0.6,
        fallPitch: -5
    })

    readonly property var spawn: ({
        // Rooms per dungeon, rolled evenly from roomsMin to roomsMax, each
        // roomSizeMin to roomSizeMax cells a side; the build and the witch's
        // reading both take these
        roomsMin: 9,
        roomsMax: 12,
        roomSizeMin: 5,
        roomSizeMax: 8,
        // Enemies per dungeon at depth 0, rolled evenly from min to max
        enemiesMin: 10,
        enemiesMax: 15,
        // A room's lead (issue #269): the one tough enemy a room may hold.
        // leadShare of the rooms but the start room (rounded) have one, the
        // rooms dealt, not rolled, among those that hold an enemy; no other
        // enemy of a dungeon is tough. The rest is fodder: weakChance of all
        // its enemies (rounded) are weak, the rest normal
        leadShare: 0.33,
        weakChance: 0.2,
        // Type rolls: guardian first, then spitter, else grunt
        guardianChance: 0.15,
        guardianChanceTough: 0.4,
        spitterChance: 0.2,
        // The slinger (issue #322), a kind of lead: from depth slingerDepth
        // on, slingerChance of the rooms' leads are slingers; the type
        // rolls above share the rest out as before
        slingerDepth: 1,
        slingerChance: 0.25,
        // The village fight room: who stands where, offset in wu from its
        // centre, and how long after it is cleared it fills up again
        fightRoom: [
            { dx: 4, dy: 2, tier: 1, type: "grunt" },
            { dx: -4, dy: 2, tier: 1, type: "grunt" },
            { dx: 0, dy: 4, tier: 2, type: "guardian" },
            { dx: -3, dy: -3, tier: 1, type: "spitter" }
        ],
        fightRoomRespawn: 2.0
    })

    // Deeper is harder: each step of a dungeon's danger (its depth, counted
    // in dungeons from 0, plus its position in the depth's range, see
    // danger) adds these to the spawn rolls and the enemies' attack, up to
    // the caps. A danger between two whole steps adds its share
    readonly property var depth: ({
        // More enemies: added to enemiesMin and enemiesMax, never above the
        // cap; at 2 a dungeon two depths down holds more than the one above
        enemies: 2,
        enemiesCap: 26,
        // Fewer weak: weakChance falls by this, not below 0
        weakChance: -0.05,
        // More leads: the share of rooms with a lead grows by this, up to
        // the cap - one room in three at depth 0, every room from depth 8
        leadShare: 0.09,
        leadCap: 1,
        // More guardians and spitters: added to their chances (a tough
        // guardian's too), each up to the cap
        guardianChance: 0.03,
        spitterChance: 0.03,
        typeCap: 0.45,
        // Harder blows: added to every enemy's atk, rounded to whole points
        atk: 0.5,
        // Tougher hides: this share of an enemy's HP more, rounded to whole
        // points. It keeps pace with the smith's sword (shop.swordAtk at
        // shop.levelDepth): weak and normal enemies stay a charged swing or
        // two to three swings at every depth (pacing.flowHits)
        hp: 0.2
    })

    // A fight's pace (issue #267): the fight bench's pacing run
    // (tests/fightbench/run_fightbench.py --pacing) plays the flow room and
    // the duel room in the dojo's fight room at each of depths, the knight
    // with the sword level it usually has there - the highest the smith
    // has sold by then (shop.levelDepth): 0 at depth 0, I at 2, II at 4 -
    // and each played by three pilots: "charge" holds a full charge and
    // lets go at the nearest enemy, "masher" clicks, "skilled" parries,
    // perfect-blocks and strikes in openings. --check fails a fight outside
    // these bands
    readonly property var pacing: ({
        depths: [0, 2, 4],
        // Who stands where, offset in wu from the room's centre, as
        // spawn.fightRoom. Flow: fodder only, weak and normal enemies
        flow: [
            { dx: 4, dy: 2, tier: 0, type: "grunt" },
            { dx: -4, dy: 2, tier: 0, type: "grunt" },
            { dx: 3, dy: -3, tier: 1, type: "grunt" },
            { dx: -3, dy: -3, tier: 1, type: "spitter" },
            { dx: 0, dy: 4, tier: 1, type: "guardian" }
        ],
        // Duel: a room's lead alone, a tough enemy; guardianDuel the same
        // with a guardian lead (issue #288)
        duel: [
            { dx: 0, dy: 4, tier: 2, type: "grunt" }
        ],
        guardianDuel: [
            { dx: 0, dy: 4, tier: 2, type: "guardian" }
        ],
        // spitterDuel the same with a spitter lead, the third kind a
        // room's lead can be (spawn.spitterChance); no band of this table
        // checks it, the person below plays it (issue #315)
        spitterDuel: [
            { dx: 0, dy: 4, tier: 2, type: "spitter" }
        ],
        // ballDuel the same with a slinger lead, the fourth kind (issue
        // #322); no band of this table checks it either
        ballDuel: [
            { dx: 0, dy: 4, tier: 2, type: "slinger" }
        ],
        // watchDuel: a grunt lead at the far side and fodder in front of
        // it, which it watches fight (lead.watch, issue #366). The shield
        // pilot plays it at every depth: it holds the shield through the
        // lead's strings and ripostes, steps out of a crushing blow's
        // reach, times no perfect block and no parry; --check fails a fight
        // in which the lead does not watch until its fodder is down, step
        // forward with its growl and the duel song, and fall while the
        // knight stands
        watchDuel: [
            { dx: 4, dy: -2, tier: 0, type: "grunt" },
            { dx: -4, dy: -2, tier: 0, type: "grunt" },
            { dx: 0, dy: -4, tier: 1, type: "grunt" },
            { dx: 0, dy: 5, tier: 2, type: "grunt" }
        ],
        // The person (issue #315): a fourth pilot, "person", plays as
        // "skilled" does with a person's reaction and misses. It answers
        // an attack, a shot or a zone of the Warden's no sooner than
        // reaction seconds after it began - a wind-up begun, a shot
        // fired, a zone warning - and once it has seen it times its press
        // to the window as "skilled" does, but misses miss of its parries
        // and perfect blocks in turn - one in every five for 0.2, the
        // first one's place picked by the seed, the room and its danger -
        // by one window early or late, as the seed rolls. Its results are
        // reported, not banded:
        // a win is a fight a person can do (README, "The person pilot").
        // --check fails when its misses over all its fights lie more than
        // missSlack off miss, and when in a duel with a grunt or a
        // guardian lead it does not fell the lead in personExchanges
        // exchanges, from the first number to the second, and stand (issue
        // #364): an exchange is a string of the lead's in which it wound up
        // a blow, the knight's answers to it with it. block of a lead's
        // strikes - not its crushing blows, the Warden's too since issue
        // #368 - it meets with a held shield and a riposte, in turn, the
        // others with a parry, and it misses its ripostes as its parries
        // (issue #365)
        person: { reaction: 0.25, miss: 0.2, missSlack: 0.05, block: 0.5 },
        personExchanges: [3, 5],
        // Flow, every pilot: each enemy dies to as many blows that land as
        // flowHits gives that pilot, from the first number to the second -
        // one charged swing, two or three swings, parries among them for
        // "skilled" -, no two kills lie more than flowGap seconds apart, and
        // the knight does not fall
        flowHits: { charge: [1, 1], masher: [2, 3], skilled: [1, 3] },
        flowGap: 2.5,
        // Duel, either lead: "masher" takes at least mashSlow times as long
        // to kill the lead as "skilled" and the person do, from the moment
        // it engages, or falls (issue #364); "skilled"
        // kills it within duelSkilled seconds and does not fall, and takes
        // less damage than either of the others. A lead strikes a knight
        // charging in its reach first (lead.reach) outside its rests and
        // its retreat: hits cancel at least duelCancelled of "charge"'s
        // charges. Every duel band holds at the Standard duel pace
        // (Balance.pace, issue #361): "skilled" kills a grunt or guardian
        // lead there in 5.1 to 7.8 s where it took 4.6 to 14.4 s before the
        // pace, "masher" falls in every duel at either. "charge" was held
        // to duelSlow too until the lead's retreat (issue #363): a full
        // charge let go in a rest or the retreat opened the lead, and
        // "charge" killed every lead in 6.6 to 11.2 s, taking 14 to 60
        // damage, where it fell in every duel before. Since every good
        // answer does damage (issue #364) a charge in a rest or the
        // retreat lands whole and opens nothing, a blow into the guard does
        // a share, a strike that hits the knight steadies the lead's
        // stance, and the melee leads have more HP: "charge" falls in two
        // of the six melee duels and kills the lead in the others in 14.9
        // to 18.4 s, taking 42 to 117 damage; "masher", which killed them
        // in 8.4 to 11.4 s with the shares alone (the HP as before, no
        // strike steadying the stance), falls in three and takes
        // 1.6 to 2.3 times as long as the person in the others, and the
        // person fells them in three or four exchanges, "skilled" in 7.3
        // to 10.9 s. mashSlow holds the masher with the bolt in the
        // spitter duel too (issue #319), where duelSlow, 20 s, did. It was
        // 1.5 until the person met half of a lead's strikes with the shield
        // and a riposte (issue #365): an opening fewer per strike it
        // blocks, the person took 13.83 s in the grunt duel at depth 0
        // where it took 11.40 s, and the masher's 18.92 s there is 1.37
        // times that
        mashSlow: 1.35,
        // (from 6 to 4 s with the melee leads' HP cut by a third, issue #288;
        // from 4 to 5 s at the Standard duel pace, issue #361)
        duelSkilled: [5, 15],
        duelCancelled: 1,
        // Boss (issue #274): the Hollow Warden alone (Balance.boss), its
        // adds coming in its phase 2, played at bossDepths - its first
        // three appearances - with the sword the knight usually has there.
        // At each of them "skilled" kills it within bossSkilled seconds of
        // its engagement and does not fall; "masher" and "charge" fall or
        // take at least bossSlow times as long (issue #289); the person,
        // with no special, fells it in bossExchanges exchanges and stands
        // (issue #368). Since the Warden plays by a lead's duel rules at
        // the Standard pace (issue #368) and has 1300 HP where it had
        // 2000, "skilled" kills it in 44 to 49 s where it took 60 to 90,
        // the person in 12 exchanges at each depth, 61 to 68 s, where at
        // 2000 HP it took 18 and fell at depth 8; "masher" and "charge"
        // fall at each
        boss: [
            { dx: 0, dy: 4, tier: 2, type: "warden" }
        ],
        bossDepths: [2, 5, 8],
        bossSkilled: [35, 65],
        bossSlow: 2,
        bossExchanges: [10, 14]
    })

    // A room's lead has a stance (issue #271): it takes no knockback, no
    // hit staggers it and it keeps winding up under hits. Its stance is
    // full at 1. Every good answer does damage (issue #364): a blow into
    // its guard - while it stands, walks, winds up or strikes - does guard
    // of its damage, a blow in a rest of its string, its recovery or its
    // retreat all of it, a blow in an opening openingDamage times it, the
    // most of any moment. A blow outside an opening wears wear off the
    // stance, a charged swing heavyWear, and a strike of its - a lunge, a
    // shot, a metal ball - that a knight's held shield stops (not a
    // perfect block, not a crushing blow that breaks the shield)
    // blockWear; a strike of its that hits the knight steadies it, steady
    // of it back at once, so mashing through its strings opens it seldom
    // (issue #364); regen comes back per second once
    // nothing has worn it for regenDelay seconds. About six blows into its
    // guard or blocked strikes, 1 / wear of them, break it. A parry, a
    // perfect block, a shot or a metal ball sent back, or its stance worn
    // to 0 breaks it: an opening, a stagger of openingTime seconds in
    // which every blow does openingDamage times its damage; the blow that
    // opens it lands whole, the one that wears it to 0 at its own share.
    // A charged swing in a rest or the retreat lands whole, times the
    // charge, and opens nothing (issue #364; it opened the lead before).
    // The number over the lead shows what landed. The Hollow Warden has
    // the same stance and the same shares (issue #368).
    // After the opening the stance is full again. A swing parries a lead
    // only when it began at most parryStart physics steps before it
    // lands, in the parry window: a swing under way that the lunge runs
    // into is a blow like any other, and only when it began parryRest
    // physics steps or more after the knight's swing before it and was no
    // charged swing: mashing and the held charge parry no lead (issue
    // #288). After its lunge a lead recovers for
    // recovery seconds, less than a full charge (knight.chargeTime): a
    // charge the lunge cancelled is not full again in time. The stance
    // shows as a bar of barColor under the lead, an opening as a flash of
    // flashColor, the word word over it, and the stagger.
    // A lead attacks in strings (issue #272), in the arrow slits' beat
    // notation (dungeon.slitRhythms): strings holds each lead type's, a
    // name and its beats, 1 a strike, 2 a feint, 0 a rest, one rolled for
    // each string from the level's attack rolls. A blow - a lunge
    // landing, a shot leaving - comes beat seconds after the one before,
    // and the parry ring closes once per beat, on the window; the first
    // wind-up is the count-in, enemy.windUp (a shot's shootWindUp). A
    // feint's wind-up holds feintHold seconds longer, its ring standing
    // at feintRing of the way and the lead still, then strikes. A rest
    // stands a beat, its guard down: a blow lands whole. A strike or a feint
    // winds up only at a knight within reach wu (a spitter's shootRange),
    // else the string is over; after it the lead retreats (retreat below),
    // the Hollow Warden too (issue #368).
    // A knight within reach holding a charge, filling or full, is struck
    // first: the lead begins a string at once, its first blow wound up for
    // enemy.minTelegraph and no feint, and the hit cancels the charge -
    // but never in a rest of a string or in its retreat, which stand
    // their beat whatever the knight does (issue #363), the Warden's too
    // (issue #368). reach is the knight's own heavy swing's (knight.
    // attackRange times heavyRange): a charge built outside it and let go
    // on arriving in a rest or the retreat lands whole.
    // The retreat (issue #363): after each string a lead steps back,
    // the way its last blow came, back wu over step of a beat, then
    // stands; it lasts one beat of its pace in all (lead.beat times the
    // duel pace, Balance.pace), and in it the lead strikes nobody: no
    // string, no blow at a charging knight, no counter. Its guard is down:
    // a guardian's shield stops nothing, and a blow landed in it lands
    // whole, a charged swing too, as in a rest. A full charge (knight.
    // chargeTime) begun as it starts is let go inside it at every pace.
    // It has a look of its own on every screen, from the replicated
    // state: the body dims to color, the eyes close to eyes of their
    // height and dim to eyesOpacity, the ring round a lead is gone, a
    // guardian's shield hangs low, shieldOrbit of the body's width out
    // (0.5 outside the retreat) at shieldOpacity, and the body sags to
    // pose of its size;
    // and a sound of its own: the lead's growl (Balance.duel), pitch
    // semitones up, at volume, fading with the distance as the growl does.
    // The riposte (issue #365): a light swing begun at most riposte.frames
    // physics steps after a knight's held shield stopped a lead's strike -
    // a lunge, a shot or a metal ball, not a perfect block, not a crushing
    // blow that breaks the shield - times the duel pace (Balance.pace),
    // rounded: 30 steps, half a second, at Standard. It lands on that lead
    // whole, whatever its stance and through a guardian's shield, an
    // opening's share in an opening, and wears the stance as any blow. It
    // gives back what that block cost: the mana the strike took off the
    // shield and the shield's upkeep (knight.blockDrain) since the shield
    // rose or since the riposte before, at most upkeepBeats of the lead's
    // beats of it, so a knight that holds its shield through a string and
    // ripostes every blow keeps its mana. One riposte per stopped strike.
    // It shows word in color over the lead, its number in color, and
    // plays the shield's clang pitch semitones up at volume. A parry in
    // the same swing is a parry. The Hollow Warden gives one as any lead
    // (issue #368); weak and normal enemies give none.
    // A lead watches first (issue #366): one that spots the knight while
    // another enemy of its room still stands - one the dungeon or the
    // fight room put there, not one out of a spawn hole - stands back and
    // watches. It neither comes for the knight nor strikes, a ranged one
    // holds its fire; it faces the knight and backs away at its patrol
    // speed from one within watch.keep wu. It counts as after no knight for
    // the music. When the last of them falls it steps forward with its
    // growl (Balance.duel), and the song moves to its duel part. A blow
    // that lands on it - a shot or a metal ball a shield sent back
    // among them - wakes it at once, the others still standing; nothing
    // else does. Once woken it watches no more. A lead alone in its room
    // goes for the knight at once, and the Hollow Warden never watches
    readonly property var lead: ({
        parryStart: 9,
        parryRest: 36,
        recovery: 0.3,
        guard: 0.4,
        wear: 0.17,
        heavyWear: 0.34,
        blockWear: 0.17,
        steady: 1,
        regen: 0.1,
        regenDelay: 1.5,
        openingTime: 1.5,
        openingDamage: 2,
        barColor: "#E8C872",
        flashColor: "#FFE9A8",
        word: "OPEN",
        beat: 0.7,
        feintHold: 0.35,
        feintRing: 0.6,
        reach: 2.5,
        retreat: {
            back: 0.6,
            step: 0.4,
            color: "#4A4257",
            eyes: 0.35,
            eyesOpacity: 0.5,
            shieldOrbit: 0.3,
            shieldOpacity: 0.35,
            pose: 0.9,
            pitch: 7,
            volume: 0.55
        },
        watch: { keep: 4.5 },
        riposte: {
            frames: 18,
            upkeepBeats: 2.5,
            word: "RIPOSTE",
            color: "#9FF0D0",
            pitch: 9,
            volume: 0.6
        },
        strings: {
            grunt: [
                { name: "two-and-one", beats: [1, 1, 0, 1] },
                { name: "held-two", beats: [2, 0, 1, 1] }
            ],
            guardian: [
                { name: "one-and-feint", beats: [1, 0, 2] },
                { name: "three", beats: [1, 1, 1] }
            ],
            spitter: [
                { name: "volley", beats: [1, 1, 1] },
                { name: "stutter", beats: [1, 0, 1, 2] }
            ],
            // The slinger's (issue #322): one ball, then rests while it
            // bounces about
            slinger: [
                { name: "serve", beats: [1, 0, 0] },
                { name: "feint-serve", beats: [2, 0, 0, 1, 0, 0] }
            ],
            // The Hollow Warden's three (Balance.boss), on its own beat
            warden: [
                { name: "toll", beats: [1, 0, 1, 0, 1] },
                { name: "false-toll", beats: [1, 2, 0, 1] },
                { name: "landslide", beats: [1, 1, 1, 0, 2] }
            ]
        }
    })

    // The duel pace (issue #361): a room's lead plays its side of a duel
    // factor times slower than the table above gives it. Its beat
    // (lead.beat), its count-in, every wind-up - a strike's, a crushing
    // blow's (enemy.crushWindUp), a shot's (enemy.shootWindUp), a
    // guardian's counter, the blow it strikes a charging knight with
    // (enemy.minTelegraph) -, a feint's hold (lead.feintHold) and its
    // recovery (lead.recovery) last factor times as long; it walks, kites
    // and steps back in its wind-up at its speeds divided by factor, and a
    // guardian lead turns its shield at enemy.shieldTurnSpeed divided by
    // factor. Against it the knight's parry window (enemy.parryFrames,
    // lead.parryStart), perfect-block window (knight.perfectBlockFrames)
    // and riposte window (lead.riposte.frames, issue #365) are factor
    // times as many physics steps, rounded. The lunge itself,
    // the knight's own swing, shield, charge and dash and every other
    // enemy keep their timing. steps are the paces the game offers, by
    // name; it plays at standard. The Hollow Warden plays at the pace too
    // (issue #368): its own beat (boss.beat) and count-in (boss.countIn)
    // factor times as long, then divided by its tempo
    readonly property var pace: ({
        steps: [
            { name: "Swift", factor: 1.3 },
            { name: "Standard", factor: 1.65 },
            { name: "Deliberate", factor: 2 }
        ],
        standard: "Standard"
    })

    // A duel sounds and looks like one (issue #273). While a room's lead
    // within music.reach of the knight is after it - not patrolling, not
    // halted - the dungeon song plays its duel part, and its flow part
    // again once the lead has fallen, given up or is out of reach; the
    // song moves on the next bar. The lead growls as it spots the knight,
    // at growlVolume, fading with the distance as the scream does. The
    // song's sting plays on its next beat for every parry and perfect block
    // of the knight in a duel and every opening of a lead within reach,
    // one in stingGap seconds of the physics clock. A target lock on a
    // lead closes the view in to zoom times its size over zoomTime
    // seconds. An opening plays a slow motion: the physics at slowScale
    // for slowTime seconds of the physics clock (slowTime / slowScale of
    // the wall clock); in a session the picture's, as the hit stop's
    readonly property var duel: ({
        growlVolume: 0.8,
        stingGap: 0.25,
        zoom: 1.15,
        zoomTime: 0.5,
        slowScale: 0.3,
        slowTime: 0.2
    })

    // The target lock is focus (issue #367). Locked on a room's lead the
    // knight walks at most walk wu a second, whatever its boots: its walk,
    // its shield up and its charge each at the lower of walk and what they
    // are without the lock (knight.moveSpeed, knight.blockSpeed,
    // knight.chargeSpeed); its swing, shield, charge and dash keep their
    // timing, and a dash or the lock let go is the way out at full speed.
    // Locked on the Hollow Warden the same (issue #368). For every lock,
    // on any enemy, the knight circles its target at most circle degrees
    // a second: the share of its walk across the line to the
    // target is cut to that, centre to centre, the share along it stays,
    // so close in it moves slower sideways and far out nothing changes.
    // circle stays above a guardian lead's shield turn at the quickest
    // pace (enemy.shieldTurnSpeed / 1.3, Swift, 92), so walking round its
    // shield close in stays possible at every pace. A watching lead that steps forward (lead.watch) locks every knight
    // within the lock's hold (Game.lockBreak) that is locked on nothing,
    // on its own screen; the lock's key lets go of it as of any lock
    readonly property var focus: ({
        walk: 4.0,
        circle: 100
    })

    // The Hollow Warden (issue #274): every every-th dungeon - depth
    // every - 1, 2 * every - 1, ... - ends in a boss room, the room the
    // exit stairs' shaft leaves from, and it holds the Warden alone: no
    // other enemy, feature, trap or wooden door. Its n-th appearance (0
    // at the first boss depth) has hp * (1 + hpGrow * n) HP, with depth.hp
    // and party.hpPerKnight on that as any enemy - depth.hp counted only up
    // to the danger depthUpTo: the smith's last sword comes at depth 5
    // (shop.levelDepth) and gains nothing after it, so past depthUpTo only
    // hpGrow makes the Warden tougher, and a skilled knight still beats it
    // at depth 5 and 8 (issue #289) -, and plays at tempo 1 + tempoGrow * n;
    // its attack and defence are enemy.warden's. An iron
    // gate stands in every way into the room and in the exit shaft. The
    // ways in stand open until every knight still
    // standing is in the room - until then the Warden sleeps and a blow
    // glances off it -: they shut, the Warden wakes, its name shows
    // as a banner for banner seconds and its HP as a bar while it stands.
    // The shaft's gate opens only when it falls, and the ways in with it.
    // It is a room's lead (Balance.lead) and plays by a lead's duel rules
    // (issue #368): the duel pace (Balance.pace), the retreat after each
    // string, every good answer doing damage by the moment it lands in,
    // the riposte, its stance and openings, and a knight locked on it
    // walking at the duel's pace (Balance.focus); its three strings
    // (lead.strings.warden) on beat seconds times the pace, divided by its
    // tempo. It never watches (lead.watch). At phaseAt of its max HP its phase 2 begins: adds weak grunts
    // come out of the floor round it, adds more at waveAt, it plays
    // phase2Tempo times faster - beats, feint holds and count-ins - and
    // every zone.every seconds a zone opens under each knight standing in
    // the room: a ring of the slits' colour closes on it over zone.warn
    // seconds, then the floor there hurts zone.damage (zone.grow more per
    // appearance) to a knight within zone.radius wu of its centre, judged
    // on that knight's own screen; a shield does not stop it. Phase 2
    // turns the room's light to light.ambient and light.temperature, shows
    // its core and moves the boss song (music/boss) from its part one to
    // two. Beaten, it drops gold gold (goldGrow more per appearance) in
    // piles drops round where it fell, a victory banner shows for victory
    // seconds, and every knight is healed to full HP and mana, a fallen
    // one rises. It sounds like none of the small ones (issue #287): its
    // wind-up and its strike, the lunge setting off, play its own toll
    // (sfx/warden_toll, a hollow stone toll on A1) at toll.volume, fading
    // with the distance as the scream does, the wind-up toll.windUp
    // semitones off the cue's own, the strike toll.strike.
    // It speaks (issue #323): it was a knight once. At its n-th appearance
    // it says lines[n].gates as its gates shut and lines[n].fall as it
    // falls - the last pair at every appearance past them -, on every
    // screen, at lineVolume; each a voiced line of the sound factory
    // (sound/voice/warden.voice.json, the cue voice/warden/<id>), its words
    // shown under the banner for lineShow seconds. Read in order they tell
    // its story. Its stone shows a crack for every defeat before, n of
    // them, up to cracks.
    // Each of its strings begins with a wind-up of countIn seconds,
    // times the pace and divided by its tempo, where a room's other leads wind up for
    // enemy.windUp. A person can beat it at depth 2, 5 and 8 (issue
    // #330): the fight bench's person pilot (pacing.person) sees a
    // wind-up a quarter of a second late and may still swing as it
    // begins, so the count-in is long enough that its parry comes
    // lead.parryRest after that swing; a slower tempoGrow does the same
    // for a string's later wind-ups at depth 8. enemy.warden.atk keeps
    // the blows its missed parries let through under the knight's HP, hp
    // asks about a dozen exchanges of the person at each of its first
    // three appearances (pacing.bossExchanges, issue #368), and zone.every leaves room between a zone and
    // the Warden's strings
    readonly property var boss: ({
        every: 3,
        name: "The Hollow Warden",
        hp: 1300,
        hpGrow: 0.05,
        depthUpTo: 4,
        tempoGrow: 0.025,
        // Its size a side, wu; its reach and its blow's reach grow with it
        size: 1.8,
        beat: 1.0,
        countIn: 1.0,
        phaseAt: 0.5,
        phase2Tempo: 1.25,
        adds: 3,
        waveAt: 0.25,
        zone: { every: 5.0, warn: 1.2, radius: 1.3, damage: 18, grow: 4, linger: 0.4 },
        gold: 120,
        goldGrow: 60,
        drops: 8,
        banner: 3.0,
        victory: 3.5,
        light: { ambient: "#1C0606", temperature: 0.35 },
        hexColor: "#4A4E57",
        coreColor: "#FF5A2A",
        gateColor: "#2F3640",
        toll: { windUp: 7, strike: 0, volume: 0.9 },
        lines: [
            { gates: { id: "gates_1", text: "None who come this deep go home." },
              fall: { id: "fall_1", text: "This stone... remembers a sword." } },
            { gates: { id: "gates_2", text: "I came down too, once. Like you." },
              fall: { id: "fall_2", text: "The stone took me, as it took them." } },
            { gates: { id: "gates_3", text: "I was sworn to bring them home." },
              fall: { id: "fall_3", text: "I was a knight... once. Free them." } },
            { gates: { id: "gates_later", text: "Still the stone holds me. Strike true." },
              fall: { id: "fall_later", text: "Climb, knight. Climb for us both." } }
        ],
        lineVolume: 0.9,
        lineShow: 4.0,
        cracks: 6
    })

    // A dungeon's danger is its depth plus a position in [0, 1) in that
    // depth's range. Leaving a dungeon moves the position pull of the way
    // toward what it earned: 1 less the share of max HP the knights lost
    // in it, averaged (a potion's heal does not take a loss back), or 0 if
    // a knight fell there. The position goes on into the next run, not
    // past a restart: a fresh game starts at start. It never reaches top
    readonly property var danger: ({
        start: 0.5,
        pull: 0.5,
        top: 0.999,
        // A position below low is low danger, from high on high, between
        // them middle
        low: 0.33,
        high: 0.67,
        // What a dungeon looks like at low, middle and high danger:
        // torches in torch, torchShare of the torch spots lit, the
        // darkness's ambient and the screen's temperature; crackShare of
        // the floor stones cracked and moss over that share of the floor;
        // stains old stains, bones heaps of bones and embers glowing coals
        // per room on the floor; dust and embers in the air at that
        // density (0 for none). The exit stairs glow in the next
        // dungeon's torch colour
        looks: [
            { torch: "#FFB65C", torchShare: 1.0, ambient: "#100D0C", temperature: 0.12,
              crackShare: 0.02, moss: 0, stains: 0, bones: 0, embers: 0,
              dust: 0.5, emberAir: 0 },
            { torch: "#BFD0E8", torchShare: 0.6, ambient: "#090B12", temperature: -0.08,
              crackShare: 0.14, moss: 0.35, stains: 2, bones: 0, embers: 0,
              dust: 0.2, emberAir: 0 },
            { torch: "#FF3A14", torchShare: 0.85, ambient: "#140707", temperature: 0.3,
              crackShare: 0.4, moss: 0, stains: 3, bones: 2, embers: 0,
              dust: 0, emberAir: 0 }
        ]
    })

    // A dungeon's features - what the knights read, use, find or break -
    // laid out once its rooms and corridors are carved, each kind from its
    // own stream of the level's seed. Every feature keeps the same rules:
    // it stands on a room's cell, never in the start room, never on a
    // doorway (a room cell beside a corridor) nor on a corridor's cell, at
    // least clearOfEntrance wu from the entrance and clearOfExit wu from
    // the exit, centre to centre, one feature to a cell. kinds, in the
    // order they are laid out: perRoom how many of the kind each room but
    // the start room holds at low, middle and high danger (as
    // danger.looks), a whole number, its fraction a chance of one more;
    // showcase how many per room in the dojo's features scenario. The
    // breakables: a clay "urn", a wooden "crate" (or barrel) and a
    // "crystal" cluster, rarer the shallower; then the traps: a "spike"
    // plate, more often the higher the danger, and an arrow "slit" in a
    // room's wall, the more and the faster the higher the danger; last a
    // "vein" of gems (Balance.deep, issue #156) in the face of the wall
    // north of its cell, a room's cell with that wall beside it.
    // travellers: a room but the start room that holds a vein holds a
    // traveller of the deep (Balance.deep.traveller, issue #176) with
    // chance at low, middle and high danger, on the floor in front of its
    // vein's rock face beside the vein, a miner with minerShare's chance,
    // else a lost one. With specialShare's chance it is one of
    // Balance.deep.specials (issue #159), of that special's kind, rolled
    // from the whole table: one already with the camps is there as an
    // ordinary traveller
    readonly property var dungeon: ({
        // Loops: the rooms are joined in a chain, and extraCorridors more
        // corridors at low, middle and high danger (as danger.looks) join
        // two rooms close but not neighbours in it, so a dungeon has ways
        // around. Each is drawn from the loopChoice closest pairs left; one
        // that would cut through or open into a third room, or run into
        // the entrance's or the exit's shaft, is passed over
        extraCorridors: [1, 2, 3],
        loopChoice: 3,
        // Doors: a room entrance - a corridor's cell beside a room, with
        // rock on its two other sides - gets one with doorShare's chance at
        // low, middle and high danger, every one in the features scenario.
        // Two jambs doorJamb wu thick narrow the doorway to a leaf
        // doorWidth wu wide, one knight, and doorThickness thick. A door
        // starts closed. Closed it blocks the knights, the enemies, their
        // shots and their sight; E within doorReach wu of its centre opens
        // or closes it, unless someone stands in it. An enemy chasing
        // through a closed door stops within doorBashReach wu of it, winds
        // up doorBash seconds (the wind-up ring) and bursts it open; a
        // bashed door stays open. The enemies' paths take a closed door
        // as doorPathCost cells more than an open one
        doorShare: [0.3, 0.4, 0.5],
        doorWidth: 1.2,
        doorThickness: 0.3,
        doorJamb: 0.5,
        doorReach: 1.8,
        doorBash: 1.5,
        doorBashReach: 1.6,
        doorPathCost: 6,
        clearOfEntrance: 8,
        clearOfExit: 8,
        travellers: { chance: [0.35, 0.45, 0.55], minerShare: 0.5, specialShare: 0.1 },
        kinds: {
            urn: { perRoom: [0.8, 0.6, 0.5], showcase: 1 },
            crate: { perRoom: [0.6, 0.7, 0.6], showcase: 1 },
            crystal: { perRoom: [0.1, 0.25, 0.45], showcase: 1 },
            spike: { perRoom: [0.3, 0.5, 0.8], showcase: 1 },
            slit: { perRoom: [0.25, 0.5, 0.6], showcase: 1 },
            vein: { perRoom: [0.3, 0.4, 0.5], showcase: 1 }
        },
        // A breakable blocks like a small wall: a square of sizeWu on its
        // cell's centre. A swing breaks the nearest one in its arc, a
        // charged swing and the whirlwind every one they reach; a crystal
        // only a charged swing breaks
        breakableSize: 1.2,
        // An urn and a barrel stand upright and are drawn from the side:
        // they block a square of foot wu instead (a knight is 1 wu, a
        // flagstone 0.5) and rise tall wu from its near edge
        standing: {
            urn: { foot: 0.6, tall: 0.85 },
            barrel: { foot: 0.75, tall: 1.0 }
        },
        // What a breakable holds: gold with chance, an amount from
        // gold[0] to gold[1], and perDepth more of both ends a depth.
        // Rolled by the host from the level's seed and the thing's cell,
        // dropped where it stood
        loot: {
            urn: { chance: 0.35, gold: [1, 3], perDepth: 0 },
            crate: { chance: 0.3, gold: [2, 4], perDepth: 0 },
            crystal: { chance: 0.85, gold: [6, 10], perDepth: 2 }
        },
        // A spike plate: a square of spikePlateSize wu on its cell's
        // centre with small holes in it. A knight whose centre steps on it
        // makes it click, and spikeDelay seconds later its spikes rise: a
        // knight still on it then, and not dashing, takes spikeDamage and
        // spikeDamagePerDepth more a depth, never more than spikeCap of
        // its max HP; no defence, shield or grace takes any of it. A plate
        // fires once and stays sprung. Only knights trigger it.
        // spikeClickPitch and spikeRisePitch are the click's and the
        // spikes' notes, in semitones off their samples
        spikePlateSize: 1.6,
        spikeDelay: 0.25,
        spikeDamage: 14,
        spikeDamagePerDepth: 3,
        spikeCap: 0.25,
        spikeClickPitch: -9,
        spikeRisePitch: 9,
        // An arrow slit sits in the wall beside its feature's cell, a room
        // cell on the room's edge, and fires across the room along its
        // row or column to the wall facing it. It fires on the beats of
        // its rhythm, slitBeat seconds each, counted on the session clock
        // (alone on the physics clock), so every screen fires the same
        // arrow at the same moment. Before each shot it glows: a ring in
        // slitGlowColor closes on it over slitWarn seconds, as an enemy's
        // parry ring does, and flashes as the arrow leaves.
        // slitRhythms: beats, 1 a shot and 0 a rest, and the danger bands
        // a rhythm is drawn at. A room's second slit takes the first's
        // rhythm half a turn later: the two take turns. Every slit leaves
        // a safe way past: a lane, the room's doorways joined by cells no
        // arrow crosses, or a gap, a rest in its rhythm long enough for a
        // knight to walk over its line, slitGapMargin times what that
        // takes (Game.slitCrossTime); a room with neither takes the band's
        // first rhythm with one. An arrow is arrowLength wu long and flies
        // at arrowSpeed; it hurts only knights: arrowDamage and
        // arrowDamagePerDepth more a depth, never more than arrowCap of
        // the knight's max HP, less its defence. A held shield facing it
        // stops it whole, at the shield's mana cost; a perfect block sends
        // it back to its slit; a dash passes through it. slitShotPitch is
        // the shot's note, in semitones off the swing's sample
        slitBeat: 0.3,
        slitWarn: 0.45,
        slitGlowColor: "#FF8C00",
        slitRhythms: [
            { name: "single", beats: [1, 0, 0, 0, 0], bands: [0, 1, 2] },
            { name: "double", beats: [1, 0, 1, 0, 0, 0, 0], bands: [0, 1, 2] },
            { name: "volley", beats: [1, 1, 1, 0, 0, 0, 0, 0], bands: [1, 2] },
            { name: "stream", beats: [1, 0], bands: [2] },
            { name: "hail", beats: [1], bands: [2] }
        ],
        slitGapMargin: 1.5,
        arrowLength: 0.8,
        arrowSpeed: 12,
        arrowDamage: 12,
        arrowDamagePerDepth: 2,
        arrowCap: 0.2,
        slitShotPitch: 7,
        // Secret rooms: secrets how many a dungeon hides at low, middle and
        // high danger, a whole number, its fraction a chance of one more;
        // secretShowcase in the features scenario. Each is a chamber of
        // secretSize by secretSize cells off a room but the start room,
        // behind one cell of its wall, with rock all round. The wall cell
        // shows a hairline crack with dust breathing out of it. A dash
        // that reaches its face - the knight's body within secretDashReach
        // wu of it, its centre in front of the cell - bursts it open when
        // it heads into the wall no more than secretDashAngle degrees off
        // straight; at a flatter angle it glances off with a puff of dust
        // and a knock. E does nothing at it. It lies on no way to the
        // exit, and stays rock on the minimap until it is open. It holds a
        // cache: cacheThings urns
        // and crates and, with cacheCrystal's chance at the band, a
        // crystal cluster, each with the gold of its cacheLoot row (as
        // loot), always more than the same thing elsewhere
        secrets: [0.3, 0.6, 1.3],
        secretShowcase: 1,
        secretSize: 3,
        secretDashReach: 0.25,
        secretDashAngle: 45,
        cacheThings: 3,
        cacheCrystal: [0.25, 0.4, 0.6],
        cacheLoot: {
            urn: { chance: 1, gold: [4, 7], perDepth: 1 },
            crate: { chance: 1, gold: [5, 8], perDepth: 1 },
            crystal: { chance: 1, gold: [14, 20], perDepth: 3 }
        }
    })

    // Greed in the deep (issue #154): a vein of gems in a wall's face, cut
    // with the pickaxe the sword turns into while digging (issue #155).
    // The mouse aiming at a vein's cell, or within aimPad wu of it, with
    // the knight's centre within reach wu of its face starts the dig, the
    // sword folding into the pickaxe in morph seconds (issue #169); the
    // aim moving further than aimHold wu off the cell, walking further
    // than leave wu off, raising the shield, swinging or dashing ends it,
    // and the pickaxe folds back. While it digs a ring closes on the vein
    // from ringFrom times ringSize wu to ringSize, once every ringTime
    // seconds, counted on the physics steps, and the left button strikes
    // instead of swinging the sword: within window seconds of a close,
    // before or after it, a clean strike, once a close; any other chips. A vein takes strikes[0] to strikes[1]
    // strikes, clean or chipped, by its seed; the last one splits the
    // stone and the gem pops out, its size in wu from gemSize[0] with no
    // clean strike to gemSize[1] with all of them clean, by their share.
    // A clean strike throws sparks in the gem's colour and plays the tink
    // a step of phrase higher (semitones above the sample) for each clean
    // strike before it; a chip throws chips grey chips and plays the
    // chink alone, chipPitch semitones down. The gem coming free plays the
    // tink at each of chime, chimeGap seconds apart, and the crumble.
    // Within glintReach wu of the knight a vein glints, brighter the
    // nearer in litLevels steps; coming within shimmerReach it shimmers once, the tink at
    // shimmerPitch and shimmerVolume times its volume, and a faint
    // shimmer of its colour shows round it while the knight is that near.
    // The lantern of any knight lights it, the nearest one. shapes: the
    // gem by depth, the last whose from is at most the depth: the five
    // Platonic solids, a selfLit one glowing in the dark on its own. A
    // gem cut goes into the knight's pouch, worth value[0] gold with no
    // clean strike to value[1] with all of them clean, by their share,
    // rounded; the smith buys every gem in the pouch at once for that.
    // A knight that falls drops its pouch where it fell: any other knight
    // whose centre comes within pouchReach wu of it, or that lifts the
    // fallen one up, takes it. A gem won (issue #169) rises off the face
    // in wonRise seconds, flies up to wonAbove wu above the knight's
    // centre in wonFly, growing to wonScale times its size and at least
    // wonMin wu across, holds there
    // wonHold seconds and drops into the pouch in wonDrop. The wall face
    // round a vein is rough rock in rockColor, rockCells cells to each
    // side as far as the face runs, its ends breaking off over up to
    // rockRagged wu where the bricks go on.
    // hole: a room that holds a vein has one spawn hole (issue #157), low
    // in the face of its north wall, at least gap cells from each of its
    // veins where the wall allows, off the veins' rock face, a torch, a
    // slit, a secret, a feature's cell and a doorway; a small room whose
    // wall leaves no such cell lets go of the rock face, then the
    // feature, then the doorway. Each gem cut from a vein of its room
    // wakes it by chance (issue #175): wakeChance and wakePerGold for each
    // gold the gem is worth and wakePerDig for each strike a miner of its
    // room made while it rested (issue #176), times wakePerKnight more for
    // each knight past the first the level was built for, at most
    // wakeMost. Woken, dust
    // puffs from its rim every puffEvery seconds and the rumble plays at
    // rumbleVolume; eyesAfter seconds later two eyes open in its dark and
    // the groan plays at groanVolume. telegraph seconds after the eyes
    // opened (never less than enemy.minTelegraph)
    // the first creature crawls out of its mouth, then waves waves of
    // perWave creatures of the depth's kinds, waveGap seconds apart, each
    // creature crawlGap after the one before it, each with the rumble.
    // closeAfter seconds after the last one its rim crumbles shut and it
    // never wakes again. A sound of the hole plays at its volume down to
    // quietest of it at hearReach wu from the knight.
    // traveller: a traveller of the deep (issue #176) is on the floor of
    // a vein's room, in front of the rock face beside its vein. A lost one
    // sits huddled there, sit wu out from the face, trembling by tremble
    // of its width. A miner stands stand wu out from it, toVein wu toward
    // the vein, facing it, and while a knight is within digReach wu of it
    // swings its own pick at the rock every digEvery seconds, raising it
    // over raise seconds: the tink
    // digPitch semitones off at digVolume, quieter down to nothing at
    // hearReach wu from the knight, a few chips of Balance.deep.chipColor,
    // and each strike while its room's spawn hole rests adds to the
    // chance the next gem cut there wakes it (hole.wakePerDig). E within
    // talkReach wu of either talks to it: it says a line for say seconds,
    // a lost one one of lostLines, a miner one of minerLines, talked into
    // leaving because the deep is too dangerous, and walks off toward its
    // room's way to the exit at leaveSpeed wu/s, fading out over fade
    // seconds after fadeAfter; chordDelay after it sets off the warm chord
    // plays at chordVolume. A miner still there when its hole's first wave
    // comes says one of fleeLines and flees the same way, without the
    // chord.
    // specials (issue #159): the few special travellers of the whole
    // game, each its id, name, title, kind ("miner" or "lost"), the line
    // it says when talked to (line) and at the camp to a knight within
    // camp.sayReach wu (campLine), and its comfort at the campfire, never
    // fight power: heal times the fire's healing, mana times its mana, light
    // times its light's reach. One waits in the deep with an edge of
    // specialEdge, talked to it leaves toward the exit and joins the camps
    // for good: kept with this machine's record (key "specials"), in a
    // session the host's.
    // camp: the travellers of this run that left toward the exit sit in
    // the next camp of the run only, the one after their dungeon (issue
    // #159, #177), the specials with the camps in every camp, round the fire: at one of angles spots ring wu from the
    // fire's centre, on the floor, at least clear wu off the camp's
    // travellers, its cat and each other, the specials first, most of
    // them in all; their spots start at an angle from the level's seed ^
    // salt
    readonly property var deep: ({
        reach: 1.6,
        leave: 2.4,
        aimPad: 0.3,
        aimHold: 0.9,
        morph: 0.16,
        ringTime: 0.75,
        ringSize: 1.1,
        ringFrom: 2.4,
        window: 0.12,
        strikes: [3, 5],
        gemSize: [0.34, 0.74],
        sparks: 8,
        chips: 7,
        chipColor: "#8C8A86",
        chinkVolume: 0.8,
        chipPitch: -3,
        tinkVolume: 0.5,
        phrase: [0, 2, 4, 7, 9, 12],
        chime: [12, 19, 24],
        chimeGap: 0.12,
        crumbleVolume: 0.5,
        glintReach: 5.5,
        litLevels: 4,
        shimmerReach: 3.5,
        shimmerPitch: 19,
        shimmerVolume: 0.12,
        pouchReach: 0.9,
        wonRise: 0.45,
        wonFly: 0.35,
        wonHold: 0.9,
        wonDrop: 0.25,
        wonScale: 1.8,
        wonMin: 1.1,
        wonAbove: 1.3,
        rockCells: 1,
        rockRagged: 0.45,
        rockColor: "#5E564C",
        hole: {
            gap: 3,
            wakeChance: 0.25,
            wakePerGold: 0.01,
            wakePerKnight: 0.3,
            wakePerDig: 0.02,
            wakeMost: 0.95,
            eyesAfter: 1.2,
            puffEvery: 0.45,
            telegraph: 1.5,
            waves: 2,
            perWave: 2,
            waveGap: 4,
            crawlGap: 0.4,
            closeAfter: 1.2,
            dustColor: "#8A8070",
            rumbleVolume: 0.9,
            groanVolume: 0.8,
            hearReach: 22,
            quietest: 0.2
        },
        traveller: {
            sit: 1.0,
            stand: 0.55,
            toVein: 0.15,
            tremble: 0.035,
            digReach: 6,
            digEvery: 1.4,
            raise: 0.3,
            digPitch: -7,
            digVolume: 0.22,
            hearReach: 14,
            talkReach: 1.8,
            say: 2.6,
            leaveSpeed: 1.5,
            fadeAfter: 0.8,
            fade: 1.6,
            chordDelay: 0.25,
            chordVolume: 0.75,
            lostLines: ["...how long was I down here?", "Thank you - I'll find the way up now.",
                        "Light! I thought I'd never see it again."],
            minerLines: ["Too dangerous, you say? ...Aye, I've pushed my luck.",
                         "That hole's been stirring. Fine - I'm off.",
                         "Not worth my neck, is it? I'll go up."],
            fleeLines: ["Those things again - I'm off!", "Not worth it with them about!"]
        },
        specialEdge: "#E8C35A",
        specials: [
            { id: "healer", name: "Maren", title: "the healer", kind: "lost",
              line: "Free... Then let me mend you, as you mended me.",
              campLine: "Sit close. The fire and I will see to those cuts.", heal: 2 },
            { id: "cook", name: "Brannoc", title: "the cook", kind: "miner",
              line: "Stone's no place for a cook. I'll have a pot on at the camp.",
              campLine: "Eat. Steady hands come from a full belly.", mana: 2 },
            { id: "lamplighter", name: "Tamsin", title: "the lamplighter", kind: "lost",
              line: "The dark had me. I'll keep it off the camps from now on.",
              campLine: "I keep the fire bright. Rest easy.", light: 1.35 }
        ],
        camp: {
            ring: 3.7,
            angles: 20,
            clear: 1.1,
            most: 10,
            sayReach: 3.2,
            salt: 0x66726565
        },
        shapes: [
            { from: 0, shape: "tetrahedron", color: "#F2B33D", value: [5, 12] },
            { from: 2, shape: "cube", color: "#4FC48A", value: [8, 18] },
            { from: 4, shape: "octahedron", color: "#4A86F0", value: [12, 26] },
            { from: 6, shape: "dodecahedron", color: "#B072E8", value: [17, 36] },
            { from: 8, shape: "icosahedron", color: "#FF4A2A", value: [24, 50], selfLit: true }
        ]
    })

    // The dungeon's critters (issue #324): spiders, mice and rats on the
    // floor of its rooms and corridors, there to make it feel alive and
    // nothing more. Drawn only: no body, so they never hurt and never block
    // the way; no enemy, so they count for no kill chain and the lock-on
    // never picks one. Each screen runs its own from the level's seed: the
    // same critters in the same places, each fleeing and squashed by the
    // knights that screen shows, nothing sent over the network.
    // A room holds perRoom of them on average (a whole number, its fraction
    // a chance of one more), the corridors one per perCorridorCells of
    // their cells, none within clearOfSpawn wu of where the knights come in.
    // Each is one of kinds, picked by share: size wu across, running at
    // speed wu per second (below the knight's moveSpeed, so a knight that
    // goes for one catches it), noticing a standing knight within notice
    // wu. A noticed knight startles it for startle seconds, then it runs
    // from the nearest knight, sliding along the walls, until none is
    // within forget wu. Resting, every rest[0] to rest[1] seconds it
    // scurries up to wander wu at wanderSpeed of its speed. A knight's
    // centre within squash wu of a critter's edge squashes it: the squash
    // plays pitch semitones from the cue at squashVolume, fading with the
    // distance, and a mark of its kind's colour, markSize times its size,
    // stays on the floor for the level. Only critters within awake wu of a
    // knight move; the rest wait where they are
    readonly property var critters: ({
        perRoom: 1.6,
        perCorridorCells: 14,
        clearOfSpawn: 4,
        kinds: {
            mouse: { share: 0.4, size: 0.36, speed: 5.5, notice: 3.0, pitch: 0,
                     color: "#8C8279", mark: "#4A1E1A" },
            rat: { share: 0.25, size: 0.52, speed: 5.0, notice: 3.5, pitch: -4,
                   color: "#5C4B3F", mark: "#3E1712" },
            spider: { share: 0.35, size: 0.42, speed: 4.2, notice: 2.2, pitch: 4,
                      color: "#2B2326", mark: "#2E3A1C" }
        },
        startle: 0.18,
        forget: 6,
        rest: [2, 7],
        wander: 1.2,
        wanderSpeed: 0.35,
        squash: 0.5,
        markSize: 1.7,
        squashVolume: 0.55,
        awake: 18
    })

    // Gold: what a killed enemy drops where it fell, for a knight to pick up
    readonly property var loot: ({
        // By tier: weak, normal, tough. The fight room drops none
        goldByTier: [3, 5, 8],
        // A knight this close to a drop picks it up
        pickupRange: 0.8
    })

    // Fishing at a camp's pond, to come down between the dungeons: the
    // left button, the knight within reach wu of the water and the mouse
    // on it, casts the bobber there, at most castMax wu off. After wait
    // seconds (rolled from the pair), with nibbles twitches before,
    // nibbleGap seconds apart, a fish bites: the bobber goes under for
    // biteWindow seconds and a click hooks it; a click before the bite
    // reels in empty. Hooked, the button held reels it in at reelSpeed wu
    // a second; now and then, every thrashEvery seconds (divided by the
    // kind's fight), it thrashes for thrash seconds (times fight), a tell
    // of tell seconds before: held through a thrash the line's tension
    // rises by tensionRise a second and snaps at 1, let go it falls by
    // tensionFall and the fish pulls slack wu a second back out. The pond
    // gives bites bites a camp; the innkeeper buys the fish for their
    // gold, the cave cat takes one from a knight within catReach wu (E).
    // kinds: weight of the bites, size in cm, gold, fight
    readonly property var fishing: ({
        reach: 2.0,
        castMax: 4.5,
        leave: 0.9,
        wait: [3.5, 9.0],
        nibbles: [0, 2],
        nibbleGap: [0.7, 1.8],
        biteWindow: 0.55,
        reelSpeed: 1.1,
        thrashEvery: [1.2, 2.8],
        thrash: [0.5, 1.0],
        tell: 0.3,
        tensionRise: 1.4,
        tensionFall: 0.8,
        slack: 0.5,
        bites: 5,
        catReach: 1.6,
        kinds: [
            { name: "Cave minnow", color: "#9FB8B0", weight: 40, size: [6, 11], gold: 1, fight: 0.6 },
            { name: "Pale perch", color: "#C8C2A0", weight: 30, size: [14, 26], gold: 3, fight: 1.0 },
            { name: "Stone carp", color: "#8A7A5A", weight: 18, size: [25, 48], gold: 5, fight: 1.4 },
            { name: "Blind eel", color: "#6A6A80", weight: 9, size: [40, 80], gold: 8, fight: 1.8, eel: true },
            { name: "Glimmerfin", color: "#7FE0D0", weight: 3, size: [18, 30], gold: 15, fight: 1.2, glows: true }
        ]
    })

    // The village's wares, in gold: the innkeeper's potions, drunk with
    // key 1, and mana draughts, drunk with key 2, and the smith's upgrades
    readonly property var shop: ({
        potionPrice: 15,
        potionHeal: 50,
        // A mana draught gives back this much mana, up to the knight's max:
        // at knight.mana it refills the bar
        draughtPrice: 20,
        draughtMana: 40,
        // The smith's upgrades last the run and have levels: the sword,
        // the shield, the harness, the blade and the boots. At each camp he sells one
        // level of one of them, the next above the knight's; the camp
        // after depth d offers level L only once d reaches levelDepth[L - 1].
        // Level L costs upgradePrice[L - 1] and gives the L-th entry of
        // its effect below
        levelDepth: [0, 2, 4],
        upgradePrice: [30, 45, 60],
        // Sharpened sword: added to the knight's atk
        swordAtk: [5, 9, 12],
        // Reinforced shield: a held block lets this share through instead
        // of knight.blockedShare, and a blow it stops costs this much mana
        // instead of knight.blockMana. The perfect block's window stays
        // the same
        shieldBlockedShare: [0.15, 0.1, 0.05],
        shieldBlockMana: [4, 3, 2],
        // Lighter harness: a dash costs this much mana instead of
        // knight.dashMana, the whirlwind's dash too
        harnessDashMana: [6, 4, 3],
        // Balanced blade: the chosen special (specials) costs this share
        // of its mana, rounded; a whirlwind, its dash included, 20 -> 15,
        // 12, 9
        bladeShare: [0.75, 0.6, 0.45],
        // Swift boots (issue #325): the knight walks this many wu a second
        // instead of knight.moveSpeed; a charge, a raised shield still slow
        // it by their share of it (knight.chargeSpeed, knight.blockSpeed).
        // The dash's speed, length and mana stay
        bootsSpeed: [8.0, 8.5, 9.0]
    })

    // The dungeon master's panel (issue #142): with Dungeon Master ticked
    // on the title, the host or a solo player sees these settings before
    // each dungeon, with the values the game would use, and sets any of
    // them for that dungeon and the ones after. A row: its key, its
    // label, the step its arrows turn it by, its range and the decimals
    // shown; kinds the feature kinds (dungeon.kinds) it sets per room
    // together, its whole number split between them as the dungeon's
    // band shares them out. A feature knob more is a row more
    readonly property var dungeonMaster: ({
        settings: [
            { key: "enemies", label: "Enemies per room", step: 0.1, min: 0, max: 8, decimals: 2 },
            { key: "leads", label: "Rooms with a lead", step: 0.05, min: 0, max: 1, decimals: 2 },
            { key: "spikes", label: "Spike plates per room", step: 0.1, min: 0, max: 4, decimals: 2,
              kinds: ["spike"] },
            { key: "slits", label: "Arrow slits per room", step: 0.1, min: 0, max: 4, decimals: 2,
              kinds: ["slit"] },
            { key: "rooms", label: "Rooms", step: 1, min: 3, max: 16, decimals: 0 },
            { key: "depth", label: "Base depth", step: 1, min: 0, max: 30, decimals: 0 },
            { key: "position", label: "Relative difficulty", step: 0.05, min: 0, max: 0.999, decimals: 2 },
            { key: "breakables", label: "Breakables per room", step: 0.1, min: 0, max: 6, decimals: 2,
              kinds: ["urn", "crate", "crystal"] },
            { key: "veins", label: "Veins per room", step: 0.1, min: 0, max: 3, decimals: 2,
              kinds: ["vein"] }
        ]
    })

    // A session's party: an ally lifts a fallen knight up, and a knight
    // still down when the party reaches the camp rises there. Solo play
    // has neither. A dungeon is built for the knights the party had when
    // it was entered: each knight beyond the first adds enemiesPerKnight
    // to the spawn table's enemiesMin and enemiesMax, on top of what its
    // danger adds and never above depth.enemiesCap, and hpPerKnight of
    // each enemy's HP, rounded to whole points. One knight's dungeon has
    // neither, nor has the village's fight room
    readonly property var party: ({
        enemiesPerKnight: 2,
        hpPerKnight: 0.25,
        // An ally this close to a fallen knight (centre to centre, wu)
        // lifts it up once it has stood there reviveTime seconds, on the
        // physics clock, without a hit landing on it; a hit, or a step out
        // of range, starts the lift over
        reviveRange: 1.5,
        reviveTime: 3.0,
        // The knight rises with this share of its max HP, lifted or at camp
        reviveHp: 0.3,
        // The ring that fills around the fallen knight while it is lifted:
        // its radius as a share of the knight's size, its width in pixels
        // and its colour
        ringRadius: 0.9,
        ringWidth: 3,
        ringColor: "#F2E2A0"
    })

    // The HUD's descent gauge: a shaft of layers in view, one per depth,
    // the knight's marker in the middle one once it is that deep. A
    // layer's rock goes from top at depth 0 to deep at hotDepth and on,
    // drawn glow of the way toward the seam colour there, and the seam
    // under it glows from none at depth 0 to full at hotDepth; every other
    // layer is alternate as bright. Small in a dungeon, large at the camp
    // (shaft width and layer height in pixels), where the marker waits
    // sinkDelay seconds and then sinks in sink seconds into the next layer
    readonly property var gauge: ({
        layers: 5,
        top: "#9C8B6A",
        deep: "#2A1612",
        seam: "#FF5A1C",
        glow: 0.4,
        hotDepth: 20,
        alternate: 0.88,
        marker: "#F2E2A0",
        small: { width: 18, layer: 14 },
        large: { width: 56, layer: 52 },
        sinkDelay: 0.6,
        sink: 1.6
    })

    // The record of the deepest descent: a run that goes deeper raises a
    // banner over the dungeon for banner seconds, fading in and out in
    // fade seconds, and plays a chime at volume: the menu's confirm sound
    // once per note of chime (semitones over its own), step seconds apart
    readonly property var record: ({
        banner: 2.5,
        fade: 0.3,
        volume: 0.7,
        chime: [0, 4, 7, 12],
        step: 0.12
    })

    // Entering a dungeon opens with a descent intro (issue #316): its
    // depth and its name for lead seconds, then a count of beats (3, 2,
    // 1), beat seconds each, while the world is held: nothing moves,
    // strikes or takes damage. Go shows for go seconds once the count
    // ends; the name fades in over fade seconds. Each beat plays the
    // count's knock (sfx/descent_count) at volume, the release pitched
    // goPitch semitones up. In a session the count starts once every
    // knight has arrived, lag seconds ahead on the session clock so it
    // reaches every screen before it begins, and ends at the same moment
    // on every screen; a knight not arrived after waitMax seconds holds
    // the others no longer, and one that waits waitNote seconds is told
    // so. Alone the count's clock moves at most maxStep seconds a frame,
    // so a stall of the frames holds the count rather than skip a beat.
    // The name is an adjective of the dungeon's danger band (as
    // danger.looks) and a place, both drawn from its level's seed ^ salt,
    // so every screen of a session shows the same
    readonly property var intro: ({
        lead: 0.5,
        beat: 0.5,
        beats: 3,
        go: 0.6,
        fade: 0.25,
        volume: 0.7,
        goPitch: 12,
        lag: 0.15,
        waitMax: 6,
        waitNote: 0.6,
        maxStep: 0.1,
        salt: 0x64657363,
        adjectives: [
            ["Dripping", "Mossy", "Quiet", "Shallow", "Damp", "Lamplit"],
            ["Pale", "Hollow", "Cold", "Silent", "Grey", "Forgotten"],
            ["Burning", "Red", "Scorched", "Howling", "Ashen", "Bleeding"]
        ],
        places: ["Halls", "Vaults", "Deeps", "Galleries", "Warrens", "Cisterns", "Crypts", "Passages"]
    })

    readonly property var campfire: ({
        healPerSecond: 5.0,
        // Mana comes back here, on top of the rest's knight.manaRegen
        manaPerSecond: 5.0,
        healRadius: 3.0,
        healTick: 0.2
    })

    // The camp (issue #145): a cave, not a box. Sizes in grid cells (2 wu)
    // unless named in wu. The cave fills a box of width x height cells
    // whose top sits exitTunnel rows below the top of the map, where the
    // stairs are. Its edge runs bay cells inside the box, and along each
    // side it moves out by up to bay cells (a bay) or in by up to outcrop
    // cells (an outcrop), stepping by one or two cells every stretch[0] to
    // stretch[1] cells;
    // each corner of the box is cut off diagonally by corner[0] to
    // corner[1] cells. The entrance and the exit open in a bay. The
    // outline draws from its own stream, the level's seed ^ seedSalt, so
    // every screen of a session builds the same cave
    readonly property var camp: ({
        width: 32,
        height: 26,
        exitTunnel: 3,
        bay: 2,
        outcrop: 2,
        stretch: [3, 6],
        corner: [4, 7],
        seedSalt: 0x63617665,
        // The walk from where the knights come in to the stairs, at
        // knight.moveSpeed, takes at most this many seconds
        maxWalk: 8,
        // The tavern and the smithy: walls of whole cells, open to the
        // south, width x height cells each, building cells to either side
        // of the camp's middle column and raised cells above its middle row
        building: { width: 5, height: 4, side: 4, raised: 2 },
        // The campfire's light, in wu: it reaches the buildings, which
        // cast shadows from it
        fireLight: 16,
        // The rock overhangs the cave's north-facing edges: a lip of lip wu
        // hangs over the top of the face, stalactites of up to stalactite
        // wu below it, one in about every tooth wu along the edge, and
        // their shadows fall up to shadow wu onto the floor
        overhang: { lip: 0.3, stalactite: 0.55, tooth: 0.7, shadow: 1.6 },
        // The camp's look follows the depth (issue #146): a camp takes the
        // last of looks whose from is at most its depth, the depth of the
        // dungeon before it. Each look has its rock (the walls' tops and
        // the overhang), its faces in faceStyle ("bricks", "moss",
        // "strata" or "basalt") with their rims, the tavern's and the
        // smithy's walls and faces, the lanterns at their fronts, the
        // witch's tree (or what stands in its place); its floor in style
        // ("stone", "earth" or "basalt") with grass over that share of
        // earth, moss over that share of stone and that share of the
        // stones cracked; its air (motes of that colour, density and
        // size, drifting that far, blinking like fireflies or not, glowing
        // on their own or seen in the light); its moths (see moths below);
        // and its screen grade: the darkness's ambient, the temperature,
        // the saturation and the vignette. Its props are one of layouts,
        // picked from the level's seed ^ propSalt, each a list of props:
        // a kind of shaders/prop.frag centred x, y wu from the camp's
        // centre (east, north), w x h wu.
        // A prop that would not lie whole on the cave's floor, clear of
        // the paths, the fire and the people, is left out. Props are drawn
        // only, nothing hurts; the knights walk over the flat ones
        propSalt: 0x70726f70,
        // What stands up from the camp's floor is solid (issue #178): the
        // knights cannot walk on a prop of one of solid's kinds, inside its
        // shape ("oval", the ellipse in its rectangle, or "box") at fill
        // of its size about its middle, nor on the campfire within fire wu
        // of its middle. The rails, the cracks, the coals and the
        // mushrooms stay underfoot. The villagers and the travellers walk
        // round them, clear wu off
        solid: {
            kinds: {
                pond: { shape: "oval", fill: 0.9 },
                ferns: { shape: "oval", fill: 0.8 },
                stones: { shape: "oval", fill: 0.85 },
                ore: { shape: "oval", fill: 0.85 },
                basalt: { shape: "oval", fill: 0.85 },
                slag: { shape: "oval", fill: 0.85 },
                cart: { shape: "box", fill: 1 },
                crates: { shape: "box", fill: 0.95 },
                timber: { shape: "box", fill: 0.95 }
            },
            fire: 0.6,
            clear: 0.45
        },
        // Props stay this far, in wu, off the middle column (the way from
        // the entrance to the stairs), off the campfire's centre, off the
        // fronts of the buildings, and off the innkeeper, the smith, the
        // witch, her tree and every spot of their routines
        clearOfPath: 3,
        clearOfFire: 5,
        clearOfFront: 3,
        clearOfPeople: 2.5,
        // A prop whose place the cave's edge cuts moves up to propShift wu
        // toward the middle, on its side and then on the other
        propShift: 4,
        // A knight that stands still sitAfter seconds within the
        // campfire's healRadius sits down facing the fire (issue #148):
        // no key, no button, no knockback. Any of them stands it up at
        // once. It is the look only: the fire heals and refills the same.
        // The pose sinks in down seconds and rises in up seconds, squash
        // of the knight's height lower; seated it breathes breath radians
        // a second, breathDepth of its height deep, and its shield lies
        // on the floor beside it
        sitAfter: 3,
        sit: { down: 0.45, up: 0.12, squash: 0.2, breath: 1.3, breathDepth: 0.05 },
        // The camp rests (issue #147) once every knight in it has stood
        // still restQuiet seconds: every knight seated, the last of them
        // standing still since restQuiet - sitAfter before it sat
        restQuiet: 10,
        // The camp's near sounds (issue #147), each played at its source:
        // the listening knight hears it at volume times (1 - d / reach)
        // squared, d its distance in wu, and not at all from reach on. It
        // plays again every every[0] to every[1] seconds, pitched by
        // pitch[0] to pitch[1] semitones. The campfire crackles in every
        // camp, the anvil rings while the smith stands at it hammering,
        // and each look has its own at the props of its kinds: drips at
        // the grotto's pond, the cart creaking in the miners' hall, the
        // embers hissing at the ember camp's coals and cracks. While the
        // camp rests the music falls to restMusic of its level in
        // fadeDown seconds and the near sounds rise to restNear times
        // their volume; a knight that moves brings both back in fadeUp
        sounds: {
            fire: { sample: "camp_crackle.wav", volume: 0.55, reach: 16, every: [0.12, 0.45], pitch: [-3, 2] },
            anvil: { sample: "camp_anvil.sfx.json", volume: 0.45, reach: 18, every: [0.8, 1.1], pitch: [-1, 0] },
            looks: {
                grotto: { sample: "camp_drip.sfx.json", props: ["pond"], volume: 0.5, reach: 14, every: [0.9, 3.0], pitch: [-4, 5] },
                hall: { sample: "camp_creak.wav", props: ["cart"], volume: 0.45, reach: 14, every: [3.0, 7.0], pitch: [-2, 2] },
                ember: { sample: "camp_hiss.wav", props: ["coals", "cracks"], volume: 0.35, reach: 12, every: [1.5, 4.5], pitch: [-3, 1] }
            },
            restMusic: 0.3,
            restNear: 1.5,
            fadeDown: 3,
            fadeUp: 0.8
        },
        // The camp's lights breathe (issue #149): on top of its flicker the
        // campfire's and each lantern's intensity swells and sinks by up
        // to depth of itself, one breath every seconds[0] to seconds[1]
        // seconds, each light on its own breath. Only the intensity
        // breathes, never the radius; the fire stays the brightest light.
        // The breaths and the moths draw from the level's seed ^
        // lightSalt, so every screen of a session sees the same
        lightSalt: 0x6d6f7468,
        breath: { seconds: [5, 8], depth: 0.1 },
        // Moths circle the campfire and every lantern in slow, uneven
        // loops (issue #149), as many as the look's moths says (fire,
        // lantern: moths at each, at most 8), in its colour, drawn in one
        // pass by shaders/moths.frag for up to 6 lights. A moth's loop is
        // orbit wu around its light (fire or lantern), flattened to
        // squash of that north to south, swelling and shrinking by swell
        // of itself; it goes round at speed[0] to speed[1] radians a
        // second, either way, wavering by waver, and darts aside up to
        // dart wu. Its wings, size wu across, beat flutter times a second
        moths: {
            lantern: { orbit: 0.8 },
            fire: { orbit: 1.6 },
            squash: 0.6,
            swell: 0.35,
            speed: [0.5, 1.1],
            waver: 0.6,
            dart: 0.12,
            size: 0.24,
            flutter: 9
        },
        // A cave cat sleeps curled by the campfire (issue #150) in share
        // of the camps, drawn from the level's seed ^ catSalt, so every
        // screen of a session sees the same cat or none. It lies ring[0]
        // to ring[1] wu from the fire's centre, out of the warmth where
        // the knights sit, at one of angles spots round it that lies
        // whole on the floor, clearOfPath, clearOfPeople and clearOfProps
        // wu off the way to the stairs, the people's spots and the props;
        // with none it is not there. It is size wu across and breathes
        // once every breath seconds. Every tick seconds it looks for a
        // standing knight: one within notice wu lifts its head in rise
        // seconds, and once none is within forget wu for settle seconds it
        // tucks it back in fall seconds. Asleep it stretches every
        // act.every[0] to [1] seconds, for act.seconds
        catSalt: 0x63617421,
        cat: {
            share: 0.8,
            ring: [4.5, 5],
            angles: 24,
            clearOfProps: 0.5,
            size: 1.1,
            breath: 4,
            tick: 0.1,
            notice: 3,
            forget: 4,
            settle: 1.5,
            rise: 0.4,
            fall: 1.2,
            act: { every: [20, 45], seconds: 2.5 },
            fur: "#6E5E52",
            light: "#A89380",
            eyes: "#E8D27A"
        },
        // Travellers rest at the camp (issue #151): count[0] to count[1]
        // of kinds, other adventurers on their way, each its own name,
        // shape, colour and icon, drawn from the level's seed ^
        // travellerSalt, so every screen of a session sees the same. Each
        // sits at one of angles spots ring[0] to ring[1] wu from the
        // fire's centre, on the floor, for rest[0] to rest[1] seconds,
        // then wanders to one of the look's wander props - off wu off its
        // edge toward the camp's middle, apart wu aside of the traveller
        // before it, doing its text - for wander[0]
        // to wander[1] seconds, and back; without such a prop it moves to
        // another seat. They walk at walk wu a second and the knights walk
        // through them. Talked to (E) one gives hearsayLines of hearsay,
        // and sells nothing. Two of them standing within reach wu of each
        // other exchange one of exchanges, the first after first[0] to
        // first[1] seconds in the camp, then every every[0] to every[1]
        // seconds: one says the first line, the other answers after answer
        // seconds, each bubble up for show seconds. A dog follows one of
        // them (dog below). The lines are tables: more are written here
        travellerSalt: 0x74726176,
        travellers: {
            count: [1, 3],
            kinds: [
                { name: "Wanderer", shape: "square", color: "#5E8CB8", icon: "pack" },
                { name: "Pilgrim", shape: "diamond", color: "#9AB85E", icon: "staff" },
                { name: "Minstrel", shape: "circle", color: "#C8607A", icon: "lute" },
                { name: "Prospector", shape: "square", color: "#B89A5E", icon: "pack" },
                { name: "Hermit", shape: "diamond", color: "#8A7AA8", icon: "staff" }
            ],
            ring: [2.2, 2.8],
            angles: 16,
            rest: [16, 26],
            wander: [7, 11],
            walk: 1.2,
            off: 1.2,
            apart: 1.4,
            props: {
                grotto: [ { kind: "pond", text: "*watching the water*" } ],
                hall: [ { kind: "cart", text: "*peering into the cart*" } ],
                ember: [ { kind: "coals", text: "*warming hands*" }, { kind: "cracks", text: "*staring into the glow*" } ]
            },
            seatText: "*resting*",
            hearsayLines: 2,
            reach: 9,
            first: [4, 8],
            every: [10, 18],
            answer: 2.5,
            show: 4,
            // A dog follows one traveller: it trots after it, stays follow
            // wu beside it, runs at speed wu a second, closing gain times
            // the way left each second, every step seconds; it sets out
            // once its place is start wu away and rests within rest wu of
            // it (issue #178). It is a Creature
            // like the cat: it looks up at a standing knight within notice
            // wu and settles once none is within forget wu for settle
            // seconds; at rest it scratches every act.every[0] to [1]
            // seconds, for act.seconds
            dog: {
                size: 0.75,
                follow: 0.9,
                speed: 2.4,
                gain: 4,
                step: 0.02,
                start: 0.3,
                rest: 0.05,
                breath: 1.6,
                tick: 0.1,
                notice: 3,
                forget: 4,
                settle: 1.5,
                rise: 0.3,
                fall: 0.8,
                act: { every: [12, 25], seconds: 1.4 },
                fur: "#8A6A44",
                light: "#C9A878",
                eyes: "#2A1E14"
            },
            exchanges: [
                [ "Heard the slits on four fire in threes.", "Then dash on the third." ],
                [ "The big ones swing slow.", "Slow, but you only get to be wrong once." ],
                [ "Lost my lantern two floors down.", "Lost my brother three floors down. Keep the lantern." ],
                [ "Some walls down there sound hollow.", "Hit them. Gold likes to hide." ],
                [ "This fire's the best thing I've seen all week.", "Week's not over." ],
                [ "Spitters keep their distance.", "So close it for them." ],
                [ "Any of you been past the embers?", "Once. Came back with less eyebrow." ],
                [ "Smith says the blade gets better deeper down.", "So does the trouble." ],
                [ "Hold the shield too long and it runs dry.", "Like my purse." ],
                [ "The plates on the floor click before they bite.", "Then listen for the click." ]
            ],
            hearsay: [
                "They say the deeper camps keep warmer fires. Something down there keeps them lit.",
                "A guardian shoves you back when you stand in its way. Step aside, then strike.",
                "Folk say the witch reads the next dungeon true. I've never caught her wrong.",
                "Heard of a knight who parried a crushing blow. Heard it from him, mind.",
                "The arrow slits fire in rhythm. Count, then walk.",
                "Down past the miners' hall the rock gets hot enough to cook on.",
                "Some hollow walls hide a whole chamber. Look for the cracked ones.",
                "Rest a while by the fire. It mends more than skin.",
                "Tough ones carry more gold. Weak ones carry their friends.",
                "A dash takes you through a blow if you time it. Most don't."
            ]
        },
        looks: [
            { name: "grotto", from: 0,
              rock: "#1E2826", face: "#3E5446", faceStyle: "moss", rim: "#6A8A6A",
              buildingWall: "#4A4232", buildingFace: "#5E5440", lantern: "#E8F0A0", tree: "#2A4A2A",
              floor: { style: "earth", color: "#34402E", grass: 0.8, moss: 0, crackShare: 0 },
              air: { color: "#BFFF73", alpha: 0.9, density: 0.06, size: 0.06, drift: 0.9, blink: true, glows: true },
              moths: { color: "#F0F6E0", alpha: 0.95, fire: 4, lantern: 4 },
              grade: { ambient: "#3E5248", temperature: -0.1, saturation: 1.2, vignette: 0.35 },
              layouts: [
                  [ { kind: "pond", x: -20, y: -3, w: 7, h: 5 },
                    { kind: "stones", x: -13, y: -14, w: 4, h: 3 },
                    { kind: "mushrooms", x: -21, y: 6, w: 3, h: 2 },
                    { kind: "ferns", x: 13, y: -14, w: 4, h: 3 },
                    { kind: "stones", x: 20, y: -2, w: 4, h: 3 },
                    { kind: "mushrooms", x: 12, y: 15, w: 3, h: 2 },
                    { kind: "ferns", x: -12, y: 15, w: 4, h: 2 } ],
                  [ { kind: "pond", x: 20, y: -3, w: 7, h: 5 },
                    { kind: "ferns", x: -20, y: 0, w: 4, h: 3 },
                    { kind: "stones", x: 13, y: -14, w: 5, h: 3 },
                    { kind: "mushrooms", x: -14, y: -13, w: 3, h: 2 },
                    { kind: "stones", x: -12, y: 15, w: 4, h: 2 },
                    { kind: "ferns", x: 13, y: 15, w: 4, h: 2 },
                    { kind: "mushrooms", x: 21, y: 6, w: 3, h: 2 } ],
                  [ { kind: "pond", x: -13, y: -13, w: 8, h: 5 },
                    { kind: "stones", x: 13, y: -13, w: 4, h: 3 },
                    { kind: "ferns", x: -20, y: 1, w: 4, h: 3 },
                    { kind: "mushrooms", x: 20, y: 0, w: 3, h: 2 },
                    { kind: "ferns", x: 12, y: 15, w: 4, h: 2 },
                    { kind: "stones", x: -12, y: 15, w: 4, h: 2 },
                    { kind: "mushrooms", x: 8, y: -9, w: 2, h: 2 } ]
              ] },
            { name: "hall", from: 3,
              rock: "#2A221C", face: "#7A6040", faceStyle: "strata", rim: "#A08860",
              buildingWall: "#5A3E22", buildingFace: "#8A6232", lantern: "#FFC870", tree: "#5A4128",
              floor: { style: "earth", color: "#4A3D2C", grass: 0, moss: 0, crackShare: 0 },
              air: { color: "#FFD99A", alpha: 0.35, density: 0.35, size: 0.045, drift: 0.35, blink: false, glows: false },
              moths: { color: "#F2E2C4", alpha: 0.9, fire: 5, lantern: 3 },
              grade: { ambient: "#5A4E3E", temperature: 0.12, saturation: 1.1, vignette: 0.4 },
              layouts: [
                  [ { kind: "rails", x: -14, y: -15, w: 14, h: 1.4 },
                    { kind: "cart", x: -10, y: -15, w: 2.4, h: 1.8 },
                    { kind: "timber", x: -20, y: 0, w: 3, h: 4 },
                    { kind: "ore", x: 13, y: -13, w: 4, h: 3 },
                    { kind: "crates", x: 20, y: -2, w: 3, h: 3 },
                    { kind: "crates", x: 12, y: 15, w: 3, h: 2 },
                    { kind: "ore", x: -12, y: 15, w: 4, h: 2 } ],
                  [ { kind: "rails", x: 20, y: -3, w: 1.4, h: 12 },
                    { kind: "cart", x: 20, y: 1, w: 1.8, h: 2.4 },
                    { kind: "crates", x: -20, y: -1, w: 3, h: 3 },
                    { kind: "ore", x: -13, y: -13, w: 4, h: 3 },
                    { kind: "timber", x: 13, y: -14, w: 4, h: 3 },
                    { kind: "ore", x: 12, y: 15, w: 4, h: 2 },
                    { kind: "crates", x: -12, y: 15, w: 3, h: 2 } ],
                  [ { kind: "rails", x: 12, y: 15, w: 12, h: 1.4 },
                    { kind: "cart", x: 15, y: 15, w: 2.4, h: 1.8 },
                    { kind: "ore", x: -20, y: 0, w: 4, h: 4 },
                    { kind: "crates", x: 13, y: -13, w: 3, h: 3 },
                    { kind: "timber", x: -13, y: -14, w: 4, h: 3 },
                    { kind: "crates", x: 20, y: -1, w: 3, h: 2 },
                    { kind: "ore", x: -12, y: 15, w: 4, h: 2 } ]
              ] },
            { name: "ember", from: 6,
              rock: "#181414", face: "#3A302E", faceStyle: "basalt", rim: "#8A4A30",
              buildingWall: "#3A2A24", buildingFace: "#4E3A30", lantern: "#FF7A3A", tree: "#262022",
              floor: { style: "basalt", color: "#363030", grass: 0, moss: 0, crackShare: 0 },
              air: { color: "#FF5414", alpha: 0.9, density: 0.05, size: 0.05, drift: 0.8, blink: false, glows: true },
              moths: { color: "#E8C4B0", alpha: 0.85, fire: 2, lantern: 2 },
              grade: { ambient: "#3C2622", temperature: 0.3, saturation: 1.15, vignette: 0.45 },
              layouts: [
                  [ { kind: "cracks", x: -20, y: -1, w: 7, h: 5 },
                    { kind: "basalt", x: -13, y: -14, w: 5, h: 3 },
                    { kind: "coals", x: 13, y: -13, w: 3, h: 2 },
                    { kind: "slag", x: 20, y: -2, w: 4, h: 3 },
                    { kind: "cracks", x: 12, y: 15, w: 8, h: 2 },
                    { kind: "basalt", x: -12, y: 15, w: 5, h: 2 } ],
                  [ { kind: "cracks", x: 20, y: -1, w: 7, h: 5 },
                    { kind: "basalt", x: -20, y: 0, w: 4, h: 4 },
                    { kind: "slag", x: -13, y: -13, w: 4, h: 3 },
                    { kind: "coals", x: 8, y: -9, w: 2, h: 2 },
                    { kind: "basalt", x: 13, y: -14, w: 5, h: 3 },
                    { kind: "cracks", x: -12, y: 15, w: 8, h: 2 },
                    { kind: "coals", x: 12, y: 15, w: 3, h: 2 } ],
                  [ { kind: "cracks", x: -13, y: -13, w: 8, h: 4 },
                    { kind: "basalt", x: 20, y: 0, w: 4, h: 4 },
                    { kind: "slag", x: -20, y: 1, w: 4, h: 3 },
                    { kind: "coals", x: 13, y: -13, w: 3, h: 2 },
                    { kind: "basalt", x: 12, y: 15, w: 5, h: 2 },
                    { kind: "slag", x: -12, y: 15, w: 4, h: 2 } ]
              ] }
        ]
    })
}
