# Last Look

Cordelia has three nights to steal six jewels. The museum has three guards and a scheduling solver. You have a pocketful of coins.

![Cordelia enters the Glass Wing beneath the brass compass. Two guards hold the jewel rooms and a third patrols the rotunda.](artifacts/floor0.png)

**Choose a Job** starts the campaign. **Practice** puts you beside the first guarded door with ten coins and no entry in the record book.

## Play

- **Linux archive:** extract the whole archive and run `./LastLook` inside `last-look/`. Keep the `.pck` and `liblast_look.so` beside the executable.
- **Windows:** run the MSI from [Releases](https://github.com/SolverForge/last-look/releases), then open **Last Look** from Start.
- **Current campaign:** these screenshots show `master`. If an older package opens on **Start heist** instead of **Choose a Job**, [build the current checkout](#build-and-update-on-linux).

| Action | Controls |
| --- | --- |
| Move | WASD or arrow keys |
| Toggle sneak / run | Shift |
| Throw a coin | Aim with the mouse and click, or Tab through posts, adjust with I/J/K/L and press Space |
| Steal / escape | Hold E beside a jewel. Press E at the street exit with at least one jewel. |
| Pause / adjust audio | Esc, then **Sound** for separate music and effects levels |
| Skip the newspaper tally / confirm | Enter once / Enter again |

## The Permanent Collection

![Choose a Job after three escapes, with a different best rank on each poster](artifacts/jobs.png)

Escape with **either** jewel to open the next job. Bring both home in the **same run** for a clasp. You can fill a pair of catalogue slots on separate visits, but the clasp is for doing it in one trip.

Pick a purse for each attempt: **Venture Funded** gives you ten coins, **Seed Round** seven, and **Bootstrapped** five. A ranked heist starts with Cordelia already sneaking.

<details>
<summary>Title screen, first visit and purse selection</summary>

![Last Look title menu with Cordelia and the watchman](artifacts/title.png)
![The first visit: the Glass Wing is open and the other two jobs are locked](artifacts/locked.png)
![The Glass Wing difficulty menu with three purses](artifacts/difficulty.png)

</details>

### I · The Glass Wing — 60 seconds to par

The Emerald is west. The Last Look diamond is north. In Practice, press Shift and aim for the gold ring. A crossed landing ring means the throw is blocked. Aim for clear floor, not the top of a case.

| Draw the guard away | Cross when the doorway clears |
| --- | --- |
| ![Aiming the first throw from the west hall](artifacts/practice-aim.png) | ![The west guard leaves his post and the doorway cue changes to Door clear](artifacts/practice-heist.png) |

**Footsteps turn heads. Coins change assignments.** Running makes your heels audible and lets a nearby guard spot you outside his cone. Sneaking removes that extra risk. It won’t hide you inside a cone. Break sight before the warning ring fills. Touching a guard ends the run immediately.

<details>
<summary>What a close call looks like</summary>

![Cordelia running into the blue guard’s view as the close-call warning appears](artifacts/practice-recovery.png)
![The capture screen identifies the guard who spotted her](artifacts/caught.png)

</details>

### II · The Winter Garden — 75 seconds to par

![The Winter Garden with its orchid beds, fountain and Clockwork Peacock](artifacts/floor1.png)

The Moon Pearl is in the northwest glasshouse. The Sun Opal is behind the east gate. The **Clockwork Peacock** sweeps the court between them. Let the fan pass, then follow its trailing edge. A solid partition cuts off the beam. A coin buys you precisely nothing from a mechanical bird.

### III · The Founder’s Ball — 90 seconds to par

![The Founder’s Ball with banquet tables, a grand piano and two guarded suites](artifacts/floor2.png)

The Black Star and the Regent’s Eye sit in opposite suites. The Peacock is back, and **the Auditor** values a reachable coin sound at one and a half times the usual reward. Give him a long way around a sofa. Low furniture blocks feet, not sight, so don’t count on the supper service for cover.

## The Morning Edition

![A two-jewel escape from the Founder’s Ball: two throws, no close calls and 10,000 points](artifacts/rank-s.png)

| Category | Points |
| --- | ---: |
| Recovered | 3,000 per jewel |
| Discretion | 2,000 less 400 per close call |
| Expenses | 1,000 less 250 per throw after the first two |
| Time | 1,000 less 50 per complete three seconds over par |

No category goes below zero. **S** requires at least 9,500 and no close calls. **A** starts at 8,500, **B** at 6,500. Every other escape earns **C**. A single stone is enough to advance, but even a perfect one-stone escape tops out at B.

Records are separate for each job and purse. A better rank wins, then a higher score, fewer throws and finally a faster time. The three best cards for a purse can come from different sittings. The catalogue keeps the jewels and clasps across purses.

<details>
<summary>A one-stone escape, the record book and the collection</summary>

![The Emerald, three coins thrown and no close calls: 6,750 points](artifacts/edition.png)
![Bootstrapped records for three escapes worth 26,350 points in total](artifacts/records.png)
![The catalogue after the same escapes: five jewels and two clasps](artifacts/collection.png)

</details>

## How the watch works

Every three seconds [SolverForge](https://github.com/SolverForge) assigns all three guards together. No two guards can take the same stop. The nearest guard need not be the one who answers a coin: leaving his door may cost the watch more than sending someone else.

- **Rooms:** a check pays the room’s weight times one plus the number of missed beats, capped at five missed beats. The two jewel rooms weigh 14 and 11; the two public areas weigh 2 each.
- **Coins:** a fresh sound pays 60, then 40, then 20. Walking costs a point per hop. A guard won’t take a route longer than two hops. The watch tracks three sounds at once; a fourth replaces the oldest.
- **Evidence:** a guard who reaches a coin bags it. That sound stops paying, its room gains eight points per check for the run, and subsequent lures pay half. Think about where you want the guards **on the way out**.

## Music

The Rust synthesizer renders four original stereo loops at 44.1 kHz. The menu plays *Night in the Glass Wing*. *Vault Run* pairs electric bass and clavinet in the first heist. *Under Glass* puts harp and flute in 6/8 in the garden. *The Last Receipt* gives the ballroom a 3/4 waltz with an early second beat. Pause keeps the current piece playing quietly. Coin and warning cues briefly lower the music.

## Build and update on Linux

With a current stable Rust toolchain, Git, Make, curl and unzip on x86-64 Linux:

```sh
git clone https://github.com/SolverForge/last-look.git
cd last-look
make godot-editor
GODOT_BIN="$PWD/.cache/godot/Godot_v4.7.1-stable_linux.x86_64" ./play
```

If Godot 4.7 is already on `PATH` as `godot` or `godot4`, `./play` is enough. To refresh an existing native install, close the game and run these commands from your `master` checkout:

```sh
git pull --ff-only
make install
~/.local/bin/last-look
```

`make install` rebuilds the package and replaces the copy in `~/.local/share/last-look`. `make run` reuses an existing export. Pulling source alone does not update that export or an installed launcher.

Progress lives in Godot’s `user://campaign.cfg`; sound settings and the legacy haul live in `user://record.cfg`. On Linux the default save directory is `~/.local/share/godot/app_userdata/Last Look/`.

## Verification and captures

```sh
cargo test --release --locked
make game
bash tools/screenshots
```

The Rust tests compare guard assignments with exhaustive search and check the rendered scores. `make game` runs the Godot suites, including movement, evidence, unlocks, scoring, music and escape routes. The screenshot command needs a graphical display and the cached editor from `make godot-editor` or an explicit `GODOT_BIN`. It runs Practice and a three-job campaign with a disposable profile, then refreshes `artifacts/` from the live canvas. `make package` produces `dist/last-look-linux-x86_64.tar.gz` with this guide and its images.

Code: Apache-2.0. Shared geometry retains the Grim Delver MIT notice. Asset notices are in `assets/`. Cordelia is a SolverForge character; her overhead sprite was drawn for this game.
