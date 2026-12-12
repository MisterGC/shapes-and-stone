# SHAPES & STONE

*A Minimalist Dungeon Crawler*

![Box Cover](assets/box_cover.png)

---

## PLAY

The game comes as a download for macOS (Apple Silicon), Windows (64 bit) and
Linux (x86_64). Nothing else needs to be installed. The builds are not signed
by Apple or Microsoft, so the system asks once before it starts one.

**macOS:** unzip `ShapesAndStone-macos-arm64.zip` and move
`Shapes and Stone.app` where you like. On the first start macOS says it
cannot check the app: click *Done*, open *System Settings > Privacy &
Security*, scroll down to the message about "Shapes and Stone" and click
*Open Anyway*, then confirm with *Open*. From then on it starts like any app.

**Windows:** unzip `ShapesAndStone-windows-x64.zip` and start
`shapes_and_stone.exe` in the `Shapes and Stone` folder. If "Windows protected
your PC" appears, click *More info*, then *Run anyway*.

**Linux:** make the AppImage executable and start it:

```
chmod +x ShapesAndStone-linux-x86_64.AppImage
./ShapesAndStone-linux-x86_64.AppImage
```

It needs a system at least as new as Ubuntu 22.04, with OpenGL (on
Ubuntu, Debian: `libopengl0`). If it says it needs
FUSE, install `libfuse2` (Ubuntu, Debian:
`sudo apt install libfuse2`), or start it with `--appimage-extract-and-run`.

**Steam Deck:** the Linux AppImage plays on the Deck in Game Mode, on its
built-in controls. Set it up once in Desktop Mode (Steam button > *Power* >
*Switch to Desktop*):

1. Download `ShapesAndStone-linux-x86_64.AppImage`, right-click it in the
   file manager, open *Properties > Permissions* and tick *Is executable*.
2. Open Steam, choose *Games > Add a Non-Steam Game to My Library...*, click
   *Browse...*, pick the AppImage (set the file type to *All Files* if it is
   not listed) and click *Add Selected Programs*.
3. Return to Game Mode with the *Return to Gaming Mode* icon on the desktop.

The game is then in the library under *Non-Steam*. Steam hands the Deck's
controls to it as a gamepad: the left stick moves, the right stick aims, R1
strikes, L1 shields, B dashes and A talks - the controls hint at the bottom
names them all - and the stick, A and B work every menu. If the knight does
not answer the sticks, set the game's controller layout to Steam's
*Gamepad* template (Steam button > *Controller settings*). The lobby's code
is typed with the on-screen keyboard (Steam + X).

**Playing together over LAN:** all players are on the same network. One
player chooses *Multiplayer*, picks *LAN*, clicks *Host Game* and tells the
others the LAN code shown. Each of them chooses *Multiplayer*, types the code
and clicks *Join Game*; once everyone is listed, the host clicks *Start Game*.
The first time the host's game opens the network, macOS asks whether to
accept incoming connections and Windows asks to allow access through the
firewall: allow it (on Windows, for private networks), or the others cannot
join.

**In the browser:** open the game's GitHub Pages URL in a current browser;
nothing is installed. The first visit reloads the page once. In the
browser the lobby plays over the internet only: one player clicks *Host
Game* and tells the others the code shown, they type it and click *Join
Game*. A native game that hosts with *Internet* takes browser players too;
a LAN code does not work in the browser.

**Controls:** the knight plays with the mouse and keyboard or with a
gamepad, whichever was used last. By default:

| Action | Mouse and keyboard | Gamepad |
|--------|--------------------|---------|
| Move | W, A, S, D | left stick or D-pad |
| Aim | the mouse | right stick |
| Strike (hold to charge, at a vein dig, at a pond cast) | left button | R1 |
| Shield | right button | L1 |
| Dash | Space | B |
| Special (the one picked for the dungeon) | Q | R2 |
| Its stronger version: move away from your aim, then towards it, then | Q | R2 |
| Talk, open a door | E | A |
| Potion | 1 | X |
| Draught | 2 | Y |
| Lock on an enemy | F or middle button | L2 |
| Knight panel | C | Select |
| Mute | M | - |
| Effects on and off | V | - |
| Menu | Esc | Start |

In a dialogue 1 to 6 buy what is offered; on a pad the stick picks a ware,
the potion's button buys it and the dash's closes the dialogue.

*Control Input*, in the menu under *Sound* and on the title, shows the
keyboard, the mouse and each connected gamepad by name, the one in use
marked, and every action with its key or mouse button and its gamepad
button side by side. In the browser a gamepad is listed once one of its
buttons was pressed on the page. Firefox reads a pad as Chrome does, except
Nintendo's Switch pads on macOS and Windows, which it misreads: such a pad
is listed with "no input in this browser" and plays in Chrome.

To rebind a control, pick its cell - W/S and A/D, the stick, or the mouse -
and choose it with Enter, A or a click; then press the new key or mouse
button in the *Mouse and keyboard* column, or the new pad button in the
*Gamepad* column. A key or button another action has trades places with
it: that action gets what this one had. Esc or the pad's B cancels. A
pad press that takes the pad from the mouse and keyboard - its first on
the page, in the browser the one that lists it, and each one after a key -
only takes the pad and moves the pick to the *Gamepad* column, off a
*Reset* or *Back* to the first action it can rebind; its next A picks the
cell there.
*Reset to defaults* under a column puts that column's defaults back. The
menu stays on Esc and Start, the aim on the mouse and the right stick, and
the moves on the left stick, so nobody locks themselves out. A change is
kept at once and survives a restart and, in the browser, a reload.

---

## BUILD

Clayground comes in as the git submodule `clayground/`; its commit is the
Clayground the game builds against.

```
git clone --recursive https://github.com/MisterGC/shapes-and-stone.git
cmake -S shapes-and-stone -B build -G Ninja -DCMAKE_PREFIX_PATH=<Qt>/6.11.1/macos
cmake --build build
```

In an existing clone, `git submodule update --init --recursive` fetches
Clayground.

To start the game headless and fail on any QML warning while it loads - the
check every PR runs (`.github/workflows/build.yml`):

```
ctest --test-dir build -R '^testshapes_and_stone$' --output-on-failure
```

Every push and PR also runs the quick benches: each bench that finishes in
about 30 s offscreen, one after the other. A bench that fails a check, does
not load or runs past 120 s fails the job. They are `wallpush`, `sound`,
`pause`, `fallen`, `focus`, `gamepad`, `controls`, `controlinput`, `rebind`, `padnotice`, `downed`, `joinleave`, `gold`,
`dialogue`, `camp`, `sit`, `campsound`, `moths`, `fishing`, `depth` (twice,
`first` and `second`), `record`, `danger`, `spikes`, `deep`,
`dungeonmaster`, `strings`, `pace`, `duelpace`, `retreat`, `shares`, `riposte`, `watch`, `lockon`, `boss`, `clock`, `hitstop`, `descent`, `specials`, `combo`, `killchain`, `critters`, `boots`, `ball`, `answer`, `cues`, `lipsync` and
`fightmusic`; the list is `QUICK` in `tests/run_quick.py`. It
runs them with `QML_XHR_ALLOW_FILE_READ=1`, as the game reads `sound/*.json`
through `XMLHttpRequest`. To run them, or some of them, the same way:

```
python3 tests/run_quick.py [--qml <Qt>/bin/qml] [--held] [--only gold camp]
```

Eight are quick here but not in CI yet, run by hand (`--held` adds them, the
list is `HELD`):

- `balance`: on CI's runner the next level does not keep the knight's HP and
  mana.
- `settings`: CI's runner has no audio output device, and step 12 times out.
- `cat`, `loops`, `partysize`, `camps`: 55.9, 72.1, 39.4 and 31.3 s on CI's
  runner, over 30 s.
- `impacts`, `enemies`: a host and a joiner in one process whose timing checks
  pass on one CI run and fail on the next.

The other benches run by hand, each with the command in its section below:

- Offscreen, but over 30 s: `features`, `secrets`, `veins`, `holes`, `talks`,
  `freed`, `travellers`, `campsolid`, `breakables`, `slits`, `doors` and
  `cave`.
- With a window and an out dir, for the screenshots: `knights`, `gauge`,
  `looks`, `ring`, and the `-- <out dir>` runs of the offscreen ones.
- Two processes over the network, or the dojo's synthetic pad, through the
  live loader (`-DCLAYGROUND_WITH_TOOLS=ON`): `sameworld`, `revive`,
  `goagain`, `recordparty`, `dangerparty`, `breakparty`, `spikeparty`,
  `slitparty`, `doorparty`, `bossparty`, `secretparty`, `veinparty`, `holeparty`,
  `talkparty`, `masterparty`, `padknight`, `netbench`, the fight bench
  (`run_fightbench.py`, `run_reload.py`) and the fight reload bench
  (`run_fightreload.py`); `--mode cloud` needs the internet.
- `deck`, through `clayrender` in a graphics session.
- `browserpad`, the browser game in Chromium through Playwright, and
  `firefoxpad`, the same in Firefox.

Both knights, yours and the other player's, are drawn by `src/KnightView.qml`.
The knight bench puts the two side by side in the dungeon, makes them swing,
block, parry, get hurt, run their shields low and dry and dash at the same
moment, and saves a PNG per pose (`hurt`, `lowMana`, `shieldBreak`,
`charging`, `heavy`, `whirlwind`, and `sword` and `shield` for the smith's upgrades,
on the local knight only, among them). It needs a window: offscreen it saves
the HUD but not the world.

```
cp build/.qsb/src/shaders/*.qsb src/shaders/
qml -I build/bin/qml tests/knights/knights.qml -- <out dir>
```

The shaders are copied because the bench loads the QML from `src/`, not from
the resources. On macOS the `qml` from the Qt installer refuses the build's
ad-hoc signed plugins; a copy of it signed ad hoc (`codesign -s - --force`)
next to a `lib` link to Qt's `lib` loads them.

A hit shakes, kicks, flashes and hit-stops only the screen of the player who
landed or took it; the other screens draw its sparks and shards only. The
impact bench starts a host and a joiner in one process, joins them over LAN,
lands every kind of hit on each side, then a block alone and a perfect
block alone, then a real hit on the joiner's knight and its shield run
dry - the screen flash, the HP chunk and the mana bar's flash stay on the
joiner's screen, and the host draws the shards - then a kill chain on each
side, two kills in quick succession: the chained kill's hit stop is the
killer's alone and its death sound a step higher - and exits with the
number of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/impacts/impacts.qml
```

In a session the host runs every enemy: it spawns them as Clayground
replicated objects (`Network.spawn`, type `"enemy"`), runs their AI and
sends their position, AI state, HP and target. Every other screen shows
the host's enemies in the past by the delay Clayground sizes from the
jitter it sees (the interpolator's auto delay) and runs no AI of its
own. An enemy goes for the nearest knight still standing, on every screen
the same one. A knight's blow on an enemy is drawn and
counted on its own screen and applied by the host; an enemy's lunge or
shot is judged on the screen of the knight it goes for, by that knight's
shield, parry and dash as that screen has them, which applies the HP and
tells the others what became of it. A lunge's blow lands when that screen
shows the lunge land, so a parry there answers it; a shot carries the
host's id, and goes on every screen once the knight's screen has judged
it. The enemy bench
starts a host and a joiner in one process, joins them over LAN, puts a
knight at each of two enemies, compares every enemy on both screens for
five seconds, its position against the host's at the joiner's render
delay, which may be at most 100 ms (the joiner shows the parry ring of
the host's enemies),
has one of the host's enemies wind up a crushing blow (the joiner shows
its `"crush"` state white-hot with the doubled ring, and its lunge with no
parry window) and the joiner's knight judge one on its held shield,
kills one from the joiner and lets the joiner's knight
fall, and exits with the number of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/enemies/enemies.qml
```

An enemy judges its sight and its way from where it stands, the centre
of its box, to the centre of the knight's: a corner pushed into a wall,
as a hole's creatures crawl out, does not blind it. Its patrol walks from
the cell its spawn is in to the cells beside it that it reaches straight,
and back, each between cell centres; pushed behind a wall from its
spawn, it patrols round the cell it stands in. The wall push bench
shoves a grunt into the wall above it until its corner is inside, checks
that it patrols again with the knight out of sight and that a second one
spots the knight 4 wu below it and goes for it, and exits with the
number of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/wallpush/wallpush.qml
```

The same-world bench checks the same over the network, as a real session
has it: two processes of Clayground's live loader, a host and a joiner,
connected over Local (LAN) or Cloud signaling and started on a fixed seed
(2027), whose first dungeon needs at least one spitter and two grunts or
guardians; a seed without them stops the bench with the lineup it needed
and the one it has.
The joiner's knight answers one of the host's enemies: it stands until the
enemy walks into its reach and swings, parries it, blocks, blocks
perfectly and dodges its lunges, blocks, dodges and takes a spitter's shots, shield-pushes it as it closes in and
kills it while the host's knight kills another; the host gives that enemy
200 HP first, so it stands until the kill. After the first parry the host
makes that enemy a room's lead for a moment and the joiner's knight
parries it again: the host receives the blow as one that opens the lead,
and the lead opens on both screens. Each answer counts once,
on both screens: the same HP, the stagger of a parry and of a perfect
block, the shove, the death and its
stain, a parried lunge that does not land, each lunge and shot judged by
the joiner's knight and reported to the host, and a shot that goes on the
host's screen when the report arrives. A shot the joiner's knight blocks
perfectly flies back on both screens from the same place the same way,
and hurts the host's spitter. The enemy it answers winds up no
crushing blow: the answers are timed on its parry window, which a
crushing blow does not open. Then both knights fight for
eight seconds while each screen records every enemy it shows - its id, position,
HP and AI state - every frame. It exits with the number of failed checks;
`--fault stale` makes the joiner apply none of the host's enemy states, and
the run fails. It needs the live loader (`-DCLAYGROUND_WITH_TOOLS=ON`, see
the fight bench below):

```
python3 tests/sameworld/run_sameworld.py --mode local
python3 tests/sameworld/run_sameworld.py --mode cloud
```

`docs/multiplayer-sync.md` says what is compared and with what tolerance;
`--dump` and `--judge <file> --late-ms 200` show a joiner 200 ms late fail.

The game starts with its sound on, except in the dojo, and M mutes and
unmutes it. The sound bench starts the game the way a native build does,
enters the dungeon, presses M twice and exits with the number of failed
checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/sound/sound.qml
```

All of the game's sound comes from the sound factory
(github.com/MisterGC/sound-productions): each sound is an entry in the cue
sheet `sound/cues.json`, with its source, its render and sound report beside
it, where it came from, and a person's verdict once it has been heard.

- **Effects** are recipes, `sound/sfx/<name>.sfx.json`. A live cue plays
  its recipe through Clayground's `SfxPlayer`, a little different each time
  and, where the game pitches it, transposed by `play(velocity, detune)`; a
  rendered cue plays the factory's render, `sound/sfx/<name>.wav`, through a
  `Sound` at another rate. The crackle, the hiss, the creak, the sword's
  swing, the footstep and the spitter stay rendered: their pitch is in noise
  and in filters, which a recipe's detune does not move.
- **Ambience** beds are recipes too, `sound/ambience/<name>.sfx.json`, of
  10 s each that fade in and out; `AmbienceBed.qml` plays the next take
  8.5 s after the last, so they cross.
- **Music** is four songs, `sound/music/<name>.score` in the factory's note
  notation, compiled by `sp compose` to `<name>.song.json`, which
  `SongPlayer` plays live (`SongMusic.qml`): the title's, the camp's, the
  dungeon's and the Hollow Warden's. The dungeon's song follows the fight: its intensity is how many
  enemies within reach are after the knight, out of three
  (`Balance.music`), eased up fast and down slowly. A pulse of kick and
  snare comes in from 0.15 to 0.5, a horn's counter-line and brushes from
  0.5 to 1. That is its `flow` part; while a room's lead is engaged it
  moves to its `duel` part on the next bar (issue #273): a heartbeat on
  the kick, a drone on A and E, the bass on the root and a harp's E ticking
  late in each bar. Its `sting`, a brass stab of A3, E4 and A4 with the
  harp's E5 up to A5, plays on the next beat for every parry and every
  opening in a duel. The Warden's song (issue #274) plays in its place
  from the moment the boss room shuts until the Warden falls, in A minor
  too: its part `one`, a low choir, the bass tolling the root and a brass
  call, and from the Warden's phase 2 on its part `two`, the bass running
  in eighths under kick, snare and hat, moving on the next bar.
- **Voice**: the innkeeper's, the blacksmith's and the witch's greetings,
  the knight's whirlwind shout and the Hollow Warden's eight lines are
  lines of the voice scripts `sound/voice/<name>.voice.json`, spoken by
  vocli through `sp say`, cleaned to -18 LUFS and lip-synced by Rhubarb. A
  greeting plays its render, and the dialogue panel moves the speaker's
  mouth from the line's viseme cues, `<line>.visemes.json` beside the
  render. The Warden has no mouth, so nothing reads its lines' cues; its
  voice, `warden_hollow`, was designed by vocli's `create` (a big, weary
  man near sixty, hoarse and unhurried), and each take records that
  design's model and seed.

The build ships what the sheet names: a live cue's recipe or song, a
rendered cue's render, and a voiced line's viseme cues. A changed recipe is
rendered and delivered again with the factory's `sp`:

```
sp render sound/sfx/deep_tink.sfx.json -o /tmp/deep_tink.wav
sp analyze /tmp/deep_tink.wav
sp deliver /tmp/deep_tink.wav sfx/deep_tink --game . --source sound/sfx/deep_tink.sfx.json
sp cues --game .
```

The recipes need Clayground `issue-452` (`7e93c11`, the submodule's
commit), not `issue-450`: the village's ambience moves its volume with an
LFO's `shape`, and the anvil, the creak, the crumble and the sword's hit
drive a layer (`drive`). Clayground `issue-450` refuses those five
(`unknown field`), so the `clay-sound` that `sp render` and `sp deliver`
run, and the studio, are built against `issue-452` or later, e.g. against
this repository's submodule (`-DCLAYGROUND_DIR=<shapes-and-stone>/clayground`).

Three effects are design files: `sound/sfx/<name>.sfx.design.json` names
one of the factory's stock templates, sets its macro knobs and overrides
single values, and Clayground's compiler turns it into the recipe beside
it. The sword's swing is on the `swing` template, the shield's clang on
`metal-hit` and the deep's crumble on `crumble`; the game plays the
compiled recipe, or for the swing its render, and never reads the design.
A design is changed with `sp tweak` and delivered as itself:

```
sp design explain sound/sfx/sword_swing.sfx.design.json
sp tweak sound/sfx/sword_swing.sfx.design.json --macro pitch=0.3
sp deliver sound/sfx/sword_swing.sfx.design.json sfx/sword_swing --game .
```

The dojo reloads on a change in `src/` only, the sandbox's own folder.
Until it watches the folders a sandbox loads from (clayground#461), start
it with `sound/` as an import dir as well, and a delivered sound is
playing in the running game a moment later, without a restart:

```
build/bin/claydojo --sbx src/Game.qml --import $PWD/sound
```

A song is changed in its score and compiled again
(`sp compose sound/music/dungeon.score`); a voiced line is changed in its
voice script and voiced again (`sp say sound/voice/npc_greetings.voice.json
witch_greeting --takes 3`, with `vocli serve` running), then delivered with
`--source` the script.

The cue bench checks that the game has a player for every cue of the
sheet - an `SfxPlayer` of the recipe or a `SongPlayer` of the song for a
live one, a `Sound` of the render for a rendered one - loaded, that the
live ones play and render, that the game's own calls reach them, that a
designed cue's design file is on the template its provenance names, beside
its recipe, and that M silences them:

```
QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/cues/cues.qml
```

The lip-sync bench talks to the innkeeper, the blacksmith and the witch and
checks that each greeting moves its speaker's mouth by the cues of its
visemes file and rests it on X once the line is over; the fight music bench
puts enemies after the knight and away again and checks that the dungeon
song's intensity rises fast, falls slowly, ignores enemies out of reach and
is 0 in the camp. It checks what a bench hears too: muted, a sound played is
a row of `soundLog` with its cue, pitch, distance, gain and time; with
`followFightOnSteps` the intensity stands until a physics step runs, and
`musicTrace` gets a row once it has moved. And a duel: a room's lead
patrolling near the knight is none, as it spots the knight it growls once
and the song's state is its duel part on the next physics step, the song
plays that part from its next bar, a parry stings once, the lead's opening
stings and plays the slow motion for its steps, a lock on the lead closes
the view in round the knight (on no other enemy), with the session's
`hitStopMode` `"view"` the slow motion is the picture's and the physics
runs on, and its fall brings the flow part back. With no audio output, as on
CI's runner, Clayground's sound engine runs on its own clock
(clayground#507), so the song moves to its duel part there too:

```
QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/lipsync/lipsync.qml
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/fightmusic/fightmusic.qml
```

Every control comes from one table, `src/ControlTable.qml`: per action its
key and mouse button, and its gamepad input. The game's key handler and
mouse area, the pad (`src/KnightPad.qml`), the pad's Start in the menus,
the swing's `InputAction` and every hint that names a control read it. The
player's table is kept with the record as JSON under `controls`; with
nothing kept, or for an action or field missing or not valid there, the
defaults apply - the controls in the table under PLAY. The pad's sticks
move and aim and are not rebound: they reach the game as the controller's
axes only. The controls bench rebinds a key, the moves, the shield, a mouse
button and two pad buttons and checks that the game follows each, that the
hints name every action, that the table is kept and loaded by a new game,
and that what is missing in it has its default; it exits with the number
of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/controls/controls.qml
```

The Control Input page (`src/ControlInputPage.qml`) reads the same table:
a row per action with its title, its key and mouse button and its pad
input, and above them the devices - Keyboard, Mouse and each pad of
`GameController.gamepads` by name - with the ones in use marked. It opens
from the pause menu and the title and goes back to the one it came from.
The gamepad bench walks it with the pad; the control input bench opens and
closes it from both by keyboard and mouse, checks every row against the
table, plugs in a virtual pad (where the build reads pads), finds it listed
and marked in use after a press and gone once unplugged, and with an out
dir after `--` saves the page over the title and over the pause menu at
1280x800. It also checks that the pad's A, taking the pad, moves the pick to
the gamepad's column and chooses nothing, that a pad press cancelling a
key wait moves it there too, that with the mouse resting on the mouse and
keyboard column's Reset the pad rebinds Strike twice, the table in its
place and the pick in the gamepad's column, and that a Nintendo pad without
labels has its face buttons named B, A, Y and X from the bottom one round:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/controlinput/controlinput.qml [-- <out dir>]
```

The browser pad bench runs the browser game (`build/web`, from
`packaging/web-bundle.py`) in headless Chromium with a stand-in for
`navigator.getGamepads()` shaped like Chrome's: no pad until a button is
pressed on it, then the pad in its slot with that press down, and a fresh
snapshot on every call. On the title a click opens Control Input, the mouse
left over the mouse and keyboard column's Reset; the pad's first A lists it
by name and in use and chooses nothing, its next A makes Strike's gamepad
cell wait, resetting nothing, and Y rebinds it, and no game starts. The pad
is a Pro Controller: the hint names its bottom button B and its right one
A, and the right one cancels a waiting cell. It reads the
page from the lines it prints to the console (`[ControlInputPage]
devices: ...`, `prompt: ...`), exits with the number of failed checks and
needs Playwright with Chromium; `--out` keeps the console and a screenshot
per step:

```
python3 tests/browserpad/browserpad.py build/web [--out <dir>] [--headed] [--chromium <executable>]
```

The Firefox pad bench does the same in Playwright's Firefox, with the pads
named as Firefox names them (`045e-02ea-Xbox Wireless Controller`). An Xbox
pad's first press lists it by name and in use, without "no input in this
browser", its next A makes Strike's gamepad cell wait and its B cancels
that. A Pro Controller pressed beside it is listed with no input on macOS
and Windows, where Firefox misreads the Switch pads, and clean on Linux.
It needs a runtime from Clayground v2026.11.1 on, the first that reads a
pad in Firefox (clayground#474), and Playwright with Firefox
(`python -m playwright install firefox`):

```
python3 tests/firefoxpad/firefoxpad.py build/web [--out <dir>] [--headed] [--firefox <executable>]
```

On the page a chosen cell waits for the next input and rebinds to it
(`ControlTable.rebind`): the cell then holds that input alone, an input it
has already keeps it as it is, and when another action holds it the two
actions trade their cells - where a move takes a key from an action with a
mouse button too, the keys alone, the other keeping its mouse button. The
rebind bench rebinds the dash to K by keyboard, the strike to the right button by a
click - the shield had it and moves to the left button - and the potion to
the pad's Y, the draught's, and checks that the game follows each: K
dashes and Space no longer does, the right button swings, the left one
shields, Y drinks a potion. It checks that the button that chose a cell is
not taken, that Esc and the pad's B cancel, that a pad press cancels a key
cell's wait and a mouse press a pad cell's, that the menu stays fixed and
a move takes no mouse button, that the move up takes F from the lock,
which keeps its middle button, that the strike's cell does not take F
then, as the move would get the right button, and that each column's
Reset puts its own defaults back; every change is kept at once. With an
out dir after `--` it saves the page while a cell waits:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/rebind/rebind.qml [-- <out dir>]
```

In the browser Clayground.Storage writes what is kept to IndexedDB in the
background, and a page reloaded during that write would lose the change;
the bundle's page asks before leaving while a write is under way
(`window.clayStorage.busy`, `packaging/web-bundle.py`).

At depth 0 a line at the bottom of the screen names the controls: every
action of the table with its key or mouse button, or its pad button while a
pad is in use, the moves as one ("WASD move").
Esc opens a menu with Resume, the Music and Sound volumes, the Duel pace,
Control Input and Title. Alone it pauses the game: the
world stops, and its first step after Resume is one frame long, so nothing
of the pause is caught up (clayground#338). In a session it pauses nothing, since a host's pause
would stop every player's enemies: the menu says the party fights on and
only this knight stops taking input. Title leaves the run, and a session.
The pause bench checks the hint, the solo pause and its resume, and the
menu of a host and a joiner joined over LAN in one process, and exits with
the number of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/pause/pause.qml
```

A gamepad plays the knight too, through Clayground's `GameController` in its
`full` layout (`src/KnightPad.qml`): the left stick or the D-pad moves, the
right stick aims - at rest the knight faces the way it walks - and each
button does what the control table binds it to, by default: R1 strikes
(hold to charge, at a vein dig, at a pond cast), L1 shields, B dashes, A
talks, X drinks a potion, Y a draught, R2 whirls, L2 locks on and Select
opens the knight panel. In a dialogue A goes on, the stick picks a ware, X
buys it and B closes it. A physical pad becomes the source when one of its
buttons or sticks moves, the keyboard again when a key goes down; the
controls hint, the talk prompts and the dialogue name the pad's buttons from
its first input to the next key press - A, B, X and Y as printed on the pad,
Cross on a PlayStation pad. Moving the mouse gives the aim back to the mouse. Buttons
count by position, so the bottom face button is A whatever it is labelled.
The browser gives no labels, so there a Nintendo pad - one that calls
itself a Pro Controller, a Joy-Con or Nintendo's - has its bottom, right,
left and top buttons named B, A, Y and X, as printed on it: B rebinds and A
cancels on the Control Input page. That is a workaround until Clayground
gives the browser's pads their labels (clayground#501).
On iOS and Android the touch pad stays the controller. The pad knight bench
plays the dojo's `dungeon` scenario in Clayground's live loader with the
dojo's synthetic pad alone - the inspector's gamepad input, no key and no
click - then hands it to the mouse and the keyboard, plugs in a virtual SDL
pad to check the physical source, and buys a ware in the `village`; it
prints a PASS or FAIL line per check and exits with the number of failures:

```
python3 tests/padknight/run_padknight.py
```

At 0 HP the knight falls: the enemies stop and a screen shows how deep the
run got, counted in dungeons from depth 0, its kills, the secret rooms
the party found and its time. Enter starts a new run from depth
0 on a new seed, Esc returns to the title. The fall bench brings the knight
down twice, goes again with Enter and back to the title with Esc, and exits
with the number of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/fallen/fallen.qml
```

The title, the lobby, the pause menu and the fallen screen take the keys
while they are up, and the game takes them back when the last of them
closes: the knight answers the keys again without a click. A key held when
the menu opens is let go by Clayground's keyboard gamepad (clayground#413),
so the knight stands until it is pressed again. The focus bench sends every
key to whatever has the focus, closes each of these screens, checks that
the game holds the focus and holds D after it, and exits with the number
of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/focus/focus.qml
```

Every menu works with a gamepad: the title, the lobby, the dungeon
master's panel, the pause menu and the fallen screen. The stick or the
D-pad moves the focus (held, it moves on after a moment), A confirms, B
goes back - it resumes from the pause menu, leaves the lobby and the
fallen screen, and on the dungeon master's panel gives the row back to the
game - and X generates there. Start pauses and resumes, and confirms on
the title and the panel. Under the menu the stick gives the knight no
motion and B no dash. In the lobby the pad cannot type a code: Join Game
takes the one typed or pasted. While a pad is in use the hints of the
title, the pause menu, the fallen screen, the dungeon master's panel and
the knight panel name its buttons instead of keys. Off touch the game's
controller has the full layout, for Start; on touch it keeps one stick and
A/B. The gamepad
bench goes from the title through the dungeon master's panel into a game,
pauses, resumes and returns to the title, through the lobby and the fallen
screen, with Clayground's synthetic pad alone, and exits with the number
of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/gamepad/gamepad.qml
```

When a gamepad connects or is unplugged a short notice at the top of the
screen says so with the pad's name, on the title, in the lobby and in a
game (`src/PadNotice.qml`); a pad that drove the knight and is unplugged
adds that the keyboard and mouse play now. Pads already there when the
game starts get their notice too. In the browser a pad is only listed after
a press on it, so the title says "Press a button on your gamepad to use it" until one
is; a pad the browser lists but cannot read - a Switch pad in Firefox on
macOS or Windows, Clayground's `unsupported` pad type - gets a notice and a
title line that say to use Chrome. The pad notice bench plugs in and unplugs virtual pads on
Clayground's `GamepadHub`, on the title and in a game, checks each notice,
that the keyboard drives again after the driving pad left and that the
notices go, checks the title's line for the browser and a native build,
and exits with the number of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/padnotice/padnotice.qml
```

The Steam Deck's screen is 1280x800, and every text a player reads is at
least 12 px, the size Valve recommends for it. The Deck bench renders the
HUD and every menu at 1280x800 with Clayground's `clayrender` - the title,
the lobby, the dungeon master's panel, the dungeon's HUD, the knight panel,
the pause menu, the fallen screen and a seller's dialogue - once with the
keyboard and once with a pad in use, and saves a PNG of each. On each it
checks that no text on screen is smaller than 12 px, none is elided, none
of the HUD's or a menu's reaches past the window's edge and, with the pad,
that no text names a key. It renders through the GPU, so it needs a
graphics session, and exits with the number of failed checks:

```
python3 tests/deck/run_deck.py --out <dir>
```

In a session a knight at 0 HP is down, drawn slumped and dark on every
screen, and the run goes on while another knight stands: the downed
player's screen says "You are down" and offers only Esc, which leaves the
session. When every knight is down the host ends the run: every screen
shows how far the party got, as the fall screen does for one knight, and
the session stays. The host's screen says "Enter to go again": its Enter
starts the next run for every knight of the session, at depth 0 on a new
seed, with fresh HP, mana, gold and potions and the same colours; nobody
hosts or joins again. A joiner's screen says "Waiting for the host to go
again", and its Enter does nothing. Esc leaves the session for the title.
The downed bench starts
a host and a joiner in one process, joins them over LAN, brings down first
one knight and then the other, twice in turn, leaves with Esc, and exits
with the number of failed checks. Between the two falls the host goes down two levels: at the
village's camp the downed knight rises on both screens and is struck down
again, and in the next dungeon the other screen must make it downed, not
standing until its next state:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/downed/downed.qml
```

A downed knight is not out for good. An ally that stands within
`party.reviveRange` of it for `party.reviveTime` seconds lifts it up: a
ring fills around the fallen knight on every screen, a hit on the ally
starts it over, and the knight rises with `party.reviveHp` of its max HP.
A knight still down when the party reaches the village rises at its camp
with the same share. The fight record counts the allies each knight lifted
(`lifts`) and the times it was lifted (`lifted`). Alone nobody is lifted;
in the dojo `eval fakeDownedAlly()` puts a fallen ally beside the knight,
without a session, to try the lift and the table's `party` group on. The
revive bench checks it over the network: two processes of Clayground's
live loader, a host and a joiner. The joiner's knight falls, the host's
stands beside it and is hit half way, and the joiner's knight must rise
`reviveTime` after the hit with `reviveHp` on both screens; down again, it
must rise at the camp. It needs the live loader
(`-DCLAYGROUND_WITH_TOOLS=ON`) and exits with the number of failed checks:

```
python3 tests/revive/run_revive.py --mode local
```

The go-again bench checks the next run over the network: two processes of
Clayground's live loader, a host and a joiner, connected over Local (LAN) or
Cloud signaling. Three times in one session it takes the party to depth 1,
lets both knights fall, presses Enter on the joiner's screen - nothing
starts - and then on the host's, and checks that both games are at depth 0
on the same new seed with the same enemies, each knight at full HP with no
gold, and that nothing of the run before is left: no enemy, no shot, no
downed knight. It needs the live loader (`-DCLAYGROUND_WITH_TOOLS=ON`) and
exits with the number of failed checks:

```
python3 tests/goagain/run_goagain.py --mode local
```

A session takes players in and lets them go while a run is under way. The
host keeps the run's seed and level as Clayground session properties, so a
player who joins late starts in the host's level, on its seed, with the
host's enemies as they are, and every screen draws the newcomer's knight.
A player who leaves is gone from every screen, and no enemy goes for its
knight any more. A joiner whose host leaves or goes silent is taken to the
title, which says so. The join and leave bench starts a host, a joiner and
a late joiner in one process, joins them over LAN, brings the joiner's knight
down and the host two levels deeper, lets the late joiner in, out again, and
then the host leave, and exits with the number of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/joinleave/joinleave.qml
```

A killed enemy drops gold where it fell, by its tier (`loot` in the balance
table); the fight room drops none. The first knight to reach a drop picks
it up, whoever dealt the killing blow, and the HUD shows "Gold N" under the
depth. In a session the host owns the drops as it owns the enemies: it
spawns each as a Clayground replicated object (type `"gold"`), a node
claims the drops its own knight reaches, and the host gives each to the
first claim it gets and despawns it, so a drop is picked up once, by one
knight; each knight's gold is its own node's. In the village the
innkeeper sells a health potion and a mana draught, and the smith
upgrades that last the run, through the dialogue panel: E talks, 1 to 6
buy what the panel offers, each ware named with its effect. Outside the
panel, 1 drinks a potion and 2 a draught, which gives `shop.draughtMana`
mana back, up to the knight's max - at today's 40 it refills the bar; a
knight with full mana drinks none. The campfire stays the healer.
A potion drunk plays the cue `sfx/potion_drink` - the cork, three gulps and a
breath let out - swells an amber ring out from the knight with embers
rising round it, and fills the health bar over a second. Below
`lowHealthAt` (Game.qml, 35%) of max HP the screen's edge beats blood red
with a heartbeat (`sfx/heartbeat`), quicker and louder the lower the
health, over Clayground's faded colours (`ScreenFx2d.lowHealth`); a potion
lifts it off over a second. Both play live from their recipes in `sound/`.

The smith's upgrades have levels, I to III: the sharpened sword adds
`shop.swordAtk` to the knight's attack and shows a brighter, wider blade
edge; the reinforced shield lets `shop.shieldBlockedShare` of a blow
through a held block instead of `knight.blockedShare`, a blow it stops
costs `shop.shieldBlockMana` mana instead of `knight.blockMana`, and shows
a lighter rim; the lighter harness makes a dash cost `shop.harnessDashMana`
instead of `knight.dashMana`, the whirlwind's dash too; the balanced blade
makes the special the knight picked cost `shop.bladeShare` of its mana,
rounded: a whirlwind, its dash included, 15, 12 and 9 instead of
`knight.whirlMana`'s 20; the swift boots make the knight walk
`shop.bootsSpeed` wu a second instead of `knight.moveSpeed` - 8, 8.5 and 9
instead of 7.5 - while a charge and a raised shield still slow it by
their share (`knight.chargeSpeed`, `knight.blockSpeed`) and a dash goes
as far and costs as much as without (issue #325). Each of these is a list
with one entry per level.
The perfect block's window is the same at every level. At each camp the
smith sells one level, the next above the knight's in one of the five,
for `shop.upgradePrice` of that level, and then nothing more there; the
camp after depth d sells level L only once d reaches `shop.levelDepth`
of L - level I from the first camp, II from the camp after depth 2, III
from the one after depth 4. The knight reads its levels live, so in the
dojo's fight scenario `eval player.swordLevel = 2` (or `shieldLevel`,
`harnessLevel`, `bladeLevel`, `bootsLevel`; 0 for none) applies one at once. Gold,
potions, draughts and the levels go with the knight to the next level; a
new run starts without them. In a session they are each knight's own,
bought with its own gold. Prices and effects are the table's `shop`
group. The gold bench brings one knight to
a drop, to the innkeeper and the smith - it buys the sword, is refused the
shield at that camp, and in the next run buys the shield, blocks a 20-attack blow and
measures the drain - then a host and a joiner joined
over LAN to three drops, one with both knights on it, and exits with the
number of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/gold/gold.qml
```

The boots bench has the first camp's smith offer the swift boots I next to
his other four upgrades, buys them with 6 while a gem in the pouch puts
his offer for it first, and reads them in the knight panel; the camps
after depth 2 and 4 offer boots II and III. In the fight room, at every
level from none to III, it measures the knight's speed walking, charging
and behind the shield, and a dash's length and mana. It exits with the
number of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/boots/boots.qml
```

While a dialogue is open the knight stands: movement and the dash do
nothing, so it cannot walk off or take the stairs with the panel still up,
and a key held when the panel closes moves it again. Esc closes the
dialogue; only without one it opens the menu. The dialogue bench talks to
the innkeeper, holds D and presses Space with the panel up, walks on once
it closes, closes it again with Esc, and exits with the number of failed
checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/dialogue/dialogue.qml
```

At the camp the witch reads the next dungeon: where it sits in its depth's
range - high, in the middle or low - and what lives there, how many
enemies, how many of them tough and weak, how many guardians,
spitters and slingers, and when it hides a secret room that a hidden chamber lies
below and how to find it. She reads it off the run's seed, the next
dungeon's position and the knights the party has, the way the dungeon is
built (`Game.foretell`, `Game.secretsOf`), so the dungeon the knights
walk down into holds what she said; one more press of E per line. In a session every knight hears
the same reading: the seed, the position and the knights are the host's.
The camp bench, on the dojo's seed, takes one knight out of a dungeon
three times - little, half and most of its HP lost - and checks the
witch's reading against the dungeon it then walks into; buys a draught
and drinks it in the next dungeon; buys the harness I at the first camp,
is offered no harness II at the next, dashes with it two dungeons later
and buys the harness II at the camp after depth 2; then a host and a
joiner joined over LAN hear the same reading, buy on their own gold and
find what she read on both screens. It exits with the number of failed
checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/camp/camp.qml
```

The camp is a cave, not a box: its outline has bays and outcrops and cut
corners, drawn from a stream of its own (the level's seed ^
`camp.seedSalt`), so the same seed builds the same cave on every screen
of a session. It is about 1.5 times the old 20 x 20 cells, and sits
right under the top of the map, so the walk from where the knights come
in to the stairs stays at most `camp.maxWalk` seconds. Rock overhangs its
north-facing edges, with stalactites and their shadows on the floor. The
tavern and the smithy are walls of whole cells, with faces and rims, and
cast shadows from the campfire. Every number is in `Balance.camp`. The
cave bench builds the camp on 20 seeds and checks the outline's size and
that it is no box, that 20 seeds build 20 outlines and another screen
the same ones, the walk at move speed - and walks the knight to the
stairs along it - where the campfire, the innkeeper, the smith and the
witch stand, and that the buildings block the light and the campfire's
light reaches them and casts shadows. It exits with the number of failed
checks; with a window and an output directory it also saves the outline
and the camp of three seeds and the buildings' shadows as PNGs:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/cave/cave.qml
qml -I build/bin/qml tests/cave/cave.qml -- <out dir>
```

The camps are the stations of the way down, and their look follows the
depth: down to depth 2 a mossy grotto (green earth, moss over the rock,
a pond, ferns, glowing mushrooms, fireflies), from depth 3 a miners' hall
(ochre ground, rock strata between timber props, a rail track and its
cart, crates, ore, dust in the lantern light), from depth 6 an ember camp
(basalt ground and columns, glowing cracks and coals, embers in the
air). Each look has its own rock, faces, floor, lanterns, air and screen
grade, and its props are one of two or three layouts, picked from the
level's seed (`camp.propSalt`), so every screen of a session lays out the
same. A prop lies whole on the cave's floor, off the way to the stairs,
the campfire and the people. What stands up from the floor is solid:
the knights cannot walk into the pond, the ferns, the stones, the ore,
the basalt, the slag, the cart, the crates, the timber or the campfire;
the rails, the cracks, the coals and the mushrooms stay underfoot. The
campfire stays the brightest light, and the campfire, the
innkeeper, the smith and the witch keep their places at every depth.
The looks are a table in `Balance.camp.looks`: a fourth is a row with
its depth, its colours and its layouts. The camps bench lands at every
depth from 0 to 12, checks each look on 12 seeds and has another screen
build the same camps; with a window, the copied shaders and an output
directory it saves each look at two seeds, whole and at the campfire:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/camps/camps.qml
qml -I build/bin/qml tests/camps/camps.qml -- <out dir>
```

In the dojo, `applyScenario("village", d)` lands in the camp after depth
d: 0 the grotto, 4 the hall, 7 the ember camp.

A knight that stands still `camp.sitAfter` seconds (3) in the campfire's
warmth, its heal radius, sits down facing the fire: it sinks a little,
breathes slow and deep, and its shield lies on the floor beside it. Any
movement key, a swing, the shield or a dash stands it up in the physics
step it comes, and the knight moves in that step, so sitting never holds
anyone. It is the look only: the fire heals and refills the same, seated
or not. In a session the knight sends "sit" and "stand" as it sends a
swing, and every screen shows it seated, facing the fire there. The pose's
numbers are `camp.sit`. The sit bench steps the world one physics step at
a time: the knight sits on the step that reaches sitAfter, a press of D,
Space, the right button or a click each stands it up in the next step,
out of the fire's warmth it never sits, and five seconds at the fire, 300
steps, heal and refill the same seated as for a knight that never sits.
The fire heals a tick every `campfire.healTick` seconds of the physics
clock, not the wall clock, so a pause holds it and a slow machine heals
the same in those steps as a fast one. It exits with
the number of failed checks; with a window and an output directory it
saves the knight seated as `sit.png`. The danger party bench below sits
both knights of a two-process session at the first camp's fire and checks
both screens show them seated, then one walking off and standing up:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/sit/sit.qml
qml -I build/bin/qml tests/sit/sit.qml -- <out dir>
```

The camp's sounds sit where they come from: the campfire crackles in every
camp, the anvil rings while the smith stands at it hammering, water drips
at the grotto's pond, the cart creaks in the miners' hall and the embers
hiss at the ember camp's coals and cracks. Each screen hears them by its
own knight's distance, quieter the further, silent from a sound's reach
on; Clayground's sound is mono, so there is no left or right. When every
knight in the camp has stood still `camp.restQuiet` seconds (10) - all of
them seated by the fire - the camp music steps down to `restMusic` of its
level and the near sounds come forward; a knight that moves brings the
music back. M mutes all of it. Every number is in `Balance.camp.sounds`;
the anvil and the drip play live from their recipes in `sound/`, the
crackle, the creak and the hiss their renders there. The camp sound bench steps the world: the crackle's gain falls from beside the fire to the
cave's far edge, the music holds until restQuiet, steps down and comes
back on a press of D, the anvil rings only while the smith hammers, each
look has its own sound on 12 seeds, and M silences it all. The danger
party bench checks two screens: each hears the crackle by its own knight,
and the music steps down on both only while both knights rest:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/campsound/campsound.qml
```

Moths circle the campfire and every lantern in slow, uneven loops, now
faster, now slower, the loop swelling and shrinking, their wings beating.
Each look has its own: pale green-white and many in the grotto, dusty
and gathered at the fire in the miners' hall, few and ash-coloured in
the ember camp. All of them are one shader pass (`Moths.qml`,
`shaders/moths.frag`), as the fireflies are: no item per moth. On top of
its flicker the camp's light breathes: the fire's and each lantern's
light swells and sinks over five to eight seconds, each on its own
breath. Only the brightness breathes, never the reach; the heal radius
is the fire's own, and the fire stays the brightest light. The moths and
the breaths come from the level's seed (`camp.lightSalt`), so every
screen of a session sees the same; their numbers are `camp.moths`,
`camp.breath` and each look's `moths`. The moths bench checks one moth
layer per camp at the fire and the four lanterns with its look's moths,
that more moths add no item, that the light breathes while its radius
and the heal stay put, that a dungeon's torches do not, and that
another screen builds the same:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/moths/moths.qml
```

In most camps a cave cat sleeps curled by the campfire, a few soft
shapes breathing slowly. When a knight comes within `notice` wu (3) it
lifts its head and follows the knight with its eyes; once no knight has
been within `forget` wu (4) for `settle` seconds (1.5) it tucks its head
back in; now and then, asleep, it stretches. A knight that sits down by
the fire lets it sleep. It lies on a ring round the fire, out of the
warmth where the knights sit, on the floor and clear of the way to the
stairs, the people and the props. It is drawn only: nothing collides with
it and nothing depends on it; only a knight with a fish gets its
attention (see fishing). Whether it is there and
where it lies come from the level's seed (`camp.catSalt`), so every
screen of a session sees the same cat or none, and each screen sees it
look up at whichever knight comes near. Its numbers and colours are
`camp.cat`. The cat bench checks on 20 seeds in each look that most camps
have a cat and not all, where it lies, that it is no body, npc or prop,
and that another screen places the same; then that it looks up at a
knight coming near, follows it round, settles after the knight leaves,
sleeps by a seated knight, watches the nearer of two knights and stops
its stretch when woken. The danger party bench checks the same cat on two
screens, and on both it looks up at the host's knight:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/cat/cat.qml
```

A camp with a pond (the grotto's) can be fished, to come down between the
dungeons: calm enough to talk over, with a little timing in it
(`src/Fishing.qml`, `Balance.fishing`). Within `reach` wu of the water,
the mouse on it shows a faint ring where the bobber would land; the left
button casts it there, at most `castMax` wu off. After `wait` seconds,
with a nibble or two before, a fish bites: the bobber goes under with a
plop and a wide ring, and a click within `biteWindow` seconds hooks it; a
click before the bite reels in empty, a bite missed gets away. Hooked,
the button held reels it in; now and then it thrashes - a plip and a
ring a moment before, then splashes - and held through a thrash the
line's tension rises until it snaps, let go the fish pulls some line back
out. Landed, it leaps to the bank and goes into the knight's creel (Fish
next to the gold): five kinds, from the common cave minnow to the rare
glowing glimmerfin, each with its size, gold and fight. The pond gives
`bites` bites a camp. The innkeeper buys the creel for the kinds' gold -
a few gold a fish, so it eases the purse without changing the descent -
and a knight beside the cave cat gives it the smallest fish with E: it
eats it, purrs and lies content a while. The rod, the line and the fish
are drawn on the fishing knight's own screen only. The cast, the plop, the
nibble, the bite, the reel's ratchet, the splash, the landing, the snap and
the purr are recipes in `sound/sfx/`, played live. The fishing bench checks
where it may cast, the cast, a click too soon, a bite missed and hooked,
the reel into the creel, the snap and the slack, walking off, the still
water, the sale, the cat and the bites filled again on a new level:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/fishing/fishing.qml
```

The cat is made from a creature template, `src/Creature.qml`, for the
camp's next creatures (bats, fish, a salamander). The template does the
watching: every `tick` seconds it asks the game for this screen's knights
(`Game.knightsHere()`), turns `mood` from `"idle"` to `"alert"` when a
standing knight is within `notice` wu, and back once none has been within
`forget` wu for `settle` seconds. It hands its shapes a few numbers to
draw by: `lift` (0 idle to 1 alert, eased over `rise` and `fall`
seconds), `lookX` and `lookY` (the way to the knight it watches),
`breathing` (-1 to 1, one breath every `breath` seconds) and `act` (0 to
1 and back while its idle act plays, every `act.every` seconds, for
`act.seconds`; a knight coming ends it). A new creature is a QML file
`Creature { creature: "bat"; numbers: Balance.camp.bat; ... }` with its
shapes reading those numbers (`src/CaveCat.qml` is the example), a group
of numbers in `Balance.camp`, and a place in `Game.generateVillage`,
drawn from its own stream (the level's seed ^ its own salt) like
`_placeCat`. A creature of a few shapes can be QML items, as the cat is;
a swarm (bats, a shoal of fish) is one shader pass, as the moths are.

One to three travellers rest at the camp, other adventurers on their
way: a Wanderer, a Pilgrim, a Minstrel, a Prospector or a Hermit, each a
shape in its own colour. Each sits at the fire, wanders to a prop of the
look - the grotto's pond, the hall's cart, the ember camp's coals or
cracks - and back. Now and then two of them exchange a pair of lines in
speech bubbles ("Heard the slits on four fire in threes." / "Then dash on
the third."), and a dog, a creature like the cat, follows one of them.
E at a traveller gives two lines of hearsay about the depths; they sell
nothing, and the knights walk through them. Who comes, where each sits
and wanders, its hearsay and the order of the exchanges come from the
level's seed (`camp.travellerSalt`), so every screen of a session sees
and hears the same; when each exchange comes is each screen's own. A
traveller's `objectName` is `"traveller"`, not `"npc"`, so the benches
that look for the innkeeper, the smith and the witch never find one. The
kinds, the lines, the hearsay and the numbers are `camp.travellers`: a
new line or kind is a row there. The travellers bench checks on 20 seeds
in each look who comes, where they sit, their hearsay and the dog, that
another screen picks the same, that two travellers exchange a pair of
lines within a minute of a knight standing by the fire, that E gives the
hearsay and no wares, and that the dog follows its traveller:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/travellers/travellers.qml
```

A solid prop has an invisible static body (`CampSolid.qml`), the ellipse
in its rectangle or the rectangle, at the share of its size and the
campfire's core radius in `camp.solid`. The dog closes on its place
beside its traveller a share of the way each step, so it trots along at
its traveller's pace instead of stopping and starting, and never steps
back and forth. A villager talked to - the innkeeper, the smith, the
witch or a traveller - stops what it is doing and faces the knight until
the talk ends, then goes on where it left off; a traveller talked to
leaves its answer in the travellers' talk unsaid. The villagers and the
travellers walk round the solids: a leg of a routine that would cross
one passes through points beside it (`camp.solid.clear` wu off). The
solid camp bench
walks a knight's middle over the floor of 10 camps of each look with and
without the solid bodies and checks that nothing but the solids
themselves is lost and that the stairs, the fire's warmth and the
people at every spot of their routines stay reachable; it walks a
knight into the campfire, the pond and the ferns, checks that no
villager's or traveller's walk crosses a solid, traces the dog as its
traveller walks there and back, and talks to the smith on its way and
at its anvil and to a traveller with an answer queued:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/campsolid/campsolid.qml
```

A descent gauge under the minimap shows how deep the knight is: a shaft of
rock layers, one per depth, darker and hotter the deeper, with the
knight's marker in its layer and "Depth N" beside it; a village counts as
the depth of the dungeon before it. At the camp the gauge is large and the
marker sinks into the next layer, the next dungeon's. It shows the depth
only, never the danger's spot in the depth's range; its colours, sizes and
timing are the table's `gauge` group. In a session every screen shows the
party's depth. The gauge bench saves the dungeon at depth 0, 5 and 15 and
the camp after depth 5 as PNGs (`depth0.png`, `depth5.png`, `depth15.png`,
`camp.png`) and checks the marker and the layers' colours; the gauge is
HUD, so offscreen it is saved too, the dungeon behind it only with a
window and the copied shaders:

```
qml -I build/bin/qml tests/gauge/gauge.qml -- <out dir>
```

The fallen screen shows the run's depth, the run's kills and its time
(simulated, so a pause holds it), the record and this session's runs.

The score of an evening is depth. The record is the deepest descent: its
depth, the knights' lobby names and the date, "Record 12 • Ana, Bo •
2026-10-10". It shows on the title, in the lobby, under the depth on the HUD
("record 12") and on the fallen screen. Alone it is this machine's record,
under the name the lobby keeps for this knight ("Knight" until it is
edited). In a session the host's record is the party's: the host sets it
as a session property and every screen shows it; each node sends its
knight's name to the host, which sets them all as one. When a run goes
deeper than the record it started with, the banner "New record" goes up
over the dungeon on the step the depth passes it, once per run, with a
chime - on every screen of a session, at the host's word - and the fallen
screen says "New record". The record is kept with `Clayground.Storage`
(`KeyValueStore` "ShapesAndStone", key `record`, its depth alone under
`bestDepth`, the name under `playerName`) as soon as a run gets deeper, not
only when it falls; a joiner keeps the party's descent in its own record
too, without a banner of its own. In the browser it survives a page reload:
Clayground's `KeyValueStore` keeps it in the browser's IndexedDB
(clayground#341). The fallen screen lists every run of the session with its
depth and time, newest first: alone the runs since the game started, in a
session the host's since it was hosted. The banner's timing and the chime
are the table's `record` group.

The depth bench runs twice, as two processes, so the record crosses a
restart; each run exits with the number of failed checks. The record bench
puts a record in its store, plays a run that reaches it and one that passes
it - the banner goes up once, on the step depth 3 passes depth 2, and the
new depth is stored with the knight's name - and one that falls short, and
checks the title, the HUD and the runs on the fallen screen; with an out
dir and a window it saves `title.png`, `hud.png` and `fallen.png`. The
record party bench plays it in a session of two processes, each with a
record of its own: both lobbies and HUDs show the host's record, both
screens raise the banner once, both fallen screens list the same runs, and
the joiner's own record stays as it was. It needs the live loader
(`-DCLAYGROUND_WITH_TOOLS=ON`):

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/depth/depth.qml -- first
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/depth/depth.qml -- second
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/record/record.qml
qml -I build/bin/qml tests/record/record.qml -- <out dir>
python3 tests/recordparty/run_recordparty.py --mode local
```

Every fight number - HP, damage, timings, cooldowns, spawn counts, the heal
rate, the gold a kill drops and the village's prices - sits in one table,
`src/Balance.qml`; tuning the fight is an edit of that file. In the dojo's inspector, `eval JSON.stringify(Balance)` returns
the whole table (a bare `eval Balance` returns `null`: the inspector does
not turn objects into JSON). The balance bench checks that the knight, the
enemies, the fight room and the campfire carry the table's values, and exits
with the number of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/balance/balance.qml
```

Deeper is harder. Each dungeon is a depth, counted from 0, and the table's
`depth` group says what each depth adds to the dungeon: two more enemies
(up to `depth.enemiesCap`), fewer weak ones, more rooms with a lead, more
guardians and spitters, half an attack point per enemy, rounded, and a
fifth more HP per enemy (`depth.hp`), rounded, so the smith's sword does
not make the fights shorter the deeper the knight goes: a weak or normal
enemy falls to one charged swing or two to three swings at every depth,
with the sword the knight usually has there (the pacing bench's flow room
below). A room's lead is its one tough enemy: no room holds two, and no other
enemy is tough. `spawn.leadShare` of the rooms but the start room have a
lead at depth 0 - one in three - and `depth.leadShare` more per depth, up
to `depth.leadCap`, every room from depth 8. The rest of a dungeon's
enemies are fodder, weak and normal, so the rooms without a lead fight
in larger groups as the count grows; a creature out of a hole is fodder
too. The mix is dealt, not rolled: the share of rooms with a lead, rounded,
picked among the rooms that hold an enemy, and `spawn.weakChance` of its
enemies weak, so it follows the depth on every seed. From depth
`spawn.slingerDepth` (1) on, `spawn.slingerChance` (a quarter) of the
leads are slingers, the lead that slings metal balls (issue #322, below);
the other leads keep the mix of types they had, and a slinger is never
fodder nor comes out of a hole. In the dojo,
`applyScenario("dungeon", 4)` through `eval` lands in the dungeon at
depth 4 (the village and the fight room take a depth the same way), and
the balance bench checks depth 0, 2 and 4 against the table. The leads
bench plans 50 seeds at each of depths 0, 1, 2, 4 and 8, checks that no room
holds two tough enemies, that each has the table's count of rooms with a
lead, that a seed planned twice is the same dungeon and that the slingers
are leads only, none before depth 1 and about a quarter of the leads
after, then builds the dungeon at each depth and checks it is the planned
one:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/leads/leads.qml
```

Each depth is a range of difficulty, and how the last dungeon went picks
the spot in it. A dungeon's danger is its depth plus a position in [0, 1),
and the `depth` group adds per step of the danger, a share of a step
between two. Leaving a dungeon moves the position half way (`danger.pull`)
toward what it earned: 1 less the share of max HP lost in it - a potion's
heal does not take the loss back - or 0 after a fall. Little lost puts the
next dungeon high in its depth's range, much lost low, a fall lower still;
a descent is always harder, since the next depth's range starts where this
one's ends. The position goes on into the next run, not past a restart: a
fresh game starts at `danger.start`, 0.5. In a session the host settles it
from every knight's record: the losses averaged, and one knight's fall is
the party's. `applyScenario("dungeon", 4.8)` lands high in depth 4's range.

More knights meet more resistance. The host builds each dungeon for the
knights in the session: each knight beyond the first adds
`party.enemiesPerKnight` enemies to the spawn table, on top of what the
danger adds and within `depth.enemiesCap`, and `party.hpPerKnight` of every
enemy's HP - two more enemies and a quarter more HP per knight. Alone a
dungeon is as it was. A knight joining or leaving mid-dungeon changes the
next dungeon, not the one the party is in; the village's fight room stays
the same for any party. In the dojo, `eval knightsOverride = 4` and then
`eval applyScenario("dungeon", 2.5)` build that dungeon for four knights,
and so the next dungeons, until `eval knightsOverride = 0` counts the
session's knights again; `eval partyKnights` says whom the dungeon is built
for. The party size bench builds the same seed and
danger for 1, 2 and 4 knights and checks the enemies against the table,
and the 1-knight dungeon against the one recorded before:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/partysize/partysize.qml
```

The dungeon shows its danger (`danger.looks`): low danger has warm torches,
clean stones and dust in the air; middle fewer, cooler torches, cracks,
moss and old stains; high ember-red torches, cracked stones, bones and
glowing embers, embers in the air too. The exit stairs glow in the next
dungeon's torch colour: in a dungeon where it would stand were the party to
leave now, in the village where it stands. The danger bench feeds made-up
records and plays a descent, and builds the same seed at the same danger
twice; the looks bench saves the same dungeon at low, middle and high
danger and the stairs at a high and a low next one as PNGs, and needs a
window and the copied shaders, like the knight bench; the danger party
bench plays four dungeons in a session of two processes, the host
settling each next one from both knights' records and building it for two,
and checks that both screens' gauges show the same depth, at each camp and
in each dungeon, that both build the same camp in its depth's look, with
the same cat or none, and that at the first camp the cat looks up at the
host's knight on both screens and both show the knights sit down by the
fire and one stand up again (`--shots` saves both screens of the first three camps and
of the knights seated too):

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/danger/danger.qml
qml -I build/bin/qml tests/looks/looks.qml -- <out dir>
python3 tests/dangerparty/run_dangerparty.py --mode local [--shots <out dir>]
```

A dungeon's rooms are joined in a chain, the start room to the exit's,
and some get a second entrance: `dungeon.extraCorridors` more corridors,
one at low danger, two at middle and three at high, each between two
rooms close but not neighbours in the chain, so a dungeon has loops to
flank and to escape (`Game.addLoops`). They come from their own stream of
the level's seed, so the rooms, the enemies and the witch's reading stay
as the seed has them, and every screen of a session carves the same. Each
is drawn from the `dungeon.loopChoice` closest pairs left and carved
L-shaped, centre to centre, as the chain's corridors are; one that would
cut through or open into a third room, run along one of its own rooms'
walls, or run into the entrance's or the exit's shaft is passed over. The
exit stays reachable and the entrance blocked. The loops bench checks the
table, that a seed and danger carve the same corridors twice, and walks
50 seeds for the rules: every room and the exit reachable, as many
corridors as the table asks, none through or into a third room, along a
wall or into a shaft, each closing a loop. With an out dir and a window it
saves `loops.png`, the game's minimap of a dungeon with three loops, all
of it explored, beside the same grid with its corridors off the chain in
amber:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/loops/loops.qml
qml -I build/bin/qml tests/loops/loops.qml -- <out dir>
```

A dungeon's features - what the knights read, use, find or break - are
laid out once its rooms and corridors are carved (`Game.planFeatures`),
each kind from its own stream of the level's seed and its name, so the
rooms, the enemies, the torches and the debris stay as the seed has them,
and a kind added or retuned moves another only off a cell it takes first.
Every feature stands on a room's cell, never in the start room, on a
doorway or on a corridor's cell, at least `dungeon.clearOfEntrance` wu
from the entrance and `dungeon.clearOfExit` wu from the exit, one to a
cell. How many of a kind each room but the start room holds is the
table's `dungeon.kinds`, per danger band as the looks have it. The kinds
are the breakables, the spike plates and the arrow slits below, and last
the veins; a slit stands only on a cell on the room's edge with a wall
beside it, a vein only on one with a wall north of it, in whose face it
sits. In
the dojo `applyScenario("features")` lands in a dungeon with every kind at
its showcase count, and `applyScenario("features", 2.5, 77)` at a danger
and on a seed; the next level is built without it. The features bench
checks that the scenario places every kind and shows its breakables, that
a seed and danger place the same features twice and the scenario seed's
as recorded, that a kind laid out before the urns moves them only off the
cells it takes, and walks the
grid of 50 seeds for the rules; with an out dir and a window it saves
`features.png`:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/features/features.qml
qml -I build/bin/qml tests/features/features.qml -- <out dir>
```

Clay urns, wooden crates and barrels and crystal clusters stand on their
features' cells (`src/Breakable.qml`), coloured by the dungeon's look, the
crystals glowing; a crystal is rarer the shallower. An urn and a barrel
stand upright, drawn from the side on a shadow of their own, smaller than
a knight: they block a square of `dungeon.standing`'s `foot` wu and rise
`tall` wu. Each blocks the knights and the enemies like a small wall, a
crate and a crystal a square of `dungeon.breakableSize` wu, not the
shots, and casts no shadow; the
enemies' paths go around it. A swing breaks the nearest one in its arc, a
charged swing and the whirlwind every one they reach. Only a charged swing
breaks a crystal: a swing glances off it with sparks, the whirlwind passes
it. A broken thing may hold gold, by its kind's row in `dungeon.loot`: a
chance, an amount from `gold[0]` to `gold[1]` and `perDepth` more a depth,
a crystal more often and more than an urn or a crate. The roll comes from
the level's seed and the thing's cell, whoever breaks it, and the gold
drops where it stood, a drop as an enemy's. In a session a blow breaks the
thing at once on the screen that dealt it; the host rolls its gold, spawns
the drop and keeps the cells broken in the level as the session property
`broken`, so every screen breaks it too, a player who joins later as well,
and the drop is picked up once. The heaps of bones still break on the
breaker's screen only, with no gold. The breakables bench walks the knight
into a crate, breaks each kind with its swing, a swing's nearest of three
urns and a charged swing's other two, three crates with the whirlwind,
then every thing of the features scenario, and checks each drop against
the table on the scenario seed and the gold of 40 seeds against the
chances and ranges; with an out dir and a window it saves
`breakables.png`, an urn, a crate, a barrel and a crystal whole, and
`breaking.png`, a charged swing breaking them:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/breakables/breakables.qml
qml -I build/bin/qml tests/breakables/breakables.qml -- <out dir>
```

The break party bench checks it over the network: two processes of
Clayground's live loader, a host and a joiner, on a fixed seed. Both stand
the same breakables; the joiner's knight breaks one that holds gold, and
it must be gone on both screens with the same drop where it stood; both
knights step onto the drop and one of them gets it; the host's knight
breaks a crystal, gone on the joiner's screen too. It needs the live
loader (`-DCLAYGROUND_WITH_TOOLS=ON`) and exits with the number of failed
checks:

```
python3 tests/breakparty/run_breakparty.py --mode local
```

A spike plate is a floor stone with small holes in it on its feature's
cell (`src/SpikePlate.qml`), always the same, coloured by the dungeon's
look; it does not block. A knight whose centre steps on it makes it
click, and `dungeon.spikeDelay` seconds later its spikes rise: a knight
still on it, and not dashing, takes `dungeon.spikeDamage` and
`spikeDamagePerDepth` more a depth, never more than `spikeCap` of its
max HP (`Game.spikeDamageAt`); no defence, shield or grace takes any of
it. Then the plate stays sprung, bent spikes over a stain, and never
fires again. The enemies walk over it. Alone the delay runs on the
physics clock, so the dojo's pause holds it. In a session the knight's
game that sets a plate off reports it and the moment its spikes rise on
the session clock to the host, which keeps the plates set off in the
level as the session property `sprung`; every other screen clicks and
raises that plate at that moment, a player who joins later sees it
sprung, and each game judges the spikes on its own knight alone. The
spikes bench lands in the features scenario, checks its plates and that
laying them out moved another feature only off a cell a plate took,
stands an enemy on a plate, which stays armed, and the knight on
another: it clicks, the spikes rise `spikeDelay` later and take what
`spikeDamageAt` says, and the plate fires once. A knight that dashes
at the click takes nothing; the damage stays under the cap from depth 0
to 60, and at depth 0, 3, 8 and 20 the spikes take that much. With an
out dir and a window it saves
`plates.png`, a plate armed beside one sprung, and `rising.png`, the
spikes rising under the knight:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/spikes/spikes.qml
qml -I build/bin/qml tests/spikes/spikes.qml -- <out dir>
```

The spike party bench checks it over the network: two processes of
Clayground's live loader, a host and a joiner, on a fixed seed. Both lay
the same plates; the joiner's knight stands on one, its own game takes
the damage and the host's screen shows the plate sprung and the joiner's
HP as the joiner's game has it; the same the other way round; a knight
that dashes at the click takes nothing; two knights on one plate each
take the damage once, and a plate stepped on again does nothing. It
needs the live loader and exits with the number of failed checks:

```
python3 tests/spikeparty/run_spikeparty.py --mode local
```

An arrow slit is a narrow dark opening in a stone frame, set into the
wall beside its feature's cell on a room's edge (`src/ArrowSlit.qml`), and
fires across the room along the cell's row or column to the wall facing
it; its line never ends in a doorway. It fires on the beats of its rhythm,
`dungeon.slitBeat` seconds each, from the table's `slitRhythms` - a
single shot and a rest, "1 - 1 - pause", a volley of three, a stream and
a hail of one a beat, the faster ones only at a higher danger. A room's
second slit takes the first's rhythm half a turn later, so the two take
turns. Before each shot a ring in the telegraph colour closes on the slit
over `slitWarn` seconds and its opening glows, as an enemy's parry ring
closes on it, and the ring flashes white as the arrow leaves. Every slit
leaves a safe way past, and the generator checks it: a lane, the room's
doorways joined by cells on no slit's line and under no breakable, or a
gap, a rest in its rhythm longer than `slitGapMargin` times what a knight
takes to walk over the line (`Game.slitGap`, `slitCrossTime`); a room
with neither takes the band's first rhythm with a gap. An arrow
(`src/Arrow.qml`) flies at `arrowSpeed` and hurts only knights: one in its
line takes `arrowDamage`, `arrowDamagePerDepth` more a depth, never more
than `arrowCap` of its max HP, less its defence (`Game.arrowDamageAt`), a
blow with its knockback and grace. A held shield facing it stops it whole
for the shield's mana, as it does a spitter's shot; a perfect block sends
it back along its line to break on its slit; a dash passes through it, a
volley too. The beats run on the trap clock: the session clock in a
session (`Network.sessionTime`), so every screen fires the same arrow at
the same moment, alone the physics clock, held by the dojo's pause. An
arrow's flight is worked out from that clock, the same on every screen.
Each game judges the arrows on its own knight and tells the others what
became of one that hit, was blocked or sent back, which goes on their
screens too. A room holds at most one slit at any danger, at high danger
0.6 a room (`dungeon.kinds.slit`). The slits bench lands in the features
scenario, one slit a room: it checks that slits stay that rare, each slit
in its wall, on its line across its room, with a rhythm of its band, that
laying them out moved no other feature and that two laid out in a room
take turns. A knight in a line, its back to the slit,
sees it glow and is hit by the arrow of its beat for what
`arrowDamageAt` says; facing it with the shield held it blocks the next;
raised just before one, a perfect block sends it back to its slit; a
dash across the line as an arrow passes takes nothing and the arrow flies
on to the wall. Then it walks the slits of 50 seeds across the danger
bands for a lane or a gap. With an out dir and a window it saves
`glowing.png`, a slit winding up, and `firing.png`, its arrow just out:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/slits/slits.qml
qml -I build/bin/qml tests/slits/slits.qml -- <out dir>
```

The slit party bench checks it over the network: two processes of
Clayground's live loader, a host and a joiner, on a fixed seed. Both lay
the same slits with the same rhythms, and for three seconds fire the same
arrows, each due at the same session time and leaving within a frame or
two of it on both screens; the joiner's knight stands in a line, its own
game takes the arrow and the host's screen shows its HP and the arrow
gone; its perfect block sends the next arrow back to the slit on both
screens.
It needs the live loader and exits with the number of failed checks:

```
python3 tests/slitparty/run_slitparty.py --mode local
```

Some room entrances get a door (`src/Door.qml`): a doorway, a corridor's
cell beside a room with rock on its two other sides, gets one with
`dungeon.doorShare`'s chance at the danger's band, every doorway in the
features scenario (`Game.planDoors`). The doors come from their own
stream of the level's seed, so the rooms, the enemies and the features
stay as the seed has them. Two jambs narrow the doorway to a wooden leaf
`dungeon.doorWidth` wu wide, one knight, and every door starts closed.
Closed it blocks the knights, the enemies and their shots like a wall,
and the enemies' sight: an enemy does not see a knight behind it. E
within `doorReach` wu of a door's centre, with no one to talk to, opens
or closes the nearest - an E shows over it - unless a knight or an enemy
stands where its leaf closes; open it swings into the room. An enemy
chasing through a closed door stops within `doorBashReach` wu of it,
winds up with its ring for `doorBash` seconds and bursts it open
(`Game.bashDoor`); a bashed door lies in splinters and stays open, and E
does nothing at it. The enemies' paths come from Clayground's
`GridPathfinder`, fed the grid turned half a turn so they are the paths
of the game's own A* before it; a closed door counts as `doorPathCost`
cells more. The pathfinder takes no cost per cell (clayground#423), so
the game searches twice, through the closed doors and around them, and
takes the way around when it is no longer than the way through and the
doors' cost. Alone the game owns the doors; in a session the host does:
a node's E asks it, and it keeps the doors open or bashed in the level as
the session property `doors`, so every screen shows them so, a player
who joins later too. The doors bench lands in the features scenario: the
knight walks into a closed door, which stops it, opens it with E and
walks through, cannot close it standing in the doorway and closes it from
beside it; a closed door hides the knight from an enemy beyond it and an
open one does not; a grunt that spots the knight through the open door
chases it, and with the door shut stops at it, winds up with its ring for
`doorBash` seconds and bursts it open, and E leaves the bashed door
open; a grunt that comes through another door and has it shut behind it
does not bash it, since a door closing has the enemies on the chase plan
their paths anew. Then it lays out the doors of 50 seeds across the bands: each on a
doorway and never in the entrance's or the exit's shaft, about
`doorShare` of the doorways, the same twice on a seed and danger. With an
out dir and a window it saves `closed.png`, `open.png`, `bashing.png`
(the ring half closed) and `bashed.png`:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/doors/doors.qml
qml -I build/bin/qml tests/doors/doors.qml -- <out dir>
```

The door party bench checks it over the network: two processes of
Clayground's live loader, a host and a joiner, on a fixed seed. Both lay
the same doors, all closed; the joiner's knight opens one with E and it
is open on both screens; the host's closes it and it is closed on both;
the joiner's E in the doorway of a door the host opened leaves it open;
a door the host's enemy bashes is bashed on both screens, and the
joiner's E leaves it so. It needs the live loader and exits with the
number of failed checks:

```
python3 tests/doorparty/run_doorparty.py --mode local
```

Some dungeons hide a secret room off a room but the start room
(`Game.planSecrets`): `dungeon.secrets` of them at the danger's band, a
whole number and its fraction a chance of one more, one in the features
scenario. Each is a chamber of `secretSize` by `secretSize` cells behind
one cell of its room's wall, not at a corner, with rock all round, laid
out from its own stream of the level's seed after the features and the
doors, so nothing else of the dungeon moves. The cell shows a hairline
crack with dust breathing out of it onto the floor in front
(`src/SecretWall.qml`). Until it is opened the chamber is rock in the
grid: the walls, their faces, the shadows, the enemies' sight and paths
and the minimap take it as stone, so it never lies on a way to the exit.
A dash whose knight reaches the cracked face - within `secretDashReach`
wu of it, its centre in front of the cell - bursts it open when it heads
in no more than `secretDashAngle` degrees off straight; at a flatter
angle it glances off with a puff of dust and a knock, and E does nothing
there. Opened, the walls on its cells go, the faces and rims it bares -
built with the level, hidden, so they lie under the knights - show, and
its cache stands on its floor: `cacheThings` urns and crates
and, with `cacheCrystal`'s chance, a crystal cluster, each with the gold
of its `cacheLoot` row, more than the same thing holds elsewhere. Alone
the game owns the secrets; in a session the host does: a node's dash
asks it, and it keeps the secrets opened in the level as the session
property `secrets`, so every screen opens them, a player who joins later
too. The secrets bench lands in the features scenario: the chamber is
rock and the minimap shows it so with the knight in front of it; E there
does nothing, nor does a dash into the plain wall one tile off; a dash
65 degrees off straight glances off, one 20 degrees off bursts it open;
then the door and room are floor on the grid and the minimap, the faces
and rims it bared lie under the knight, the knight
walks in, the cache stands with more gold than elsewhere and the run
counts one secret. It walks 50 seeds across the bands: every chamber rock
while closed, the exit reachable without it and the chamber not, its
front cell reachable, the same twice on a seed and danger, more secrets
the higher the band. On fixed seeds the witch mentions a hidden chamber
exactly when the next dungeon has one. With an out dir and a window it
saves `clue.png`, the cracked cell between plain wall, and `opened.png`:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/secrets/secrets.qml
qml -I build/bin/qml tests/secrets/secrets.qml -- <out dir>
```

The secret party bench checks it over the network: two processes of
Clayground's live loader, a host and a joiner, on the first seed from
424242 whose first dungeon hides a secret room. Both hide the same
chambers, closed and rock; the joiner's dash into the wall one tile off
leaves it closed on both screens, its dash into the cracked face opens it
on both, the door and room floor and the cache standing on both, and
both count one secret found. It needs the live loader and exits with the
number of failed checks:

```
python3 tests/secretparty/run_secretparty.py --mode local
```

**Veins:** the deep keeps gems in its walls (#154). A vein is a cluster of
small faceted gems half sunk into a wall's face, dim in the stone; where
the lantern's light reaches it one facet winks a glint, and coming close
it shimmers once. The wall face round it is rough rock, a miners' face
of angular chunks in flat facets, a cell to each side of the vein
(`rockCells`) as far as the face runs, breaking off raggedly where the
bricks go on. The mouse aiming at a vein with the knight in reach of it
starts the dig (#169): the sword folds into a pickaxe, held towards the
vein, and a ring closes on the vein once every `ringTime` seconds, in
the parry ring's look and white while a strike would be clean. The left
button aimed at the vein strikes with the pickaxe instead of swinging the
sword; aimed anywhere else it swings, and E only talks and opens doors.
A click within `window` seconds of a close, before or after it, strikes
clean: sparks in the gem's colour, a crack through the stone, the
pickaxe's chink and a tink a pentatonic step higher with each clean
strike, so a well-cut gem plays a rising phrase. Any other click, or a
second one on the same close, chips: grey chips and the chink alone. A
vein takes three to five strikes (`strikes`, by the level's seed and its
cell); the last splits the stone with a crumble, and the gem is won: it
rises off the face spinning once, flies up above the knight with a
three-note chime and holds there a moment, bigger and lit (`wonAbove`,
`wonScale`, `wonHold`), the bigger the more of the strikes were clean
(`gemSize`). A clean cut, every strike clean, holds in a white ring with
a star turning on it under CLEAN CUT; any chipped strike breaks notches
out of it, it sheds grey flakes, and says CHIPPED. Then it drops into
the pouch, and the HUD's count of its shape bumps, bigger and white a
moment. The aim moving off the vein, walking off, raising the shield,
swinging or dashing ends the dig, and the pickaxe folds back into the
sword. The ring and the window count the
physics steps, so a pause or a hit stop holds them. The gem's shape and
colour come with the depth (`shapes`): an amber tetrahedron from depth 0,
a jade cube from 2, a sapphire octahedron from 4, an amethyst
dodecahedron from 6 and an ember icosahedron from 8. Every number is
`Balance.deep`; the chink, the tink and the crumble play live from their
recipes in `sound/`, the chink and the tink transposed per play.
The dojo's `applyScenario("deep")` lands the knight in front of one in a
walled room, its spawn hole in the same wall (#157), and
`applyScenario("deep", 4)` shows depth 4's gem. The deep
bench checks, with the real mouse, that the scenario lands in reach of
the vein and shows each shape at its depth, that aiming at the vein
brings out the pickaxe and the ring, that on single physics steps a
click on the vein on a close and up to the window before or after it
strikes clean with the chink and the rising tink while a step outside
it, or a second click on the same close, chips with the chink alone,
that a strike held a beat on the wall clock between two steps is judged
by the steps, that the gem's size grows with each clean strike from
`gemSize[0]` to `gemSize[1]` and the split crumbles and chimes, that the
shield, walking off, a swing or a dash ends the dig, that E at the vein
starts no dig and strikes nothing, that the mouse moving off the vein
ends the dig and the left button aimed away swings the sword, that a
clean cut is won ringed and a chipped one notched, held `wonAbove` above
the knight and grown, then counted on the HUD with a bump, and that the
vein sits in a rough rock face:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/deep/deep.qml
```

In a dungeon the veins are features (`dungeon.kinds.vein`, the last kind,
so no other kind moves for them): each room but the start room holds
`perRoom` of them at its danger band, each in the face of the wall north
of its cell, and a torch whose spot a vein takes stands on the nearest
spot of its wall without one. A vein is nearly invisible in the dark;
the lantern of any knight within `glintReach` makes it glint, brighter
the nearer in `litLevels` steps, and while this screen's knight is within
`shimmerReach` a faint shimmer of its colour breathes round it. The
deepest gem, the icosahedron, glows on its own (`selfLit`). A gem cut
goes into the knight's pouch, worth `value[0]` gold with no clean strike
up to `value[1]` with all of them clean (`Balance.deep.shapes`); the HUD
shows a gem of each shape the pouch holds and how many, beside the gold.
The pouch goes with the knight from level to level, and the smith buys
it: talking to him, his first ware is the gems, 1 sells them all for
their worth (the keys 1 to 6 pick his wares now). A knight that falls
drops its pouch where it fell: another knight whose centre comes within
`pouchReach` of it, or who lifts the fallen one up, takes it; one left on
the floor is lost with the level. In a session each screen judges its
own knight's strikes, and the host decides the rest, as it does the
gold: a node tells it a vein split and how many strikes were clean, the
host splits it on every screen (the session property `veins`, a node
that joins later too) and gives the gem of its own vein to the first
knight that split it. A joiner's knight shows its gem won only once the
host gave it; a claim the host refuses - another knight split the vein
first, or the host is on another level - shows a grey gem that rises,
shakes and crumbles under LOST. A fallen knight's pouch is the host's
replicated object, given to the first knight that claims it; a joiner's
pouch leaves its knight once the host laid it down, and one dropped on
another level than the host's stays with the knight. The dungeon master has a row for the veins per room. The
veins bench builds 20 seeds at a low, a middle and a high danger twice
and checks the same veins, gems and strikes on the same cells, each by
the rules, none in the camp or the fight room; that a vein is dark out
of every lantern and glints in one, the icosahedron glowing; that two
cubes cut clean and chipped go into the pouch at the table's values, the
HUD counts them, the camp keeps them and the smith buys them; that a
knight falling alone drops its pouch; then a host and a joiner in one
process: the same veins, a vein cut on either screen split on both with
the gem the cutter's, a second claim given nothing and shown LOST, both
knights cutting the same vein with the host's claim first - the joiner's
gem not shown until the host answered, then LOST, the gem the host's -
a pouch dropped on another level refused, a fallen host's pouch on both
screens taken by the joiner lifting it up, and a fallen joiner's, still
with it until the host answered, taken by the host walking over it. Every
vein of the 60 dungeons sits in a rough rock face:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/veins/veins.qml
```

The vein party bench checks it over the network: two processes of
Clayground's live loader, a host and a joiner, on seed 424242. Both show
the same veins with the same gems and strikes; a vein the joiner cuts is
split on both screens and its gem is in the joiner's pouch, one the host
cuts is split on the joiner's screen too, and both show the same veins
split. It needs the live loader and exits with the number of failed
checks:

```
python3 tests/veinparty/run_veinparty.py --mode local
```

**Spawn holes:** digging is a fight you choose (#157). A room that holds
a vein has one spawn hole low in the face of its north wall: a small dark
burrow with a ragged rim, at rest just a detail of the wall. It stands
`gap` cells or more from the room's veins where the wall allows, off
their rock face, a torch, a slit, a secret, a feature's cell and a
doorway; a small room whose wall leaves no such cell lets go of those
one after the other, last putting out a torch to take its place. Holes
are laid out after everything else, from their own stream of the
level's seed, so nothing moves for them. Each gem cut from a vein of
the room wakes it by chance (#175), likelier the more the gem is worth,
the more its room's miners dug (#176) and the more knights the level
was built for: `wakeChance` plus `wakePerGold` for each gold of the
gem's worth and `wakePerDig` for each strike a miner of the room made
while the hole rested, times `wakePerKnight` more for each knight past
the first, at most `wakeMost`. With the
numbers today, on the holes bench's seeds, one knight wakes it for two
in five of the shallow tetrahedrons cut clean and three in four of the
deep icosahedrons, two knights for half of the one and nearly all of
the other. The roll is the vein's
own, from the level's seed and its cell, so the same seed and party
wake the same holes, and a gem worth more, or cut after more digging,
never wakes fewer; the strikes before the cut wake nothing. Woken, dust puffs from its rim and
a low rumble plays, `eyesAfter` seconds later two eyes open in its dark
and a groan comes from inside. `telegraph` seconds after the eyes
(never less than `enemy.minTelegraph`) creatures of the depth's kinds
crawl out of its mouth, each with the rumble: `waves` waves of
`perWave`, `waveGap` seconds apart. `closeAfter` seconds after the last
one its rim crumbles shut, a heap of rubble, and it never wakes again.
The hole's sounds are quieter the further it is from the knight. Every
number is `Balance.deep.hole`; the rumble and the groan play live from
their recipes in `sound/`. In a session the host, which decides every
cut gem, rolls the wake, runs every hole, sends its creatures as it
sends every enemy, and publishes the holes' stages and waves (the
session property `holes`), which every screen shows and hears in order,
a node that joins later too. The dojo's deep scenario has the vein's
hole in the same wall; whether its gem wakes it depends on the seed
(`eval applyScenario("deep", 3, 424243)` wakes it for a gem cut clean,
the scenario's own 424242 does not). The holes bench builds 20 seeds at
a low, a middle and a high danger twice and checks the same holes on the
same cells, one in each room with a vein and none elsewhere, each on its
wall's face off the veins, torches, slits and secrets, none in the camp
or the fight room; that the deep scenario shows one; that on a seed
whose roll fails the cut gem leaves it at rest, and on one whose roll
wakes it the cut brings dust with the rumble, then eyes with the groan
`eyesAfter` later, the first creature `telegraph` after the eyes, the
waves from the hole's cell, the close with the crumble, and that a gem
cut after it wakes nothing. Then it rolls the first vein of each hole
on 40 seeds at a shallow and a deep danger for 1 to 4 knights, its gem
cut all chipped and all clean, and checks that the share of woken holes
rises with the gem's worth and with the knights (unless every chance is
at `wakeMost`) and lies near the mean chance; and on 10 of the seeds,
built and cut twice for two knights through the game's own cut, that it
wakes the holes the roll says, the same both times:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/holes/holes.qml
```

The hole party bench checks it over the network: two processes of
Clayground's live loader, a host and a joiner, on seed 424242. Both show
the same holes at rest; the knights cut a vein of each hole's room in
turn, every strike clean, the joiner's first. Where the host's roll says
the gem wakes the hole, both screens see it go through the same stages
and show the same creatures at its mouth, the first no sooner than
`enemy.minTelegraph` after the eyes; where it says not, the hole stays at
rest on both screens. On that seed the roll wakes two of its three holes.
It needs the live loader and exits with the number of failed checks:

```
python3 tests/holeparty/run_holeparty.py --mode local
```

**Travellers of the deep:** the deep draws people down (#176). A room
that holds a vein holds, with `Balance.dungeon.travellers.chance` at its
danger, a traveller on its floor in front of the rock face beside one of
its veins, off a vein, the hole, a torch, a slit, a secret and a
feature's cell, laid out after the holes from its own stream of the
level's seed, so nothing moves for it; no figure stands in a wall. A
lost traveller sits there huddled, arms round its knees, a pack on its
back, trembling with fear. A miner came for the treasure: it stands
beside the vein, a lamp on its cap, and while a knight is within
`digReach` it swings its own pick at the rock every `digEvery` seconds,
a quiet tink and a few chips each time. Each of its strikes while the
room's spawn hole rests makes a gem cut there likelier to wake it
(`hole.wakePerDig`), so a miner is pressure. E within `talkReach` of
either talks to it ("[E] Talk" shows over it): a lost one says its
thanks, a miner is talked into leaving because the deep is too
dangerous, and either walks off toward the room's way to the exit,
fading out of sight, while a warm low major chord plays - the only one
in the dungeon's sounds. Talking never wakes the hole. A miner still
there when its hole's first wave comes flees the same way, without the
chord. The pickaxe is the veins' alone: aimed at a traveller it starts
no dig. Every number and line is `Balance.deep.traveller`; the chord
plays live from its recipe in `sound/`. In a session the node whose
knight talked to one shows its line at once and tells the host; the
host decides how it goes on and publishes every traveller that goes on
(the session property `deepTravellers`), which every screen shows, a
node that joins later too, and counts the miners' strikes as it rolls
the holes. A talk that reaches the host for another level, or for one
gone already, it refuses, as it refuses a gem: on the talker's screen
the line stops and the traveller stays, to be talked to again. The dojo's deep scenario has a miner and
a lost one either side of its vein, and a special beside them. This
replaces #158's petrified figures freed with the pickaxe.

The talks bench builds 20 seeds at a low, a middle and a high danger
twice and checks the same travellers on the same spots, at most one in
a room with a vein and none elsewhere, each with its feet on the room's
floor in front of its vein's rock face, off the veins, the hole,
torches, slits, secrets and features, both kinds among them, none in
the camp or the fight room; then in the deep scenario that the miner,
the lost one and a special stand on the floor, the lost one trembling,
and the pickaxe aimed at the miner starts no dig; that the miner digs
only with a knight near, its strikes counted by its hole and raising
the wake chance by `wakePerDig` each; that on a seed whose clean gem
alone leaves the hole asleep the gem cut after the miner dug wakes it,
and the same gem after the miner was talked off does not; that E talks
to the lost one, the miner and the special, each says its line, the
chord plays, each walks off and is gone, the miner digs no more, the
hole stays asleep and the special joins the camps, kept with the
record; that a talk the host refuses stops the line and the traveller
can be talked to again; and that a miner still there flees at the
hole's first wave:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/talks/talks.qml
```

The talk party bench checks it over the network: two processes of
Clayground's live loader, a host and a joiner, on seed 424244, whose
first dungeon holds a miner and a lost traveller. Both show the same
travellers on the same spots; a talk of the joiner's for another level
shows its line on the joiner, the host refuses it, and the traveller
stays there to be talked to again. With the joiner's knight by the miner it digs on both
screens and the host counts its strikes toward the hole. The joiner's
knight talks to the miner and the host's to the lost one: each time
both screens show the same line, the leaving the host decided, the
chord, and the traveller gone. Each process keeps a special of its own
with its record; in the camp after the dungeon both screens seat the
host's special and the two that left by the fire, both fires heal by
the host's special alone, and the joiner's own record keeps its own
special. It needs the live loader and exits with the number of failed
checks:

```
python3 tests/talkparty/run_talkparty.py --mode local
```

**Freed at the camps:** the travellers of the deep that left toward the
exit in a run, talked off or fled, sit by the fire of the next camp of
that run only, the one after the dungeon they left (#159, #177). They sit huddled on a ring round the fire
(`Balance.deep.camp`), off the camp's travellers and its cat, so the
figures round the fire are the count of those sent up in the dungeon
just behind; a new run's camps start without them. Rarely a traveller of the deep is
special (`Balance.dungeon.travellers.specialShare`): one of the few of
`Balance.deep.specials`, with a faint gold edge and a gold glow. Which
one, and of which kind, comes from the level's seed alone, whatever the
record holds; one already with the camps is there as an ordinary
traveller of its kind. Talked to, it says its own line
and leaves, and joins the camps for good: it sits by every camp's fire
after that, across runs, says its camp line to a knight near it, and
gives the fire a comfort, never fight power - Maren the healer heals
twice as fast there, Brannoc the cook refills mana twice as fast, Tamsin
the lamplighter makes the fire's light reach further. The specials with
the camps are kept with this machine's record (`KeyValueStore`
"ShapesAndStone", key `specials`). In a session the host's record decides
which specials sit at the camps, on every screen (the session property
`specials`), and the host's run decides who of the run sits there (the
session property `freed`); a joiner keeps a special talked to in the
party with its own record too. The title and the fallen screen show who was
freed tonight ("Freed tonight: 2 lost travellers, a miner, Maren") and
the specials with the camps ("With the camps: Maren the healer"); tonight
is since the game started, in a session since it was hosted or joined.
The camp side lives in `src/CampFreed.qml`. The freed bench checks that a seed holds the same travellers with an
empty and a full record, its special an ordinary one with the full; it
talks to every traveller of a dungeon at depth 2 and checks that they
sit at the camp after depth 2, not at the one after depth 3, and are
gone in a new run; then
talks to the deep scenario's special and checks it is kept with the
record, sits at the next run's first camp with its line and the fire
heals by its comfort; in that run it sends depth 2's travellers off
again and checks the special and them at the camp after depth 2, the
special alone at the one after depth 3; then the fallen screen and the title. With an out dir it saves
`fallen.png` and `title.png` (and `camp.png`, `special.png`, which need a
window that draws the world):

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/freed/freed.qml
qml -I build/bin/qml tests/freed/freed.qml -- <out dir>
```

**Dungeon master:** *Dungeon Master: On* on the title (Enter turns it
over, kept for the next visit) shows a panel before each dungeon to a solo
player or the host, never to a joiner. Its rows are the settings of
`Balance.dungeonMaster` - enemies per room, the share of rooms with a
lead, spike plates, arrow slits and breakables per room, rooms, base depth, relative difficulty (the
danger's position in its depth's range) and veins per room - at the
values the game would use. W/S picks a row, A/D or the arrows turn it a
step and set it (gold),
Backspace or a double click gives it back to the game. G shows the
dungeon Enter then enters, with its enemies by tier and how many of them
lead a room, breakables, spike
plates, arrow slits, doors and secret rooms; G again rolls a new seed for
it, and a row turned while a map is shown redraws it on the same seed.
Enter or Space goes. The settings set hold for that dungeon and the ones
after, until given back, and are kept (in the browser in `localStorage`);
C puts them on the clipboard as JSON, V reads such a JSON back. They
override `Balance` for that dungeon only: per-room counts are exact for a
whole number in every room but the start room, as long as the room has
the cells; breakables split their number between urns, crates and
crystals as the band does. A base depth makes the dungeon as hard as that
depth - its enemies, their blows, the traps' damage and the gold - while
the run, its gauge, record and the smith stay at the depth reached. In a
session the host's settings and seed go with the level, so every knight
plays the host's dungeon; the joiners wait where they are while the
host's panel is up, told that the dungeon master prepares the next
dungeon. A new setting is a row in `Balance.dungeonMaster`; a
row with `kinds` sets those features per room with no code. The dungeon
master bench sets every row, checks the preview's and the built
dungeon's counts per room and its rooms with a lead, that the dungeon entered is the one previewed,
that Go with nothing set builds the game's own dungeon, the kept
settings in a game started again, and Copy and Paste; the master party
bench plays two dungeons in a session of two processes and checks that
the joiner is told it waits and enters the dungeon the host generated:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/dungeonmaster/dungeonmaster.qml
python3 tests/masterparty/run_masterparty.py --mode local
```

Enemy AI, knockback and the knight's dash and cooldowns count the time the
physics steps simulate (the AI thinks on a `PhysicsTimer`), not wall clock:
the dojo's pause, its single step and a hit stop hold them with the world.
A new fight timing belongs on the same clock. The clock bench pauses the
game, puts an enemy into its telegraph and the knight into its cooldowns,
single-steps them on, hit-stops them (the parry ring with them), and exits
with the number of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/clock/clock.qml
```

A full hit stop steps the world by 0 s, and a blow can land inside it: a
knockback sums its steps to find its start speed, and on a zero step it
sums them on a normal step of 1/60 s instead, so it is as far as ever and
the game goes on. The hit stop bench throws the knight back and an enemy
off the shield on a normal single step, then again inside a full hit
stop, checks the speeds match, the stop holds both knockbacks and they
run out after it, and exits with the number of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/hitstop/hitstop.qml
```

Entering a dungeon - a run's first and each one after a camp - opens with a
descent intro: the depth and the dungeon's name for half a second, then a
count of 3, 2, 1, half a second a beat, then Go. Until Go the world is held
as under the solo pause: nothing moves, the knight's swing, shield, dash and
whirlwind are refused and no blow lands on a knight or an enemy. Each beat
plays the count's knock (`sfx/descent_count`), Go an octave up. The name is
an adjective of the dungeon's danger band and a place, drawn from the
level's seed, so in co-op every screen shows the same. In co-op the count
starts once every knight has arrived in the dungeon, on the session clock,
so it ends at the same moment on every screen; a knight not arrived after
6 s holds the others no longer. The camp, the fight room and the dojo's
scenarios have no intro. The lengths, the names and the wait are
`Balance.intro`. The game's window and the dojo show it; a bench that
builds the game itself goes on without unless it sets `descentIntro`, and
the party benches turn it off. The descent bench steps through the intro
alone and in a session of a host and a joiner in one process, checks the
hold, the beats and its length, and exits with the number of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/descent/descent.qml
```

Before the intro counts, the knight picks its special for the dungeon: the
whirlwind, the stun or the bolt (`Balance.specials`). The choice shows a
card for each with its name, a line of what it does and the mana it costs
this knight, under the depth and the name, and the count starts once it is
made. The arrows, A and D or a pad's stick move along the cards; 1 to 3, a
click, Enter, Space, E or the pad's A take one. Q or R2 then let loose the
special picked and nothing else, the HUD shows its name and mana right of
the mana bar and the controls hint names it. The pick holds for the dungeon
and the camp after it, and the next choice opens on it. In co-op every
knight picks its own; a knight that has arrived and still chooses holds the
count however long it takes, and a knight that has picked shows "Waiting
for the party" meanwhile. Only the specials in the game are offered, and with one there is
no choice: today all three are in. Without an intro (the fight
room, the dojo's scenarios, a bench that turns it off) the knight keeps the
special it has, the whirlwind at the start. The Control Input page calls
the special's button *Special*; it keeps the action id `whirlwind`, under
which a rebound key is kept. The specials bench picks with the keys, the
synthetic pad and a click, checks what the choice, the HUD, the hint, Q, R2 and the
smith's blade do with each, then has a host and a joiner each pick their
own, and exits with the number of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/specials/specials.qml
```

The stun (`Balance.stun`, issue #318) is the special for a crowd: for its
mana (`stun.mana`, 15, the balanced blade's share of it) the knight bashes
with its shield where it stands, and every weak and normal enemy whose
centre is within `stun.reach` wu of the knight's, all round it, freezes
for `stun.freeze` seconds of the physics clock. A frozen enemy neither
moves nor strikes: an attack it had under way is over, no blow knocks it
back, nothing pushes it, a guardian's shield takes no blow and a shield
push or a bash does not stagger it out of the freeze. It is drawn in ice
blue with a white rim and holds its breath, and thaws into the chase. A
room's lead or the Warden in reach is never frozen: a stun in its wind-up
- a strike's, a crushing blow's or a shot's - ends it, no blow comes of
it and its string is over, and it goes for the knight again at once,
neither staggered nor in its recovery and its stance as it was, so the
stun never opens it; out of a wind-up a stun does nothing to it. The bash
rings out to the stun's reach with sparks all round and plays its own
cue, `sfx/stun_bash`, a deep thump with a short iron ring and frost over
it. In co-op the host applies a joiner's stun to the enemies it runs, and
the frozen state shows on every screen; the other screens see the knight's
shield flash and hear the bash, fading with the distance. The fight
record counts the stuns, the enemies they froze and the wind-ups they
ended.

The bolt (`Balance.bolt`, issue #319) is the knight's one way to hurt
something out of the sword's reach: for its mana (`bolt.mana`, 15, the
balanced blade's share of it) the knight lets a blast loose from its
centre along its aim, the way it faces. It flies `bolt.speed` wu a second,
`bolt.size` wu across, at most `bolt.reach` wu, and hurts the first enemy it
meets for `bolt.damage` times the knight's atk, less the enemy's defense.
It is a blow as any other: a guardian's shield takes it from the front,
and a room's lead takes it as a swing (issue #364) - into its guard a
share, in a rest or its retreat all of it, in an opening more; the Warden a
chip of it -, and it wears the stance, but never below one wear, so a bolt
never breaks a stance and never opens a lead; the sword's next blow does. A wall or a closed door
ends it, past its reach it fades out, and it passes the breakables as the
spitter's shots do. It hurts no knight. It is drawn violet round a white
core with a light of its own; where it ends sparks fly, and it plays its
cues, `sfx/bolt_shot` as it leaves - a dry crack and a bright zap falling
away - and `sfx/bolt_hit` where it hits, a snap and a low thud with a
falling glint, quieter at a wall. In co-op the knight's own screen flies
the bolt that deals the blow - to an enemy the host runs as an enemy blow -
and every other screen flies it too, to be seen, ending it where the
knight's screen says it ended. The fight record counts the bolts and the
ones that hit. The bolt bench shoots it alone at enemies in a row, up, into
nothing and at a wall, at a guardian's shield, at a lead and the Warden,
then has a joiner and a host each shoot through the other's knight, and
exits with the number of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/bolt/bolt.qml
```

A combo of two directions just before the special's button fires the
special's stronger version for the same mana (`Balance.combo`, issue
#320): the moves away from the knight's aim, then towards it - with the
keys, the stick or the touch pad, as they are bound - and the button
within `combo.window` seconds. On a physics step the moves point away
when they are within `combo.cone` degrees of the way opposite the
knight's facing, towards when within it of the facing, and nowhere under
`combo.deadZone` of a full push; towards no later than `combo.gap` seconds
after the last step away enters the combo. Locked on an enemy, or aiming
up, it is S then W. Away is judged against the facing from before the
moves turned it, for at most `combo.awayMax` seconds of pushing away, so
with a pad's left stick aiming - its right stick at rest, the knight
facing the way it walks - the knight turns round at once and the push
still reads as away; pushed away longer, it has turned round. The knight walks on through it, and someone who
never learns it loses nothing: the button later than the window, the
combo the other way round or the moves away again after it fire the
normal special. The stronger versions: the whirlwind spins
`combo.whirlwind.duration` seconds, hits within `combo.whirlwind.reach`
for `combo.whirlwind.swing` times atk and still needs full momentum; the
stun freezes for `combo.stun.freeze` seconds within `combo.stun.reach`, a
lead or the Warden in it still only losing its wind-up; the bolt deals
`combo.bolt.damage` times atk, `combo.bolt.size` wu across at
`combo.bolt.speed`, still the bolt's share on a lead's stance and never
breaking it.
Each has a name - *Tempest*, *Quake*, *Lance* - that shows over the
knight as it fires, with a gold ring and sparks round it and the swell
`sfx/special_surge` over the special's own sound; the stronger whirlwind's
blade glows gold, the stronger stun's ring and the stronger bolt are gold.
A whirlwind out of a full charge and a dash stays the normal one. The
choice of specials names each one's stronger version on its card and
the combo under the cards, in the keys as bound ("aiming up: S W Q") or
for the stick. In co-op the other screens see the name, the ring and the
stronger whirlwind, hear the swell, fly the stronger bolt big, and the
host freezes its enemies for the stronger stun's freeze. The fight
record counts the stronger specials (`strongSpecials`). The combo bench
enters the combo with the pad's left stick alone, the aim following it,
checks that an about-turn on it faces the knight the new way at once,
then with the keys, the pad's stick and rebound keys, late,
the wrong way round and away again, checks each special's stronger
version, the choice's combo line, and a joiner's stronger stun and bolt
on the host, and exits with the number of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/combo/combo.qml
```

A kill chain makes the knight's blows stronger while it holds (issue
#321). Each pip the chain adds - one every `chain.pipEvery`-th link, still
a momentum pip too - makes every swing (normal, charged, parried, on the
shield or in a dash) and every hit of the whirlwind deal
`chain.bonusShare` more of its damage, whole points, up to
`chain.bonusCap` more: with 0.15 and 0.45, +15 % at 3 links, +30 % at 6,
+45 % from 9 on. The bolt and a shot sent back get no bonus. A hit the
knight takes ends the chain and the bonus with it, and so does
`chain.window` running out with no kill; the momentum the chain added
stays. While the bonus holds the HUD shows it right of the special, "CHAIN
+15%" in `chain.bonusColor`. A kill bursts more the longer its chain:
each link past the first, up to `chain.burstLinks`, adds
`chain.burstShards` shards and `chain.burstSparks` sparks and widens its
ring by `chain.burstRing` wu, on every screen in co-op. The fight record
counts the blows the bonus made stronger (`chainBlows`), the points it
added before defense (`chainExtra`) and its peak (`chainPeak`); the
fight bench prints them as a fight's `chain bonus` line. The kill chain
bench lands real swings on a grunt with no stance at each pip, past the
cap, after a hit and after the window, a whirlwind's hit with a pip, and
checks the HUD's label, the momentum pip and the burst of each link, a
real kill's and another player's, and exits with the number of failed
checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/killchain/killchain.qml
```

Spiders, mice and rats scurry over the dungeon's floor (`Balance.critters`,
issue #324), there to make it feel alive and nothing more. A room holds
`critters.perRoom` of them on average and the corridors one per
`critters.perCorridorCells` of their cells, none within
`critters.clearOfSpawn` wu of where the knights come in; each kind has its
size, speed and the distance at which it notices a knight. A knight coming
near startles one, and after `critters.startle` seconds it runs from the
nearest knight, sliding along the walls, until none is within
`critters.forget` wu; resting, it scurries a little now and then. A knight
walking over one squashes it: the squash (`sfx/critter_squash`, a live cue,
a rat's lower and a spider's higher) and a mark in its kind's colour on
the floor for the rest of the level. A critter is drawn only - no body, no
enemy - so it never hurts, never blocks the way, counts for no kill and no
chain link and is no target for the lock-on. In co-op every screen lays
out the same critters from the level's seed and runs them itself: they
flee from and are squashed by the knights that screen shows, and nothing
about them is sent over the network, as nothing in the game depends on
them. Only critters within `critters.awake` wu of a knight move. The
critter bench surveys 8 dungeons' critters, checks another screen lays out
the same, that one out of reach scurries and one near a standing knight
runs, walks the knight at one and checks its squash, sound and mark, the
knight's HP, kills, chain and lock-on, and exits with the number of failed
checks; `-- fps`, with a window, counts the frames drawn with no
critters, the game's and a dungeon full of them while the knight walks
from room to room:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/critters/critters.qml
qml -I build/bin/qml tests/critters/critters.qml -- fps
```

A grunt does not run straight in: from `enemy.circleRange` on it circles
the knight `enemy.circleDist` wu off at `enemy.circleSpeed` for
`enemy.circleTime` seconds, then commits, goes in and lunges; a knight
stepping inside `enemy.lungeRange` times `enemy.circleStrikeIn` meanwhile
is struck at once.

Every enemy attack can be read and answered. An attack runs on the physics
steps: no telegraph - a wind-up, a guardian's counter, a spitter's shot -
lasts less than `enemy.minTelegraph`, and the last `enemy.parryFrames`
steps of a lunge are open to a parry. The wind-up shows when: a thin
ring in the telegraph colour closes from twice the enemy's size onto its
outline and reaches it on the step the parry window opens, then stays
white for the window; a spitter's shot gets the same ring, closing as the
shot leaves, without the white. The ring runs on the physics steps, so a
pause or a hit stop holds it; the `parryRing` group of the table holds
its size, thickness and colour. On the other screens of a session it
follows the host's telegraph and parry window. A grunt or a guardian
winding up its lunge screams like a goblin, fading with the distance from
the knight as the crushing blow's growl does, pitched by its tier
(`scream.tierPitch`, weak to tough) on every screen; a spitter keeps its
spit, and the Hollow Warden has a toll of its own. A hit the shield does not
stop gives the knight `knight.hurtGrace` seconds in which no damage lands; it flickers
white for as long, and a lunge or a shot in it plays no hit. A hit that
lands reads as a hurt: the knight flashes red (`hurt.color`) for
`hurt.flash` seconds before the white flicker, plays its own hurt sound (a
low thud, never the sword's punch), and the HP it lost stays on the HP bar
as a pale chunk that drains away over `hurt.chunkDrain` seconds. It also
throws the knight `knight.knockback` wu back along the blow - a lunge's or
a shot's own direction - fading out over `knight.knockbackDuration`
seconds, so the attacker no longer covers it; a crushing blow through the
held shield throws it too, a blocked, perfectly blocked or dodged blow
does not. A wall stops it, a dash cancels it, and as it runs on the
physics steps a pause or a hit stop holds it. A blow the
shield stops reads as a success, not a smaller hit: the shield flashes
white and bumps out, the knight's screen freezes for a moment with a kick,
the shield sounds its own block - a metal clang, once, `block.pitch`
semitones up - and the attacker recoils off it; the shield is drawn as
riveted steel, edged in the knight's own colour; the `block` group of the table holds each of
these values. A shield raised at most `knight.perfectBlockFrames` steps
before a blow from inside its arc blocks it perfectly: no damage, no
chip, `knight.perfectBlockMana` mana back, and a lunging attacker
staggers for `knight.perfectBlockStagger` seconds. It counts only if the
shield was down at least `knight.perfectBlockRearm` steps before it rose,
so mashing the right button does not keep the window open; the held
shield still blocks with the chip. A perfect block flashes the shield
longer and the knight pale blue, sparks fly around a ring on every
screen, and the knight's own screen freezes, flashes and pulses; the
`perfectBlock` group of the table holds these values, its clang
`perfectBlock.pitch` semitones up. In co-op the
knight's screen judges the blow and staggers the host's enemy. Mana pays
for what the knight does: the raised shield drains `knight.blockDrain`
per second, a blow it stops - a lunge or a shot - costs `knight.blockMana`
(less with the smith's reinforced shield), a dash `knight.dashMana` and a
whirlwind `knight.whirlMana` with its dash. At 0 the shield drops and
cannot be raised until a parry gives `knight.parryMana` back, the
campfire refills it at `campfire.manaPerSecond`, or the knight rests:
with the shield down and nothing spent for `knight.manaRegenDelay`
seconds, mana comes back at `knight.manaRegen` per second, on the physics
clock. Without the mana a dash does not start and a full charge swings
heavy instead of whirling; every move refused for lack of mana - the
shield, the dash, the whirlwind - shows `knight.noManaWord` over the
knight, clicks empty and flashes the mana bar. Below `shieldBreak.lowShare` of the mana the raised
shield thins and blinks `shieldBreak.blink` times a second; at 0 it breaks
into grey shards with a crack, on every screen (`acted("shieldBreak")`),
and the mana bar flashes red. A right-click with no mana answers with
the refusal above. The hurt flash, the HP chunk, the blink,
the shards and the mana bar's flash count physics steps like the grace: a
pause, a single step or the hit stop holds them. The words PARRY and
PERFECT show over the
struck enemy in normal play; damage numbers only with the dojo's
Mechanics debug on.
The left button swings when it is let go of before `knight.chargeStart`, so
a click plays as it always did. Held longer, the knight charges a heavy
swing: it moves at `knight.chargeSpeed` of its speed, and its sword, held
out the way it faces, turns gold with a shine running from hilt to tip. At
`knight.chargeTime` the charge is full - a ring flashes out with a high
tick, the shine runs faster and a glow breathes round the blade. Let go of then, it swings a wide heavy
blow: `knight.heavySwing` times atk, within `knight.heavyArc` and
`knight.heavyRange` times the swing's reach. It goes through a guardian's
shield, which staggers, and knocks enemies back `knight.heavyKnockback`
times as far. Let go of before it is full, it is a normal swing; full, the
charge is kept for as long as the button is held. Once the heavy blow's
arc has faded, the knight recovers `knight.heavyRecovery` seconds before
it swings again; a heavy blow that hit no enemy leaves it open that long,
no shield and no dash, and a held right button raises the shield once it
is over. A heavy blow that parries takes the recovery away, as a parry
does a swing's cooldown. A hit taken while charging, a raised
shield or a dash cancels it, and its release swings nothing; behind the
shield or in a dash the button swings at once, as it always did. The
charge counts the physics steps (Clayground's `InputAction` on the
physics world), so a pause or a hit stop holds it. The `heavy` group of the
table holds its glow, ring, sounds and hit feedback (`impact("heavyHit")`).
A full charge keeps until the button is let go; the charging sword is the
swing's sword held out the way the knight faces, a shine running along it.
With `knight.heavyArc` at 180 the heavy blow spins all round the knight.

Target lock: F or the middle button locks the knight on the standing
enemy within `lockReach` (Game.qml) nearest the way the mouse points - the
one it would pick shows four faint arcs. Locked, the knight faces it,
four arcs with arrowheads close in and out round it, the screen's edge
darkens, and the keys turn with it: W and S walk towards it and away, A
and D circle it. F again, the enemy falling or `lockBreak` wu away lets
go. The lock is focus (issue #367, `focus`): locked on a room's lead the
knight walks at most `focus.walk` wu a second whatever its boots, its
shield up and its charge each at the lower of that and their speed
without the lock; its swing, shield, charge and dash keep their timing,
and the dash or letting go is the way out at full speed; locked on the
Hollow Warden the same (issue #368). For every lock, on any
enemy, the knight circles its target at most `focus.circle` degrees a
second: the share of its walk across the line to the target is cut to
that, the share along it stays, so close in it moves slower sideways and
far out nothing changes. The fight room's enemies are `fightRoomRoster` (Game.qml), the table's
`spawn.fightRoom` unless a dojo eval sets another.
The other screens of a session see the charge in the state's `s` (4
charging, 5 full) and the heavy swing as `acted("heavy")`.
A full charge let go right around a dash's start - at most
`knight.whirlWindow` physics steps before or after it - spins the knight
forward as a whirlwind instead: the dash goes on for `knight.whirlDuration`
seconds at `knight.whirlSpeed`, no damage taken, the glowing blade turning
round the knight, the knight shouting (`whirl.shoutPitch`,
`whirl.shoutVolume`), and every standing enemy within `knight.whirlReach` of
it is hit once, `knight.whirlSwing` times atk, through a guardian's
shield. A heavy swing just let go of turns into the whirlwind, and an
enemy it hit already is not hit again. Outside the window a full charge
swings heavy and a dash still cancels the charge. The window counts
physics steps, so a pause or a hit stop holds it. The `whirl` group of the
table holds its look, sound and feedback (`impact("whirlwind")` as it
starts, `impact("heavyHit")` on each enemy it hits); the other screens see
it as `acted("whirlwind")`.
Tough grunts and guardians now and then wind up a crushing blow instead
of a lunge, at `enemy.crushChance` of their attacks: the wind-up takes
`enemy.crushWindUp` seconds instead of `enemy.windUp`, the enemy glows
white-hot, its ring is thicker and doubled, and it growls low. A held
shield breaks against it: `enemy.crushMana` mana gone, the shield down for
`enemy.crushLockout` seconds - held, the right button raises it again
after that - and `enemy.crushShare` of the damage lands, a hurt with its
grace. A perfect block takes it whole and staggers the enemy for the full
`enemy.stagger`; a dash dodges it. It cannot be parried: its lunge opens
no parry window and its ring never turns white. The roll comes from the
run's seed and the level, so a seed plays the same fight. Its AI state is
`"crush"`, replicated as any other, so every screen of a session shows the
wind-up; the blow carries `crush` to the knight's screen, which judges it.
The `crush` group of the table holds its look, its growl and its hit
feedback (`impact("crushBlow")`).
A room's lead, its tough enemy, has a stance (issue #271, the table's
`lead` group): it takes no knockback, no hit, shove or shield dash
staggers it, and it keeps winding up under hits. Its HP is the tough tier's
(`enemy.tierHp`), many times a normal enemy's, times its type's
`enemy.<type>.leadHp`: a grunt lead has a third more, a guardian lead a
tenth more, a spitter or slinger lead all of it (issue #364).

Every good answer to a lead does damage (issue #364). What a blow does
depends on the moment it lands in:

- **Into its guard** - while the lead stands, walks, winds up or strikes -
  a blow does `lead.guard` (40 %) of its damage and wears `lead.wear` off
  its stance, a charged swing `lead.heavyWear`.
- **In a rest of its string or in its retreat** a blow lands whole, a
  charged swing too. It wears the stance as well, but opens nothing: a
  charged swing there no longer opens a lead, as it did before.
- **In an opening** a blow does `lead.openingDamage` (2 times) its
  damage, more than at any other moment.

The stance also answers the lead's own strikes - a lunge, a shot or a
metal ball. One that a held shield stops wears `lead.blockWear` off it,
and one that hits the knight steadies it, `lead.steady` of it back at
once. About six blows into the guard or blocked strikes, in any mix,
break the stance into an opening. Mashing through the strings gets hit,
and every hit steadies the lead, so mashing seldom opens it. With
nothing worn for `lead.regenDelay` seconds the stance comes back. A
parry, a perfect block, a shot or a metal ball sent back, or a stance
worn to 0 breaks it: an opening, a stagger of `lead.openingTime`
seconds. The blow that opens it lands whole, the blow that wears it to
0 at its own share, and after the opening the stance is full again. The
number over the lead shows what landed, on every screen. The fight
bench's person pilot fells a grunt or guardian lead in three to five
exchanges at the Standard duel pace, an exchange being one string of
the lead's and the knight's answers to it.

A swing right after a block is a riposte (issue #365, `lead.riposte`).
When the knight's held shield stops a lead's strike - a lunge, a shot or
a metal ball, not a perfect block, not a crushing blow that breaks the
shield - a plain swing begun within `lead.riposte.frames` physics steps
times the duel pace (30 steps, half a second, at Standard; 23 at Swift,
36 at Deliberate) lands on that lead whole, whatever its stance and past
a guardian's shield, and in an opening at the opening's share. It wears
the stance as any blow does. It gives back what that block cost: the
mana the strike took off the shield and the shield's upkeep since the
shield rose or since the riposte before, at most `lead.riposte.upkeepBeats`
of the lead's beats of it, so a knight that holds its shield through a
string and ripostes every blow ends the string with the mana it began
with. One stopped strike gives one riposte; a charged swing is never
one, and a swing that parries is a parry. The riposte shows the word
`lead.riposte.word` and its number in its own colour over the lead and
rings the shield's clang (`sfx/shield_clang`) `lead.riposte.pitch`
semitones up; in a session the other screens hear it too, and the
host's lead takes it whole. A perfect block still pays more: it opens
the lead, takes no HP and gives mana back where a held block with its
riposte comes out even. The Hollow Warden gives one as any lead (issue
#368); weak and normal enemies give none. The riposte bench blocks a grunt lead's lunge and
swings after it - on the window's last step, a step later, twice, a
charged swing, behind the shield -, a guardian lead's too, compares a
perfect block, holds the shield through every string of a grunt and a
guardian lead at each pace and ripostes every blow, and checks the
number on another screen, a blow stopped on a joiner's screen, a
spitter lead's shot and a slinger lead's ball stopped by the shield, a
normal grunt and the Warden's riposte:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/riposte/riposte.qml
```

A lead watches until its room's other enemies are down (issue #366,
`lead.watch`), so the fast fight and the slow duel do not run at once. A
lead that spots the knight while another enemy of its room still stands -
one the dungeon or the fight room put there, not a creature out of a
spawn hole - stands back and watches (`aiState` `watch`): it neither
comes for the knight nor strikes, a ranged lead holds its fire, it faces
the knight and backs away at its patrol speed from one within
`lead.watch.keep` wu. The music counts it as after no knight. When the
last of them falls it steps forward with its growl and the song moves to
its duel part. A blow that lands on it - a shot or a metal ball a shield
sent back among them - wakes it at once, the others still standing;
nothing else does, no stun, no shove, no knight close by or charging.
Once woken it watches no more. As it steps forward, its fodder down or
woken by a blow, every knight within `lockBreak` wu of it that is locked
on nothing locks on it, each on its own screen (issue #367); the lock's
key lets go as ever. A lead alone in its room goes for the
knight at once as before, and the Hollow Warden never watches, not even
with its adds standing in its phase 2. In a session the host decides,
and every screen shows the watch and the entrance from the replicated
`aiState`. The watch bench plays the `watchduel` room - a grunt lead and
fodder - and checks the watch, a spitter and a slinger lead holding their
fire, the entrance with its growl and the duel song, a blow and a shot
sent back waking it and a stun, a shove, a held charge and a missed swing
not, a lead alone, a spawn hole's creature, the Warden in its phase 2,
and a host's watching lead on a joiner's screen:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/watch/watch.qml
```

The lock-on bench measures the focus (issue #367) in the `duel` room, the
lead halted, single-stepping the world: locked on the lead with F the
knight walks `focus.walk` wu a second, also with the smith's last boots,
with its shield up no faster than without the lock and charging at the
lower of `focus.walk` and its charge speed; its swing, charge, shield and
dash take as many steps locked as not; F again gives the full walk back
from the next step on; 2 wu off the lead D circles it at `focus.circle`
degrees a second, 8 wu off it walks `focus.walk`; the middle button locks
and lets go, a pad's L2 locks, its stick circles as D does and L2 lets
go. Locked on a weak grunt the knight keeps its full walk and its
circling is capped the same, far out unchanged. In the `watchduel` room a
knight locked on nothing locks on the lead as it steps forward and F lets
go, a blow waking a watching lead locks on it too, one locked on a spawn
hole's creature stays on it, one beyond
`lockBreak` does not lock. At the Swift duel pace a guardian lead turns
its shield slower than `focus.circle`, and the knight, D held and W
whenever it drifts past 2.1 wu, walks round it. Locked on the Warden the
knight walks `focus.walk` and 2 wu off it circles at `focus.circle`.
Every measure places the knight, presses
its key and steps in one go, so no wall-clock wait lies in it. The watch bench checks that in a session both knights lock on the
host's lead as it steps forward:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/lockon/lockon.qml
```

The Hollow Warden has the same stance and shares as any lead (issue
#368; until then it took a tenth of a blow outside an opening and its
stance had its own wear). A swing parries a lead only when it
began in the parry window (`lead.parryStart` steps before it lands): a
swing under way that the lunge runs into is a blow like any other. Nor
does a swing begun less than `lead.parryRest` steps after the knight's
swing before it parry a lead, or a charged swing (issue #288): mashing
and the held charge open no lead, a deliberate swing does. The
stance shows as a bar under the lead, an opening as a flash, a ring, the
word `lead.word` and the stagger. In a session the host's lead keeps the
stance: `lead`, `stance` and `opening` are replicated, the knight's own
screen judges whether its blow opens the lead, and the host opens it; a
blocked or landed strike on a joiner's knight is told to the host, which
wears or steadies the stance. The shares bench swings at a grunt lead
held in each moment - into its guard, in a rest, in its retreat, in an
opening, a plain and a charged swing - and checks the HP it lost, the
number shown and the wear, that six blows or six blocked strikes break the
stance, that a blocked lunge wears it and a landed one steadies it, a
spitter's shot and a slinger's ball the same, the bolt's shares and a
shot sent back, the number on another screen, a normal grunt's whole
blow, and the Warden's shares:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/shares/shares.qml
```

A duel sounds and looks like one (issue #273, the table's `duel` group):
a lead growls as it spots the knight (`sfx/lead_growl`) - one that
watched its room's other enemies fight as it steps forward (issue #366)
-, and while one
within `music.reach` is after the knight the dungeon song plays its duel
part, its flow part again once the lead has fallen. Every parry or perfect
block in the duel and every opening of a lead within reach plays the
song's sting, one in `duel.stingGap` seconds. A target lock (F) on a lead
closes the view in to `duel.zoom` times its size round the knight, the HUD
as it was. An opening plays a slow motion: the physics at
`duel.slowScale` for `duel.slowTime` seconds of the physics clock, so a
bench that steps the world sees it last the same steps on every run
(Clayground's `slowMotion()`, clayground#506). In a session the slow
motion is the picture's, as the hit stop is, so the host's simulation
never slows for the others; every screen
follows its own knight's duel from the replicated `lead` and `aiState`,
growls and stings for the openings near it.
A perfect block sends a spitter's shot back too (issue #283, the table's
`projectile` group): from the shield back along its line at
`projectile.backSpeed`, its lifetime starting over. On its way back it
hurts no knight, and the first enemy it meets takes `projectile.backDamage`
times the swing (`atk`) of the knight that sent it back, with the knight's
hit sound; a lead it hits opens (cause `shot`), the blow landing whole, so
a perfect block answers a lead that shoots. A plain block still ends the
shot. In a session the knight's own screen sends the shot back and
reports where and which way; every other screen sends its shot of that id
back from there, and the knight's screen judges the enemy it hits.
The answer bench single-steps the paused fight room, counts each of these
in steps and exits with the number of failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/answer/answer.qml
```

The slinger (issue #322, the table's `ball` group and `enemy.slinger`) is
the fourth kind of lead, from depth 1 on: a block of grey iron with rounded
corners, a visor's slit for its one cold eye and a muzzle below it, where
every other enemy is round. It keeps its distance as the spitter does and
slings a metal ball instead of a shot: a dark iron ball, `ball.size` wu
across, at `ball.speed`, in strings of its own (`lead.strings.slinger`,
one ball and then two beats of rest while it bounces about), its stance
and openings a lead's. A ball bounces off the walls and a shut door,
mirrored off the grid's cells, so its path is the same at any frame rate;
after `ball.bounces` (4) bounces it falls at the next wall it meets, lies
`ball.restTime` seconds and is gone, and `ball.lifetime` seconds after it
left it falls where it is. A ball no shield has touched passes the
enemies and hurts the knight it meets for the slinger's `atk`, and falls
there; a dash goes through it. Any raised shield facing it bounces it,
for the shield's mana as a blocked shot: a plain block off the shield like
a mirror, at least `ball.glance` (35) degrees off the line it came along,
so it never goes straight back; a perfect block along the way the knight
faces at `ball.backSpeed`, which is how a knight aims it. A shield's ball
glows pale, hurts no knight, and the first enemy it meets takes
`ball.backDamage` times the swing of the knight whose shield sent it, and
it falls there; a lead it hits opens (cause `ball`), the blow landing
whole. So a room with a slinger plays a little like Pong: the shield is
the paddle. The ball's shot, its bounce and, lower, its fall are the cues
`sfx/ball_shot` and `sfx/ball_bounce`. In a session the host's slinger
slings on every screen and every screen bounces the ball off the walls
itself; the knight's own screen judges a hit or a shield's bounce and
tells the others where the ball fell, or where it was turned and which
way, and the screen whose knight turned it judges the enemy it hits. The
fight record counts `ballsBack`, `ballsAimed` and `ballBackHits`. The
ball bench checks its look beside the spitter's, its bounces against the
mirror path, its fall, the knight it hurts, the dash, both shields and the
lead a shield's ball opens, and in a session the same bounces and the
same turn on both screens, the host's lead opened once, and a ball of the
host's lead's that the joiner's shield bounces wearing its stance on the
host, one that hits the joiner's knight steadying it (issue #364):

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/ball/ball.qml
```

A lead attacks in strings (issue #272), in the arrow slits' beat notation:
`lead.strings` holds each lead type's - the slinger's among them -, 1 a strike, 2 a feint, 0 a rest,
`lead.beat` seconds a beat, and the parry ring closes once per beat. A
feint's wind-up holds `lead.feintHold` longer, its ring standing at
`lead.feintRing`, then strikes; a rest is a recovery, its guard down: a
blow in it lands whole (issue #364). A knight within `lead.reach` holding a charge is struck first,
`enemy.minTelegraph` after it is seen, and the hit cancels the charge -
but not in a rest, which stands its beat (issue #363). `stringName` and
`feintHold` are replicated. The strings bench steps every string of every
lead type and finds the parry window on every beat:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/strings/strings.qml
```

A lead ends each string with a retreat (issue #363, `lead.retreat`), the
knight's turn: aiState `retreat`, one beat of its pace long (`lead.beat`
times the duel pace, 1.16 s at Standard). It steps back `lead.retreat.back`
wu the way its last blow came over the first `lead.retreat.step` of the
beat, then stands with its guard down: it strikes nobody - no string, no
blow at a charging knight, no counter -, a guardian's shield stops
nothing, and a blow landed in it lands whole, a charged swing too, and
opens nothing (issue #364). A full charge
(`knight.chargeTime`, 0.6 s) begun as the retreat starts is let go inside
it at every pace. It looks and sounds like no other state of a lead, on
every screen, from the replicated aiState: the body dims to
`lead.retreat.color`, the eyes close to a slit and dim, the ring round a
lead is gone, a guardian's shield hangs low and faint, the body sags; and
it sighs, the lead's growl `lead.retreat.pitch` semitones up. Outside a
rest and the retreat a lead still strikes a charging knight first. The
Hollow Warden retreats as any lead (issue #368), for one beat of its own:
its rim dims to `lead.retreat.color` and its stone darkens, and it lets
its rests stand their beat too. The retreat bench
plays every lead type's string at each duel pace in the paused fight room
and checks the retreat's length, its step back, that it strikes nobody,
that a held charge outlasts it and a charge begun with it lands in it,
whole,
the guardian's guard, the look and the sound against every other state
of a lead, and the Warden's retreat and rest:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/retreat/retreat.qml
```

A room's lead fights at the duel pace (issue #361, the table's `pace`
group): it plays its side of a duel more slowly than the rest of the
table gives it, by one factor. The game plays at Standard, factor 1.65;
the other steps are Swift, 1.3, and Deliberate, 2. A lead's beat
(`lead.beat`), its count-in, every wind-up of its - a strike's, a
crushing blow's, a shot's, a guardian's counter, the blow it strikes a
charging knight with -, a feint's hold, its recovery and its retreat
after a string (issue #363) last that many times as long: at Standard a melee lead's blows come 1.16 s apart where
they came 0.7 s apart. It walks, kites and steps back in its wind-up
that many times slower: a melee lead walks 2.4 wu/s at Standard and 2.0
at Deliberate, slower than the knight behind its shield (3.0), so the
knight can back away from it; at Swift it walks 3.1. A guardian lead
turns its shield at `enemy.shieldTurnSpeed` divided by the factor, 73
degrees a second at Standard. Against a lead the knight's windows widen
by the same factor, rounded to physics steps: the parry window
(`enemy.parryFrames`, `lead.parryStart`) is 15 steps at Standard where
it is 9, the perfect block (`knight.perfectBlockFrames`) 13 where it is
8. The lunge itself, the knight's own swing, shield, charge and dash,
and every weak and normal enemy keep their timing. The Hollow Warden
plays at the pace too (issue #368): its own beat (`boss.beat`) and
count-in (`boss.countIn`) the factor times as long, then divided by its
tempo, its walk divided by the factor and the knight's windows widened.
The
game's `duelPace` names the step and `duelPaceFactor` is its factor; in
a session a lead's blow, shot or ball carries its windows to the knight's
screen, which judges it at the host's pace. The pace bench plays each
step in the paused fight room and checks a lead's timings, speeds and
windows against the factor, and that the weak and normal enemies, the
knight keep theirs and the Warden plays at it:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/pace/pace.qml
```

The Esc menu's *Duel pace* row, under *Sound*, chooses the step (issue
#362): A and D, the arrows, a click on the row's arrows or the pad's stick
left and right turn it a step quicker or slower, from Swift to
Deliberate and no further, as a volume row turns. The choice is kept with
the record (`KeyValueStore` "ShapesAndStone", key `duelPace`) at once and
survives a restart and, in the browser, a reload. In a session the
host's pace is the party's (the session property `duelPace`): every
screen plays it, and a joiner's row shows it without arrows, under "The
host sets the duel pace"; the joiner's own choice stays kept and is the
one it plays alone again. Only the game's window keeps the pace
(`keepsDuelPace`, set in `src/Main.qml`): a bench that builds the game,
the fight bench and the dojo play at Standard whatever is stored, unless
they set `duelPace` themselves, and leave the stored pace as it was; the
dojo's row still turns the pace until the next reload. The fight bench's
pacing check says that every fight it played was at Standard. The duel
pace bench turns the row with the keys, the mouse and a pad in the duel
room in a record store of its own and reads the lead's beat at each
step, starts a new game on that store, checks that a game not keeping
the pace plays at Standard with another stored, and plays a host and a
joiner joined over LAN in one process; it exits with the number of
failed checks:

```
QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/duelpace/duelpace.qml
```

The browser pace bench loads the browser game (`packaging/web-bundle.py`)
in a fresh headless Chromium, turns the row to Deliberate through the
menu, reloads the page once the store has written it and checks that the
game starts at Deliberate; it needs Playwright, as the browser pad bench
does, and exits with the number of failed checks:

```
python3 tests/browserpace/browserpace.py build/web
```

Every third dungeon ends in a boss room (issue #274, the table's `boss`
group): at depth 2, 5, 8 and so on the dungeon's last room, the one the
exit stairs' shaft leaves from, holds the Hollow Warden alone - no other
enemy, feature, trap, wooden door or secret room in it. An iron gate
(`BossGate.qml`) stands in every way into the room and one in the shaft.
The ways in stand open until every knight still standing is in the room -
until then the Warden sleeps, and a blow glances off it -; then they shut, the Warden wakes, its name shows as a banner and its HP
as a bar under the screen. The shaft's gate opens only when it falls, the
ways in with it; a fall in the room ends the run as anywhere else. The
Warden is a large hollow stone hexagon, `boss.size` wu a side, and a
room's lead (`Enemy` type `warden`), counted among the rooms with a lead
(`spawn.leadShare`), and in the dungeon's plan the witch reads: its
stance, its openings and three
strings of its own (`lead.strings.warden`) on a beat of `boss.beat`
seconds, each begun with a wind-up of `boss.countIn` seconds where a
room's other leads wind up for `enemy.windUp` (issue #330): a person who
sees it a quarter of a second late and swings once more still has the
rest (`lead.parryRest`) before the parry. It sounds like none of the small ones (issue #287): its wind-up
and its strike - the lunge setting off, which every screen sees - play
its own toll, `sfx/warden_toll`, a hollow stone toll on A1, the wind-up a
fifth up on E (`boss.toll.windUp`), the strike on A (`boss.toll.strike`),
at `boss.toll.volume` and fading with the distance as the scream does.
Each appearance is stronger: `boss.hp` times `1 + n *
boss.hpGrow` HP for its n-th, with `depth.hp` and `party.hpPerKnight` on
that as any enemy - `depth.hp` counted only up to `boss.depthUpTo`, since
the smith's sword stops growing at depth 5 (issue #289) -, and a tempo of
`1 + n * boss.tempoGrow` that its beats are divided by: 2800 HP at tempo 1
at depth 2, 3780 at 1.025 at depth 5, 3960 at 1.05 at depth 8. At `boss.phaseAt` of its HP its phase 2 begins: its core
glows, `boss.adds` weak grunts come out of the floor round it and as many
more at `boss.waveAt`, it plays `boss.phase2Tempo` times faster - beats,
feint holds and count-ins -, the room's light turns to `boss.light` and its
song to part two, and every `zone.every` seconds a floor zone
(`BossZone.qml`) opens under each knight in the room: a ring of the slits'
colour closes on it over `zone.warn` seconds, then the floor hurts a knight
still standing on it, shield or not. Beaten, it drops `boss.gold` gold in
`boss.drops` piles, a victory banner shows and every knight is healed to
full HP and mana, a fallen one rises. `BossFight.qml` runs the fight: alone
the game owns it, in a session the host - it wakes the Warden, calls the
adds and opens the zones and the gates - and keeps it as the session
property `boss`, so every screen shuts and opens its gates, shows the
banners and draws the zones; each screen judges the zones under its own
knight and heals its own knight. The Warden's `phase` and `dormant` are
replicated with the rest of an enemy.

It was a knight once, and it tells it (issue #323): at its n-th appearance
it says `boss.lines[n].gates` as its gates shut and `boss.lines[n].fall`
as it falls - the last pair at its fourth appearance and every one after -,
each a voiced line, the cue `voice/warden/<id>`, at `boss.lineVolume`, its
words shown as a subtitle above the HP bar for `boss.lineShow` seconds.
Read in order the lines tell its story: *None who come this deep go home.*
/ *This stone... remembers a sword.* / *I came down too, once. Like you.* /
*The stone took me, as it took them.* / *I was sworn to bring them home.* /
*I was a knight... once. Free them.*, and after that *Still the stone holds
me. Strike true.* / *Climb, knight. Climb for us both.* A line goes with
its stage on every screen - the gates' on the step they shut, the Warden
awake on that same step -, so it holds nothing up, and in co-op every
screen hears the same line. Its stone shows a crack for every defeat
before, n of them up to `boss.cracks`, the core's ember in each; the host
spawns the Warden with its `cracks`, so every screen draws the same. The boss bench builds the dungeons of
depths 0 to 8 and checks the boss rooms at exactly 2, 5 and 8, each the
room of the exit's shaft, and the Warden's HP and tempo per appearance;
and its cracks per appearance;
then in the one at depth 2 it steps the knight into the room and checks
the gates, the wake, the Warden's line played and shown on the step the
room shuts with the Warden awake on it, the banner, the bar, the song's
parts, its own count-in in either phase (issue #330), phase 2 with
its adds, tempo, light and core, a zone that hurts through a shield and one
stepped out of, the second wave, and the fall with its line, its gold, its
open gates, its victory banner and the heal. Last it checks the lines:
every appearance's own up to the third, the last pair after, their words
the voice script's, each a voice cue with an open verdict, none over eight
words or `boss.lineShow` seconds, and it prints the story in order:

```
QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen qml -I build/bin/qml tests/boss/boss.qml
```

The dojo's `boss` scenario is the fight room with the Warden alone, its
adds and zones in its phase 2, and `bossroom` the dungeon at the first boss
depth at or past the danger given, the knight in the corridor at the
Warden's door; an edit of the table's `boss` group changes the next fight
after a reload. The boss capture renders one frame of the fight with
Clayground's `clayrender` - `shot` `"banner"`, `"phase1"`, `"phase2"` or
`"victory"`, at the boss depth `depth` (2 when left out; 5, 8 and 11 show
the Warden cracked by one, two and three defeats) - with the copied
shaders; it logs what the frame shows as `[Capture] {...}`:

```
clayrender tests/boss/Capture.qml --out boss.png --size 1100x700 --set 'shot="phase2"' --set 'depth=5' --wait-for 'ready' --settle
```

The boss party bench checks it over the network: a host and a joiner go
down to depth 2 (`--depth` another boss depth); both build the boss room
with the same gates and show the same Warden asleep, its HP the table's
for two knights and its cracks alike; with one knight in
the room it stays open on both screens, with both in it shuts on both and
the Warden wakes, and both hear and show its same line; struck to its
phase 2 it shows on both with the same
adds by id, the light turned and the host's zones; when it falls every
gate opens on both, both show the victory banner and its same last line,
and each heals its knight. It needs the live loader and exits with the
number of failed checks:

```
python3 tests/bossparty/run_bossparty.py --mode local [--depth 5]
```

The ring bench steps a grunt's wind-up in the paused fight room and saves
it as `ring-0.png`, `ring-50.png` and `ring-100.png` (the parry window
opening), then the tough guardian's crushing wind-up half way as
`crush-50.png`; like the knight bench it needs a window and the copied
shaders:

```
qml -I build/bin/qml tests/ring/ring.qml -- <out dir>
```

The game keeps a record of each fight (`fightRecord` in `src/Game.qml`):
damage dealt and taken, parries, attacks the shield stopped and those it
stopped perfectly (`perfectBlocks`, also counted in `blocks`), crushing
blows that broke the held shield (`crushed`), whirlwinds that hit an
enemy (`whirlwinds`) and the enemies they hit (`whirlHits`), kills, falls
and the simulated seconds until no enemy stands. The fight bench plays the
`fight` scenario with a scripted knight, stepping the paused game through
the dojo's inspector, and prints the record as JSON; the same seed gives the
same numbers on every run, so a tuning change shows in them. It needs
Clayground's live loader, which the build makes when asked:

```
cmake -S . -B build -DCLAYGROUND_WITH_TOOLS=ON
cmake --build build --target clayliveloader
python3 tests/fightbench/run_fightbench.py [--seed 424242] [--answer mix|block|parry|perfect|heavy|whirlwind|stun|bolt|charge|masher|skilled|person|shield] [--special whirlwind|stun|bolt] [--room mixed|flow|duel|guardianduel|spitterduel|ballduel|watchduel|boss] [--depth 0 | --danger 0.0] [--json out.json]
```

`--answer` is how the scripted knight meets a grunt's or a guardian's
attack: `mix` (the default) parries or blocks as the seed rolls, `block`
always blocks, `parry` always parries, `perfect` keeps the shield down
until a lunge is 4 steps from landing and raises it then, a perfect
block, and until a shot is 0.9 wu off, which a perfect block sends back
(the report counts them as `shotsBack`, the ones that hit an enemy as
`shotBackHits`), `heavy` meets attacks as `mix` does but holds the left button at a
guardian instead of shield-dashing it and lets the full charge go once the
guardian is in reach (the report counts them as `heavySwings` and
`guardBreaks`), `whirlwind` meets attacks as `mix` does but charges a step
back from the nearest enemy and, full, lets go and dashes at it, by turns
just before and just after the dash's start (the report counts the
whirlwinds that landed as `whirlwinds`, their hits as `whirlHits` and the
ones begun as `whirlsStarted`), `stun` meets attacks as `mix` does with the
stun for its special and stuns whenever a weak or normal enemy not frozen
stands in its reach, and when a lead winds up in it 3 s or more after its
last stun (the report counts them as `stuns`, `stunFrozen` and
`stunInterrupted`, and gives each enemy its stuns and the spans it stood
frozen), `bolt` plays as `masher` does with the bolt for its special and
the knight's own mana, letting a bolt loose at the nearest enemy whenever
it is out of the sword's reach and within 0.9 of the bolt's and the mana
is there (the report counts them as `bolts` and `boltHits` and gives each
bolt's end in `boltEnds`). A crushing blow is met by the same plan, so a parry finds
no window; the report counts the crushing wind-ups as `crushBlows`.
`--danger` puts the fight room at a
danger, a depth plus a position in its range (`2.5`), and `--depth d` at
the bottom of depth d's: the lineup stays the table's, the enemies hit as
hard as there, and the same seed and danger give the same numbers. It
exits 0 once the room is cleared or the knight has fallen. A fight takes
about ten seconds of wall clock.

The fight bench also measures a fight's pace (issue #267): whether a room
flows - weak and normal enemies falling to a stroke or two, kill after
kill - or is a duel that a button-masher loses and a reader of its rhythm
wins. `--room flow` fills the fight room with fodder only, `--room duel`
with a room's lead alone, a tough grunt, `--room guardianduel` with a
guardian lead alone (issue #288, `Balance.pacing`), `--room spitterduel`
with a spitter lead alone, the third kind of lead (issue #315), `--room
ballduel` with a slinger lead alone, the fourth (issue #322), `--room
watchduel` with a grunt lead and fodder in front of it, which it watches
fight first (issue #366), and in each the
knight has the sword level it usually has at that depth (`--sword` sets
another). `--boots N`, in a single fight and with `--pacing`, gives the
knight the swift boots of level N (`Balance.shop.bootsSpeed`, issue #325);
each fight's line then names the level and the walking speed. Four more answers are the pacing pilots: `charge` holds a full
charge and lets go at the nearest enemy, `masher` clicks, `skilled`
parries, perfect-blocks - crushing blows and shots, which it sends back -
and strikes in openings, and `person` plays like a person (below). Both
meet a metal ball as a shot, facing it so the perfect block aims it at
the lead, as near the lead's way as the shield's arc still meets the
ball; each fight reports the balls slung, their wall bounces, the ones the
shield bounced and aimed and the ones that hit. A fifth, `shield`, is the
shield-and-riposte pilot (issue #366): it holds the shield through a
lead's string, raised as an enemy near it winds up, ripostes every blow
the shield stopped, steps out of a crushing blow's reach instead of
blocking it - a crushing blow breaks a held shield -, and never times a
perfect block or a parry; it leaves a watching lead alone and fights the
fodder first.
`--pacing` plays the
rooms at depths 0, 2 and 4 (`Balance.pacing.depths`) with all four
pilots, four loaders at a time:

```
python3 tests/fightbench/run_fightbench.py --pacing [--check] [--rooms flow duel guardianduel spitterduel ballduel watchduel boss] [--depths 0 2 4] [--answers charge masher skilled person] [--specials whirlwind stun bolt] [--boots N] [--jobs 4] [--json pacing.json]
```

It prints each fight: per enemy its hits to kill and its time to kill,
from the first blow that landed and from the moment it engaged; the gaps
between kills, the kill chains and the longest one's links, the death
sound's pitch kill by kill, the time engaged, the damage taken, the
openings (an enemy staggered by a parry, a perfect block or a broken
guard; a lead's by what broke its stance: `parry`, `perfect`, `heavy`,
`worn` or `shot`), the charges a hit cancelled, the shots a perfect block
sent back and the ones of them that hit an enemy; for a lead its exchanges
- strings in which it wound up a blow - and the HP it lost by the moment
the blow landed in: its guard, a rest, its retreat or an opening (issue
#364); and what a player would have heard. `--check` adds one PASS
or FAIL line per band of `Balance.pacing` and exits 1 when one fails:
in the flow room each enemy dies to as many hits as `flowHits` gives the
pilot and no two kills lie more than `flowGap` seconds apart; in either
duel `masher` takes at least `mashSlow` times as long to kill the lead as
`skilled` and the person do, or falls (issue #364), hits
cancel at least `duelCancelled` of `charge`'s charges (#272) - `charge`
is held to no time, since a full charge let go in a lead's rest or
retreat is an answer to its string (issue #363) -, and
`skilled` kills the lead within `duelSkilled` and takes less damage than
both; the person fells the lead in `personExchanges` exchanges and
stands (issue #364); every duel band at the Standard duel pace (issue
#361). The kill chain's lines (issue #270) read the flow fights' sound
logs: the death sound climbs a step of the dungeon song's scale over a
4-kill chain in one of them and falls back after a break in one, and each
fight's counted chains are the ones its death sounds tell. How a duel
sounds is checked too (issue #273): in the flow room the song's state
stays its flow part; in the duel, for every pilot, it is the duel part
from the lead's engagement to its fall, the lead growls once as it
engages and every opening has its sting. The report's `duel part` line
gives the spans of the physics clock the state asks for the duel part,
the spans the song played it (on the audio output's clock: the song moves
on its next bar of real time, and the bench runs faster than that) and the
growls and stings heard. Since the lead's stance (#271) every band
passes, and the CI job `slow-benches` fails on a red one. Its report is
kept as the run's `pacing` artifact.

Unless `--answers` is given, a pacing run also plays `stun` in the flow
room and in the duel at its first depth (issue #318); no band of
`Balance.pacing` judges them, `--check` tests the stun on them. In the flow
fight the knight stuns and freezes enemies, each span an enemy stands
frozen lasts `Balance.stun.freeze` from the stun that froze it last, within
two physics steps, the enemy does not move in it and thaws into the chase,
never into a blow, and a stun does nothing to a weak or normal enemy but
freeze it. In the duel the stun ends the lead's wind-ups, each time from a
wind-up into the chase, the lead is not opened by it, its stance stays as
it was, no opening comes on a stun's step, and the lead never freezes.

It also plays `bolt` in the flow room at its first depth and in the
spitter duel at each depth, and shoots three bolts by hand in the flow
room (issue #319); `--check` tests the bolt. By hand, a bolt at an enemy
5 wu off, out of the sword's reach, deals `Balance.bolt.damage` times atk
less its defense; one with nothing in line flies `Balance.bolt.reach` and
ends, an enemy just past it unhurt; one shot at the room's wall 5 wu off
stops there. In the fights each hit deals the damage the table allows - a
lead's share of it by the moment it lands in, a guardian's shield's share
from its front -, some from out of the sword's reach, no bolt flies past
its reach, and a bolt that ends at a wall ends at the room's wall, none
outside it. In the spitter duel, the one place a knight could stand back
and shoot, the masher with the bolt takes at least
`Balance.pacing.mashSlow` times as long to kill the lead as `skilled` and
the person do there, or falls, as the masher must in a duel (issue #364);
the report shows the masher's own time beside it.

It also enters the combo by hand in the flow room (issue #320): for each
special the knight's moves away from its aim, then towards it, as a pilot
walks, and the special's button at once, then the same with the button
later than `Balance.combo.window`. `--check` tests that the combo fires
each stronger version - the stun freezes an enemy past the stun's reach,
the bolt deals `Balance.combo.bolt.damage` times atk less its defense, the
whirlwind hits an enemy either side past its reach for
`Balance.combo.whirlwind.swing` times atk and spins longer -, that the late
button fires the normal one, and that the knight walks on through every
combo. No pilot enters the combo in its fights.

Nothing is heard in a bench: the game is muted and the loader starts with
`CLAY_SOUND_MUTE=1`, so it runs on a machine with no audio output device,
like CI's runner. What would have been heard is the game's sound log: with
`logSounds` on (the bench sets it, the dojo can with `eval logSounds =
true`), every sound the game plays in the world goes into `soundLog` as
`{t, cue, what, pitch, dist, gain}` - the seconds on the physics clock, the
cue of `sound/cues.json`, the moment that sounds (`hit`, `heavySwing`,
`scream`), the semitones off the cue's own, the distance from the knight
and the gain - and `musicTrace` follows the song: its `state`, `segment`,
`intensity` and whether it plays, a row whenever one changes. The bench
steps the music's intensity on the physics clock (`followFightOnSteps`), so
the same seed gives the same log and trace too. `--json` writes both in
full. The third room, `boss` (issue #274), is the Hollow Warden alone, its
adds coming in its phase 2. It plays at depths 2, 5 and 8
(`Balance.pacing.bossDepths`, the Warden's first three appearances, issue
#289), each with the sword the knight usually has there, unless
`--depths` is given; off a boss depth it is the next appearance's Warden.
Its report adds when the Warden's phase 2
began, the adds it called, the zones it opened and those that hurt the
knight. The skilled pilot steps out of a zone while it warns. At each of
`bossDepths` `--check` adds its bands: `skilled` kills the Warden within
`bossSkilled` seconds of its engagement and does not fall, `masher` and
`charge` fall or take at least `bossSlow` times as long, and the person
with no special fells it in `bossExchanges` exchanges and stands (issue
#368). In every boss
fight the Warden's wind-ups and strikes play its toll and nothing screams
before its adds come, and in no flow or duel fight is its toll heard
(issue #287). No band checks the spitter duel or the ball duel; `--check`
tests the slinger's balls instead (issue #322): in every ball duel each
ball that fell at a wall bounced `ball.bounces` times first and none
more, every bounce at the room's walls, and at each depth a ball the
skilled pilot's shield bounced hits the lead and opens it; and one ball
slung by hand across the room (`Sandbox.tryBall`) bounces off its walls
`ball.bounces` times, each where the mirror path off the walls puts it,
and falls at the next wall. The watch duel plays the `shield` pilot at
each depth and no other, banded by no table; `--check` tests it instead
(issue #366): it plays at the standard duel pace, the lead watches from
the start, steps forward within a
think of its last fodder's fall and not before, no blow on it before,
growls once as it does, the song's state is its duel part from then to
its fall, and it falls while the knight stands, the pilot with held
blocks and ripostes alone - no perfect block, no parry. The seven rooms
are the dojo's scenarios `flow`, `duel`, `guardianduel`, `spitterduel`,
`ballduel`, `watchduel` and `boss` too: a reload into one lands in it,
and an edit of `Balance.pacing` changes who stands there once a reload
asked for with `fresh` starts the room again; a plain reload keeps the
fight you were in (see *A fight survives a reload* below).

**The person pilot** (issue #315). The other pilots play frame-perfectly or mash, so a fight can pass the
bench and still be too hard for a person: until issue #315 the Warden at
depth 5 and 8 was only shown to fall to `skilled`. The `person` pilot is
there so a fight's difficulty can be judged without the owner playing it.
It plays as `skilled` does, with a person's reaction and a person's misses,
both in `Balance.pacing.person`:

- **Reaction**, `reaction: 0.25`: it answers an attack, a shot or a zone of
  the Warden's no sooner than 0.25 s after it began - an enemy's wind-up
  begun, a shot fired, a zone's warning shown. Until then it does what it
  did, and may swing at an enemy that is winding up; after an attack it
  waits as long before it swings at that enemy again. Once it has seen an
  attack it times its press to the window, as a player reading the ring
  does. The seconds are the game's physics clock: a duel's slow motion
  gives it no more time.
- **Misses**, `miss: 0.2`: one in every five of its parries and perfect
  blocks (shots included) is mistimed, in turn, the place of the first
  miss picked by the seed, the room and its danger, so the fights of one
  run miss on answers of their own - a roll per answer would leave a
  fight of ten answers to luck. A miss is one window early - a swing under way before
  the parry window, the shield up before the perfect block's, an ordinary
  block - or late, no press before the blow lands, as the seed rolls.
  The window is the enemy's own: a lead's, wider at its duel pace, is
  missed by as much more (issue #361).
- **Shield and riposte**, `block: 0.5`: every other strike of a room's
  lead - not its crushing blows, the Warden's too (issue #368) - it meets with a held
  shield, raised as it sees the wind-up, and a riposte 0.25 s after the
  shield stopped the blow (issue #365). The block has no timing to miss;
  the riposte is an answer like a parry and is missed in turn with the
  others, a missed one being late: no swing in its window.
  Zones are not missed, only seen late. A spitter's shot begins with the
  spitter's wind-up, which a person sees, not with its flight.

The same seed gives the same run. Each of its fights reports its answers
and misses by kind and its fastest answer, which is never under 0.25 s.
Where the numbers come from: 0.25 s and one miss in five are the starting
point the issue set. A quarter of a second is a little under the median
of 273 ms reported for Human Benchmark's online reaction test (a click
when a box turns green; reported by articles quoting the site, not read
on the site itself), and a fight's wind-ups give some warning that a
green box does not. One miss in five is a guess for a player who knows the
fight, not a measurement; the owner's own play is what would correct
either number.

The pacing run plays it in every room at every depth, and prints a section
of its own after the fights: one `WIN` or `LOSE` line per fight, a win in
how many seconds - the room's clear time and, in a duel or the boss room,
the lead's time from its engagement -, a loss with what still stood and
its HP. `--check` sets no band on its wins and losses, and the bands of the
other pilots stay as they are; it checks the pilot's own rule only: over
all its fights its misses lie within `missSlack` (0.05) of `miss`, and a
FAIL there fails the run.

A `WIN` counts as "a person can do this": the person cleared the room
without falling within the bench's 180 s. A `LOSE` (fell, or still
fighting at 180 s) in a fight meant to be beatable - every flow room,
every duel, the Warden at depth 2, 5 and 8 - is a finding: a tuning issue
for that fight, not a reason to change the pilot. Since issue #330 it wins
every one of them on the bench's seed; since the Warden plays by a lead's
duel rules (issue #368) it beats it in 12 exchanges, 61 to 68 s. A win is
not a promise:
the pilot knows every string, never panics and never strays, so it is the
least a person needs, and the owner's playtest still judges the rest.

**The person with a special** (issue #344). `--answer person --special
whirlwind|stun|bolt` gives the person a special, and it fires it where
the pilot of that special does: the whirlwind with full momentum and an
enemy close (as `whirlwind`), the stun at a weak or normal enemy in its
reach and at a lead's wind-up 3 s after its last stun (as `stun`), the
bolt at an enemy out of the sword's reach and inside the bolt's (as
`bolt`). It does so with its reaction and its misses: it presses no
sooner than 0.25 s after the chance began, and each press is one of its
answers, a fifth of them missed - one window
(`Balance.knight.perfectBlockFrames` steps, as its other misses) early,
taking an enemy as far off as the knight walks in a window for one in
reach, so it may fire at nothing, or a window late, whatever stands then.
The stun comes before an attack it has seen; the whirlwind and the bolt
only when no attack or shot is coming. It pays the special, its blocks
and its dashes from the knight's own mana (`Balance.knight.mana`, as the
`bolt` pilot does), where every other pilot has plenty: a special that
costs nothing would say nothing about it. It enters no combo: its own
steps can make one - away from a zone, then at the Warden -, so it lets
any combo lapse before it presses, and fires the plain special. Without
`--special` the person plays as before, step for step.

Unless `--answers` is given, or with `--specials`, a pacing run plays the
person with each of the three specials in the flow room and in every duel
at its first depth, and in the boss room at its first boss depth (the
Warden at depth 2). Each of these fights is a line of the person's
section, `WIN` or `LOSE`, with its seconds and how often it pressed the
special and how often it went off. Every `LOSE` of the person's, with a
special or without, says why: what hurt the knight, the most HP first
(the blows of an enemy by its type, a shot, a metal ball, a zone of the
Warden's), its missed answers, how often its mana ran dry, and, when it
was still fighting at the end, how often the lead still standing was
opened. No band judges their wins either; `--check` tests the pilot's own
rules on them: in each fight with a special the person pressed it, it went
off and never as the stronger version, and in each of the person's fights
the HP by cause adds up to the HP the knight lost, the blow that felled it
included.

The fight bench plays the dojo's `fight` scenario, so the perfect block is
tried the same way by hand: reload the dojo into `fight` and raise the
shield just before a grunt's lunge lands. The hurt and the dry shield are
tried there too: the grunts hit a knight that stands still, and
`eval player.mana = 5` makes the raised shield low at once and breaks it
after about 0.6 s of holding. The `knight.perfectBlock...`
values and the `perfectBlock` group are read from `src/Balance.qml` on
every blow, so an edit of them changes the next fight after a reload. The
charged swing is tried there too: hold the left button while the guardian
comes and let go once the ring has flashed. So is the crushing blow: the
room's guardian is tough and winds one up now and then, and
`crushChance: 1` in the table's `enemy` group, saved and reloaded, makes
every attack of a tough enemy a crushing one. The lead's stance is tried
in the `duel` scenario: parry the lead's lunge, or perfect-block it, and
it opens; an edit of the table's `lead` group changes the next opening
after a reload. The duel's sound and look are tried there too: the lead
growls as it spots the knight and the music moves to its duel part (`eval
logSounds = true` and `eval soundLog` show the growl and the stings), F
locks on it and closes the view in, and an opening plays the slow motion;
an edit of the table's `duel` group changes them after a reload. The
watch (issue #366) is tried in the `fight` scenario, whose guardian lead
watches its grunts and its spitter fight, and in `watchduel`: the lead
stands back until its fodder is down, then growls and comes on with the
duel song; a blow on it while it watches wakes it at once; an edit of
`lead.watch` changes how far it keeps after a reload. The focus (issue
#367) is tried in `watchduel` too: as the lead steps forward the knight
locks on it and walks slowly round it, F lets go and the full walk is
back; an edit of the table's `focus` group changes the walk and the cap
on circling after a reload. The
dojo starts muted: M lets them be heard. The reload bench does all four
through the inspector: it
changes `knight.chargeTime` in the loaded copy of the table, reloads and
checks that the charge fills in the new time, it counts the guardian's
crushing blows among its attacks before and after setting
`enemy.crushChance` to 1, in the duel room it opens the lead, checks
its stance bar, the opening's length and damage, and the new length after
setting `lead.openingTime` to 2.5, in the `guardianduel` scenario it
checks the guardian lead's HP before and after setting
`enemy.guardian.leadHp` to 0.5, in the `spitterduel` scenario that one
spitter lead of tier 2 stands alone, and in the `flow` scenario it strikes
two enemies down 2 s apart, a chain at `chain.window` 2.5 s and two lone
kills after setting it to 1.5, and in the `bossroom` scenario it has
the Warden wind up and strike once: its toll at `boss.toll`'s pitches and
no scream, and the wind-up at the new pitch after setting
`boss.toll.windUp` to 3. The fight room's tough guardian is that
room's lead; the charge it tries is let go at it with its stance taken
away:

```
python3 tests/fightbench/run_reload.py
```

**A fight survives a reload** (issue #385). When the dojo reloads the game
on a save of its code, the game comes back in the run it was in instead
of at the start of its scenario: the same dungeon and room, the knight
where it stood with what it carries - HP, mana, gold, gems, potions,
draughts, the smith's upgrades, its special - and its record of the
level, every enemy still standing where it stood, moving as it moved,
with its kind, its HP, a lead's stance and whether a watching lead was
woken, and the Warden's fight at its stage with its phase, adds and
zones. The level's random numbers go on from where they were, so the
next dungeon is the same with or without the reload in between. What
changed in the code shows at once: shorten the hit flash of an enemy
(`hitFlashAnimation` in `src/Enemy.qml`), save, and the next blow in the
same fight flashes the new length.

To see it by hand, start the dojo (`build/bin/claydojo --sbx
src/Game.qml`), land in a fight - start a run from the title, or write
`{"action": "reload", "scenario": "watchduel", "rearm": true, "fresh":
true}` to `src/.clay/inspect/request.json` - hit an enemy, change the
`duration` of the enemy's `hitFlashAnimation` and save: the knight, the
enemies and their HP are as they were, and the next hit flashes the new
length.

What the game keeps is the run as the co-op session describes it to a
joiner (`Session.runOf`: the seed, the level, the danger's positions,
the knights it was built for and the dungeon master's overrides), which
room of the level it is in (the fight room and who stands in it, the
deep room, the features showcase), the knight, each enemy as it
describes itself (`Enemy.describe`: what it spawned with and what the
host sends every screen), the Warden's fight (`BossFight.keep`) and the
positions of the level's random numbers (`createRng`'s `position()`).
It is the game's part of Clayground's scene state (`SceneState`): after
the reload the game builds the level and the room again from the seed,
makes the knight and the enemies again under their names - each enemy
is `enemy-<n>`, and the game asks `isEnemy`, not the name, what an
entity is - and Clayground's 2D world then puts each of them back where
it stood, at its speed. The world keeps an entity by its name, which the
game's critters, shots and travellers share, so the game hands the world
only the knight and the enemies (`Game.viewState`, a game-side
workaround that waits on clayground#657, a world told which entities it
keeps). It
needs Clayground at `79ce62b` (clayground#648) or later, the
submodule's commit.

Not kept: an attack under way - an enemy winding up or lunging goes for
the knight anew, a lead's opening or string ends -, the knight's swing,
shield and dash, gold on the floor, shots and balls in flight, critters
and travellers (back where the level puts them), and what was changed in
the level itself - things broken, doors and secret rooms opened, veins
split, plates sprung, holes woken - which stand as the level is built.
A value the table gives an enemy as it spawns, its HP or its attack,
stays the fight's; a value read on every blow takes an edit at once. A
reload asked for with `fresh` starts the scenario from its beginning,
and one asked into another scenario than the one played lands in that
one. In a co-op session nothing is kept: the session ends with the
scene.

The fight reload bench shows it in the `watchduel` and the `boss`
scenario, with the game paused and stepped by exact frames through the
live loader: after a reload in the middle of the fight the dungeon, the
room, the knight's place, HP and gold and every living enemy's kind,
place and HP are the ones before it, the level's attack rolls go on from
where they were, the next dungeon (through the camp) is the one of the
same run without a reload, and a `fresh` reload starts the scenario
again. It exits with the number of failed checks:

```
python3 tests/fightreload/run_fightreload.py [--only watchduel|boss]
```

The downloads under PLAY are built by `.github/workflows/package.yml`: by
hand (*Run workflow*), on a PR that changes `packaging/`, `CMakeLists.txt` or
the workflow, and when a release is published, which then gets the three
packages attached. The workflow never creates or publishes a release itself.
Each package is made by Clayground's `clay_app_package`, carries Qt and
Clayground, and is started on a fresh runner that has no Qt with
Clayground's start check (`clayground/cmake/clay_app/start-check.sh`,
`start-check.ps1`), the same headless start check as above. The macOS one is
packaged locally the same way:

```
cmake --build build --target shapes_and_stone_package
clayground/cmake/clay_app/start-check.sh "$PWD/build/package/Shapes and Stone.app/Contents/MacOS/shapes_and_stone"
packaging/lan-check.sh "build/package/Shapes and Stone.app" <Qt>/6.10.1/macos/bin/qml
```

The packages land in `build/package/`. Linux needs `linuxdeploy` and
`linuxdeploy-plugin-qt` on PATH, Windows an MSVC developer shell.
`start-check.sh` empties the environment and fails if the game loads a
library from outside the package. `lan-check.sh` runs `src/Game.qml` twice on
the package's Qt and Clayground, hosts a LAN session in one and joins it from
the other; both have to get into the dungeon with the other's knight.

The browser game is Clayground's Web Runtime with the game's `src/` beside
it, as static files. `packaging/web-bundle.py` writes them to `build/web/`:
the runtime from a starter bundle (`clayground-starter.zip` of a Clayground
release, or the `clayground-starter/` folder of a WASM build of the
submodule), the QML, `qmldir` and `assets/`, the shaders baked to `.qsb` by
Qt's `qsb`, and `assets-manifest.json`, which lists the `.qsb` the runtime
preloads. `--check` loads the written files in headless Chromium with
Clayground's `run_in_browser.py` and exits with its code, 0 when the game
came up without a QML, shader or WebGL error; it needs Playwright
(`pip install playwright && python -m playwright install chromium`):

```
python3 packaging/web-bundle.py --runtime clayground-starter.zip --qsb <Qt>/6.10.1/macos/bin/qsb --check
```

`.github/workflows/pages.yml` does the same with the runtime of a Clayground
release and, when the check passes, puts `build/web/` on GitHub Pages. It
runs by hand (*Run workflow*, with the Clayground release to take the
runtime from, `v2026.14` by default) and when a release of the game is
published, never on a push. Pages must be set to deploy from GitHub Actions
(*Settings > Pages > Source*).

To build against another Clayground commit, move the submodule and commit it:

```
git -C clayground checkout <commit>
git -C clayground submodule update --init --recursive
git add clayground
```

---

## CONCEPT

A 2D top-down dungeon crawler where atmosphere triumphs over graphical complexity. Players navigate procedurally generated dungeons as geometric shapes — square knights, circular sorcerers, triangular hunters — fighting through stone corridors filled with danger and discovery. Simple visuals allow a solo developer to focus on tight gameplay, immersive audio, and satisfying progression. The world is built from basic primitives: axis-aligned rectangles form the walls, color sets the mood, particles bring it to life.

**Target:** PC (Steam), 15-30 min runs, multiplayer-ready architecture  
**Inspiration:** Ultima Underworld, Diablo, VVVVVV, Thomas Was Alone

---

## DESIGN PILLARS

1. **Geometric Clarity** — Shapes convey meaning instantly. No sprite ambiguity.
2. **Atmosphere First** — Color, particles, sound, and music create tension and wonder.
3. **Solo-Dev Scope** — Every feature must be achievable by one person in reasonable time.
4. **Classical Fantasy** — Proven mechanics, no reinvention. Comfort food for dungeon crawlers.
5. **Multiplayer-Ready** — Architecture supports co-op expansion later.

---

## PLAYABLE CLASSES

| Class | Shape / Color | Playstyle | Core Mechanic |
|-------|---------------|-----------|---------------|
| **KNIGHT** | Square / Steel Blue | Tank, melee-focused, slow but powerful | Shield bash stuns; block reduces damage |
| **SORCERER** | Circle / Violet | Glass cannon, area spells, mana management | Overcharge spells for power at health cost |
| **HUNTER** | Triangle / Forest Green | Fast, ranged, hit-and-run tactics | Dash leaves traps; headshots crit |

---

## DUNGEON STRUCTURE

Dungeons are small, procedurally generated, and persistent within a run. They follow a rhythmic pattern:

**Danger → Rest → Danger → Rest → Boss**

- **Danger Zones:** Stone corridors, enemies, traps, loot. Warm color palette (amber, crimson). Tense music, distant growls, flickering torchlight particles.
- **Rest Zones:** Safe havens. Cool color palette (soft blue, green glow). Calm ambient music, crackling fire sounds, floating ember particles.

**Rest Zone Features:**

- **Campfire** — Restore health, save progress, moment of peace
- **Wandering Vendor** — Spend gold on potions, gear, upgrades
- **Lore Stones** — Optional story fragments, world-building

This rhythm creates tension and release — players push through danger knowing safety awaits.

---

## CORE MECHANICS

All mechanics are intentionally classical and proven:

**Resources:**

- **Health** — Don't reach zero. Simple.
- **Mana** — Powers abilities. Regenerates slowly or via potions.
- **Gold** — Dropped by enemies, found in chests. Spent at vendors.

**Items:**

- **Health Potions** — Instant heal, limited carry capacity
- **Mana Potions** — Instant restore, limited carry capacity
- **Gear** — Weapons and armor with simple stat boosts (damage, defense, speed)

**Progression:**

- **Within a run:** Get stronger through loot and vendor purchases
- **Between runs:** Unlock new starting options, cosmetic shapes, story chapters

---

### IDEA: Per-Class Resource Systems (Stamina)

> **Status:** Design idea, not yet implemented. Captured for future reference.

The Knight uses **cooldown-based** combat: each action (attack, dash) has a fixed recovery time. This creates a natural attack-recover rhythm without requiring resource management. Adding a stamina bar on top would double-gate every action (cooldown AND stamina cost), which feels restrictive without adding meaningful decisions.

However, stamina could define a **future class's identity**:

| Class | Core Resource | Feel |
|-------|--------------|------|
| **Knight** | Cooldowns | Steady, reliable, patient — you wait for your opening |
| **Hunter** | Stamina | Fast, risky — many quick actions but exhaust quickly |
| **Sorcerer** | Mana | Powerful bursts — manage a finite pool, high impact per cast |

Each class would feel fundamentally different not just in abilities but in *how you think about spending your actions*. The Knight never worries about running dry — the question is timing. The Hunter can do everything fast but must rest. The Sorcerer hits hard but every spell is a commitment.

**Design principle:** Don't add stamina to a class that already has cooldowns. One action-limiting resource per class. The limiter IS the class identity.

---

## COMBAT SYSTEM

Deterministic damage with skill-based avoidance. No hit-chance RNG — every swing connects if in range. Skill expression comes from positioning, timing, and resource management.

### Combat Stats

| Stat | Purpose |
|------|---------|
| **HP** | Health points — reach zero, you die |
| **ATK** | Base damage dealt per hit |
| **DEF** | Flat damage reduction |
| **SPD** | Movement speed (% of base) |

### Damage Formula

```
final_damage = ATK - DEF + random(-1, +1)
minimum 1 damage (chip damage always possible)
```

**Blocking (Knight):**
```
blocked_damage = final_damage × 0.3  (70% reduction)
costs 5 mana/sec while held
```

### Stat Reference (Vertical Slice)

| Entity | HP | ATK | DEF | SPD |
|--------|-----|-----|-----|-----|
| Knight | 120 | 15 | 5 | 70% |
| Grunt | 20 | 10 | 2 | 80% |
| Dasher | 15 | 15 | 1 | 120% |
| Spitter | 12 | 8 | 0 | 60% |

### Attack Rhythm

Melee attacks have swing recovery (cooldown between attacks):

| Entity | Attack Cooldown | Notes |
|--------|-----------------|-------|
| Knight | 0.6s | Consistent, reliable |
| Grunt | 0.8s | Slow, telegraphed |
| Dasher | 1.5s | Long recovery after charge |
| Spitter | 1.2s | Ranged, keeps distance |

### Skill Expression (Non-Stat)

- **Positioning**: Use corridors and pillars, avoid getting surrounded
- **Timing**: Dodge during enemy telegraph, attack during recovery
- **Blocking**: Active decision — trade mana for damage reduction
- **Prioritization**: Choose targets wisely (Spitters first? Focus Dasher mid-charge?)
- **Kill chains**: a kill within `Balance.chain.window` (2.5 s) of the last one adds to the chain - its death sound climbs a step of the dungeon song's A minor, it gets a short crunchy hit stop on the killer's screen, its burst grows, and every third link adds a momentum pip. Each of those pips makes the knight's blows 15 % stronger while the chain holds, up to 45 %, shown on the HUD. A hit taken, or a pause longer than the window, breaks the chain and ends the bonus

---

## COMBAT VISUAL FEEDBACK

All combat states communicated through shape transformation, color, and particles. No sprite animation needed.

### Attack Telegraph (Enemy Warning)

Enemies broadcast attacks before striking — the player's window to react.

| Phase | Duration | Visual |
|-------|----------|--------|
| Telegraph | 0.3s | Shrink to 80% + orange color pulse |
| Attack | 0.15s | Lunge toward target, shape stretches |
| Recovery | varies | Return to idle, vulnerable window |

### Attack Active (Melee Swing)

```
Before          During             After
  ■               ■▬→               ■
              (weapon rect extends)
```

- Shape stretches in attack direction (squash & stretch)
- Weapon shape: thin rectangle extends from entity
- Optional: translucent arc showing hit area
- Duration: 0.1-0.15s (snappy, responsive)

### Defend / Block (Knight)

```
Idle            Blocking
  ■               ▌■
              (shield rect appears,
               entity darkens,
               shield edge glows)
```

- Shield: thick rectangle on facing side
- Entity color: darkens 20% (braced stance)
- Shield edge: bright glow while active
- On hit while blocking: spark particles

### Damage Taken (Got Hit)

```
Frame 1-2       Frame 3-4        Frame 5+
  ■ ←hit          □               ■→
              (white flash)    (knockback)
```

| Effect | Detail |
|--------|--------|
| White flash | Entire shape → white for 2-3 frames (50ms) |
| Knockback | Push 0.25 tiles in hit direction |
| Squash | Brief compression toward hit |
| Particles | Small fragments burst from hit side |
| Screen shake | 2-3px for player hits |

### Stunned (After Shield Bash)

```
  ■ ∿∿
(wobble + star particles)
```

- Rotation oscillates ±5°
- Small diamond particles orbit entity
- Color slightly desaturated
- Duration: 1.5s (no actions possible)

### Death

```
■ → □ → ✦ · · ·
   flash  fragments scatter
```

- Final white flash
- Shape splits into 4-8 fragments (same color)
- Fragments scatter outward with physics, fade over 0.5s
- Gold drops spawn at death position

### Flash Color Reference

| Color | Hex | Meaning |
|-------|-----|---------|
| White | #FFFFFF | Damage taken |
| Orange | #FF8C00 | Attack telegraph |
| Steel Blue | #4A90A4 | Block successful |
| Red | #FF4444 | Critical / heavy hit |

---

## ATMOSPHERE TOOLKIT

This is the USP. Where other games have detailed sprites, we have mood.

| Layer | Implementation |
|-------|----------------|
| **Color** | Dynamic palette shifts: danger = warm (orange, red), safety = cool (blue, green). Fog of war in deep purple. |
| **Particles** | Dust motes in torchlight, spell trails, blood splatter, campfire embers, dripping water ripples |
| **Sound FX** | Footstep echoes that change by room size, distant enemy growls, dripping water, crackling flames, sword impacts |
| **Music** | Layered ambient tracks. Danger zones: low drones, rising tension. Rest zones: gentle, melodic, peaceful. Dynamic intensity based on combat state. |
| **Lighting** | Simulated via color gradients and particle glow. Torches cast warm circles. Magic glows. Darkness at the edges. |

---

## STORY APPROACH

Minimalist but evocative. Told through:

- **Lore Stones** in rest zones — short, poetic fragments
- **Environmental storytelling** — a broken sword, scattered gold, a shape that didn't make it
- **Vendor dialogue** — hints at the world, rumors of what lies deeper
- **Boss introductions** — brief, iconic moments before each major fight

The story unfolds across multiple runs. Death is part of the narrative. Why do shapes keep descending? What waits at the bottom? Keep it mysterious.

---

## MVP SCOPE (3-6 months solo)

- 3 playable classes with unique abilities
- 3 dungeon biomes (Crypt, Cavern, Abyss)
- 8-10 enemy types (geometric variety)
- Procedural room-based generation with danger/rest rhythm
- Health, mana, gold, potions, basic gear
- Vendor and campfire systems
- 1 boss per biome
- Full atmosphere pass (color, particles, sound, music)
- Story fragments and ending

---

## FUTURE: MULTIPLAYER EXPANSION

Architecture from day one supports:

- 2-4 player co-op
- Shared dungeon exploration
- Revive mechanics at campfires
- Class synergies (knight tanks, sorcerer damages, hunter scouts)

---

## THE PITCH

*Shapes & Stone* is a dungeon crawler stripped to its essence. No animation budget, no sprite work — just pure geometric clarity, rich atmosphere, and the timeless loop of fighting, looting, and descending deeper. It proves that mood beats fidelity, and that a square can be a hero.

---

---

# VERTICAL SLICE: "THE FIRST DESCENT"

This defines the first playable build — proof that the core loop works and feels good.

---

## GOAL

Deliver a complete, polished 5-10 minute gameplay experience that demonstrates:

- The Knight class is fun to play
- Dungeon generation creates interesting spaces
- The danger/rest rhythm works emotionally
- Atmosphere carries the visuals
- The loop is satisfying

If this vertical slice feels good, the rest is expansion.

---

## SCOPE

### One Class: The Knight

| Attribute | Value |
|-----------|-------|
| **Shape** | Square (axis-aligned, rotates slightly when moving) |
| **Color** | Steel Blue (#4A90A4) with subtle inner glow |
| **Size** | 32x32 units |
| **Speed** | Slow, deliberate (70% of base speed) |
| **Health** | 120 (highest of all classes) |
| **Mana** | 40 (lowest of all classes) |

**Abilities:**

| Input | Action | Cost | Description |
|-------|--------|------|-------------|
| **Primary (Click/Tap)** | Sword Swing | None | Short-range arc attack. 1.5 tile range. Hits all enemies in front. |
| **Secondary (Right Click/Hold)** | Shield Block | 5 mana/sec | Reduces incoming damage by 70%. Slows movement by 50%. Drains mana while held. |
| **Special (Space/Ability Button)** | Shield Bash | 20 mana | Dash forward 2 tiles. Stuns enemies hit for 1.5 seconds. 3 second cooldown. |

**Knight Fantasy:** You are the wall. You take hits so others don't have to. Slow, powerful, unstoppable.

---

### Dungeon Generator

**Structure:** Linear sequence of rooms connected by short corridors.

```
[START] → [DANGER] → [DANGER] → [REST] → [DANGER] → [DANGER] → [BOSS] → [END]
```

**Room Types:**

| Type | Size | Contents | Palette |
|------|------|----------|---------|
| **Start Room** | Small (7x7) | Player spawn, single torch, entry lore stone | Neutral gray, single warm light |
| **Danger Room** | Medium (10x10 to 14x14) | Enemies, obstacles, loot drops, occasional chest | Warm amber/crimson, flickering lights |
| **Rest Room** | Small (8x8) | Campfire, vendor, lore stone | Cool blue/green, steady gentle glow |
| **Boss Room** | Large (16x16) | Boss enemy, arena space, no obstacles | Deep red ambient, dramatic lighting |
| **Corridor** | Narrow (3 wide, 4-8 long) | Empty or single enemy | Dim, transitional lighting |

**Generation Rules:**

1. Rooms are axis-aligned rectangles (no diagonals, no curves)
2. Walls are 1-tile thick rectangles
3. One entrance, one exit per room (opposite walls preferred)
4. Danger rooms have 1-3 obstacles (rectangular pillars) for tactical play
5. Rest room always appears after exactly 2 danger rooms
6. Boss room is always final

**Procedural Variation:**

- Room dimensions vary within type constraints
- Obstacle placement randomized
- Enemy composition randomized (within budget)
- Loot placement randomized
- Torch/light placement randomized

---

### Enemies (Vertical Slice Set)

Three enemy types — enough for variety, simple enough for solo dev.

| Enemy | Shape | Color | Behavior | Health | Damage |
|-------|-------|-------|----------|--------|--------|
| **Grunt** | Small Square (16x16) | Dull Red (#8B3A3A) | Walks toward player, melee attack | 20 | 10 |
| **Dasher** | Small Triangle (16x16) | Orange (#D4763A) | Pauses, then dashes at player in straight line | 15 | 15 |
| **Spitter** | Small Circle (16x16) | Sickly Green (#6B8E4A) | Keeps distance, fires slow projectile | 12 | 8 per projectile |

**Enemy Spawning (per Danger Room):**

- Easy room: 2-3 Grunts
- Medium room: 2 Grunts + 1 Dasher OR 2 Grunts + 1 Spitter
- Hard room: 2 Grunts + 1 Dasher + 1 Spitter

**Enemy Behavior Principles:**

- Enemies telegraph attacks (color flash, brief pause, sound cue)
- Enemies have simple, readable patterns
- No enemy is unfair — death is always the player's mistake
- Enemies drop gold (100% chance) and occasionally health pickups (20% chance)

---

### Boss: The Hollow Warden

The boss of every third dungeon (issue #274, built in place of the first
playable's boss): guardian of the descent, a duel that tests reading a
rhythm. Its numbers are the table's `boss` group.

| Attribute | Value |
|-----------|-------|
| **Shape** | Large hollow stone hexagon, a frame turning in its hollow |
| **Color** | Stone grey (#4A4E57), its core glowing orange-red (#FF5A2A) in phase 2 |
| **Health** | 1300 at its first appearance (2000 until issue #368), 5 % more each time after, with depth (up to depth 4) and party |
| **Phases** | 2 |

**Its duel (issue #368):** it fights by the same rules as a room's lead.
It plays at the duel pace you chose, its own slow beat stretched by it.
Each string ends in a retreat, a beat in which it steps back, its rim
dims and its stone darkens, and every blow lands whole. Every good
answer does damage: a blow into its guard a share, one in a rest or its
retreat all of it, one in an opening twice. A swing right after your held
shield stopped its blow is a riposte, whole, with the block's mana back.
Its stance breaks to about six guarded blows or blocked strikes, a
parry or a perfect block. Locked on it, your knight walks at the duel's
pace. With 1300 HP where it had 2000, the fight bench's person-like pilot
beats it in about a dozen exchanges at its first three appearances. It
never watches.

**Phase 1 (100%-50% HP):** three strings of strikes, rests and a feint on
its slow beat, each appearance a little faster. Parries, perfect blocks
and a worn stance open it.

**Phase 2 (below 50% HP):** three weak grunts come out of the floor, three
more at 25 %; it plays its strings 25 % faster; every few seconds a zone
opens under each knight, warns with the slits' closing ring, then hurts;
the room's light turns red and its song moves to its second part.

**Victory:** its gates open, the exit's too. A large pile of gold, a
victory banner, and every knight healed to full HP and mana.

---

### Rest Zone: The Refuge

A single, hand-crafted rest room for the vertical slice (procedural rest rooms come later).

**Layout:**

```
 xxxxxxxxx
 x       x
 x  C    x
 x       x
 x V   L x
 x       x
 xxxxxxxxx

 C = Campfire (center)
 V = Vendor (left side)
 L = Lore Stone (right side)
```

**Campfire:**

- Interact to fully restore health
- One use per visit (replenishes if you leave and return — but why would you?)
- Particle effect: rising embers, warm glow
- Sound: crackling fire, peaceful ambience

**Vendor:**

- Shape: Friendly pentagon (unique shape = non-threat)
- Color: Warm gold (#C9A227)
- Inventory (Vertical Slice):

| Item | Cost | Effect |
|------|------|--------|
| Health Potion | 25 gold | Restore 40 HP (use anytime) |
| Mana Potion | 25 gold | Restore 30 Mana (use anytime) |
| Iron Shard | 75 gold | +10% damage for this run |
| Stone Heart | 75 gold | +20 max HP for this run |

- Dialogue (random selection):
  - "Shapes like you come through often. Few return."
  - "Gold means nothing down here. Take what you need."
  - "The Warden waits below. He was a knight once, they say."

**Lore Stone:**

- Shape: Thin vertical rectangle, slightly luminous
- Interact to read text:
  - *"We descended not for glory, but because the stones called us. They still call."*

---

### Core Loop (Vertical Slice Flow)

```
┌─────────────────────────────────────────────────────────────────────┐
│                         VERTICAL SLICE LOOP                         │
└─────────────────────────────────────────────────────────────────────┘

   ┌──────────┐
   │  START   │  Player spawns as Knight in Start Room
   └────┬─────┘  - Read opening lore stone (optional)
        │        - Single torch illuminates the space
        ▼
   ┌──────────┐
   │ DANGER 1 │  First combat encounter
   └────┬─────┘  - 2-3 Grunts (easy intro)
        │        - Learn: sword swing, basic movement
        │        - Collect: gold drops
        ▼
   ┌──────────┐
   │ DANGER 2 │  Escalation
   └────┬─────┘  - Grunts + 1 Dasher OR Spitter
        │        - Learn: blocking, timing, threat variety
        │        - Collect: gold, possible health drop
        ▼
   ┌──────────┐
   │   REST   │  The Refuge
   └────┬─────┘  - Campfire: heal fully
        │        - Vendor: spend gold on potions/upgrades
        │        - Lore Stone: world-building
        │        - EMOTIONAL BEAT: relief, preparation
        ▼
   ┌──────────┐
   │ DANGER 3 │  Harder combat
   └────┬─────┘  - Mixed enemy composition
        │        - Higher stakes (resources finite now)
        ▼
   ┌──────────┐
   │ DANGER 4 │  Pre-boss intensity
   └────┬─────┘  - Toughest normal encounter
        │        - Test player readiness
        ▼
   ┌──────────┐
   │   BOSS   │  The Hollow Warden
   └────┬─────┘  - Two-phase fight
        │        - Tests blocking, dodging, timing
        │        - Victory = massive gold + triumph
        ▼
   ┌──────────┐
   │   END    │  Vertical Slice complete
   └──────────┘  - "To be continued..." message
                 - Stats screen (time, damage taken, gold collected)
                 - Restart option
```

**Pacing Goals:**

| Segment | Duration | Emotional State |
|---------|----------|-----------------|
| Start | 30 sec | Curiosity, anticipation |
| Danger 1-2 | 2-3 min | Tension, learning, small victories |
| Rest | 1-2 min | Relief, planning, immersion |
| Danger 3-4 | 2-3 min | Stakes rising, resource pressure |
| Boss | 2-3 min | Peak tension, triumph or defeat |
| **Total** | **8-12 min** | Complete emotional arc |

---

### Controls (Keyboard + Mouse)

| Input | Action |
|-------|--------|
| WASD | Move |
| Mouse | Aim direction |
| Left Click | Primary attack (Sword Swing) |
| Right Click (Hold) | Secondary (Shield Block) |
| Space | Special (Shield Bash) |
| E | Interact (campfire, vendor, lore stone) |
| 1 | Use Health Potion |
| 2 | Use Mana Potion |
| ESC | Pause menu |

**Gamepad Support (Future):**

| Input | Action |
|-------|--------|
| Left Stick | Move |
| Right Stick | Aim |
| Right Trigger | Primary attack |
| Left Trigger | Shield Block |
| A / X | Special |
| B / Circle | Interact |
| D-Pad | Use potions |

---

### UI Elements (Vertical Slice)

Minimal, geometric, non-intrusive.

**HUD:**

```
┌────────────────────────────────────────────────────────────────┐
│ [■■■■■■■■░░] HP     [●●●●░░░░░░] MP          💰 150           │
│                                               [1]🧪 x3  [2]🧪 x2│
└────────────────────────────────────────────────────────────────┘
```

- Health bar: Steel blue, matches Knight color
- Mana bar: Soft violet
- Gold counter: Top right
- Potion slots: Bottom right with quantity

**Interaction Prompts:**

- Simple text appears above interactable objects: `[E] Rest` / `[E] Trade` / `[E] Read`

**Boss Health Bar:**

- Appears at bottom center during boss fight
- Shows boss name: "THE HOLLOW WARDEN"
- Large, dramatic, enemy-colored (dark red)

**Death Screen:**

```
        YOU HAVE FALLEN

        Rooms cleared: 4
        Gold collected: 127
        Time: 6:42

        [Try Again]   [Quit]
```

**Victory Screen:**

```
        DESCENT COMPLETE

        The Hollow Warden sleeps.
        But the stones still call...

        Rooms cleared: 6
        Gold collected: 243
        Time: 9:15

        [Continue] (grayed out - "Coming Soon")
        [Restart]
        [Quit]
```

---

### Technical Targets (Vertical Slice)

| Aspect | Target |
|--------|--------|
| **Resolution** | 1920x1080, 16:9 (scale down for smaller) |
| **Tile Size** | 32x32 base unit |
| **Frame Rate** | 60 FPS stable |
| **Camera** | Centered on player, slight lag/smoothing |
| **Collision** | Simple AABB (axis-aligned bounding boxes) |
| **Engine** | Developer's choice (Godot, Unity, Love2D all viable) |

---

### Audio List (Vertical Slice)

**Music:**

| Track | Usage | Mood |
|-------|-------|------|
| Ambient Danger | Danger rooms | Low drone, subtle tension, hints of melody |
| Ambient Rest | Rest room | Gentle, warm, peaceful, safe |
| Boss Theme | Hollow Warden fight | Driving rhythm, intensity, dramatic |
| Victory Sting | Boss defeated | Triumphant, brief (5-10 sec) |
| Death Sting | Player dies | Somber, brief (3-5 sec) |

**Sound Effects (Minimal Core):**

Diablo 1 principle: a few great sounds with pitch/volume variation beat many mediocre ones.

| Sound | Trigger | Variation | ElevenLabs Prompt |
|-------|---------|-----------|-------------------|
| **Impact** | All melee hits (player sword, enemy lunge) | Pitch-shift: low for heavy hits, high for light. Volume scales with damage. | *Short punchy impact, blade hitting stone armor, single crisp hit, dark fantasy, no reverb* |
| **Death burst** | Enemy killed (plays with particle explosion) | Randomize pitch ±10% per death | *Crystalline shatter, glass and stone breaking apart, short burst, fantasy game, satisfying crunch* |
| **Dash whoosh** | Player dash | None needed | *Fast short wind whoosh, quick dodge movement, snappy air burst, game sound effect* |
| **Dungeon ambient** | Background loop, always playing | None (single seamless loop) | *Dark underground ambience, slow water drips echoing in stone cavern, distant wind, eerie and empty, seamless loop, no music* |
| **Low HP pulse** | Player HP below 25%, repeating | Tempo increases as HP drops | *Deep slow heartbeat pulse, single beat, dark tension, low frequency thud, horror game* |

---

### Definition of Done (Vertical Slice)

The vertical slice is complete when:

- [ ] Knight is playable with all three abilities feeling responsive
- [ ] Dungeon generates a valid sequence every time (no broken rooms)
- [ ] All three enemy types behave correctly and are beatable
- [ ] Rest room provides functional campfire, vendor, and lore stone
- [ ] Hollow Warden boss is beatable and has both phases
- [ ] Health, mana, gold, and potions all work correctly
- [ ] Atmosphere is present: color palettes, particles, lighting
- [ ] Core audio is implemented: music tracks, essential SFX
- [ ] HUD displays all necessary information clearly
- [ ] Death and victory screens function
- [ ] One complete playthrough takes 8-12 minutes
- [ ] The loop feels satisfying to play repeatedly

---

### What's NOT in the Vertical Slice

Explicitly out of scope:

- Sorcerer and Hunter classes
- Multiple biomes (only "Crypt" aesthetic)
- Meta-progression between runs
- Save/load system
- Multiple bosses
- Procedural rest rooms
- Full story implementation
- Multiplayer
- Controller support (nice-to-have, not required)
- Settings menu (audio/video options)

