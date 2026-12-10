# Last Look

Cordelia is in a museum after hours. Two jewels, two guarded doors, a few coins. The night watch is planned by SolverForge, and the only way in is to make it plan the door open.

## What SolverForge decides

Every 3 seconds SolverForge re-plans all three guards at once, choosing the plan worth the most points. Each guard walks to one stop - a checkpoint or a coin he heard land:

- **Rooms go stale.** Entering a room pays its weight times the beats since anyone was last seen there: the Vault 14, the Emerald room 11, the main hall and rotunda 2 each. The guards always weigh the room that has waited the longest.
- **A coin is worth 60, 40, then 20** on three beats. Whoever can reach it cheapest walks for it; guards more than two hops away, or out of earshot, never consider it at all.
- **Walking costs a point a hop**, and two guards never share a stop.

Two guards start pinned to the jewel rooms, and the rooms they leave go stale fast - so the solver is always weighing a door against a noise, and the player who reads its footprints knows exactly which gap it just priced in.

## The lesson

ENTER on the title runs three short steps on the live solver:

| 1 · Pin | 2 · Two coins | 3 · Pin and pull |
|---|---|---|
| ![A coin on B's own door pins him there](artifacts/2-pin.png) | ![Both door guards pinned, C three hops away](artifacts/4-pull.png) | ![The Vault heist: three coins against the watch](artifacts/6-free.png) |
| The obvious throw, at B's door, pays him more than his room: he stays exactly where he is. | One coin is never enough - whoever stays free covers for him. Pin both door guards and C is three hops from the emerald: the room stands open. | The diamond: pin B and C where they stand, pull A with the third coin, and beat the timer on his footprints. |

After the lesson, the full heist starts with both jewels and three coins. F on the title skips the lesson.

## Play on Linux x86-64

With Rust and Godot 4.7 installed, run `./play`. Set `GODOT_BIN` if Godot is not on PATH. The packaged build runs with `./last-look/LastLook`.

| Control | Action |
|---|---|
| Enter | Start the lesson, continue, retry |
| F | Full heist from the title |
| WASD / arrows | Move |
| Hold E | Lift a jewel; at the street door, leave with the bag |
| Click anywhere | Throw a coin there - in range, not behind a wall |
| Tab, then Space | Cycle a suggested spot and throw with the keyboard |
| H | What SolverForge sees: room pays, staleness, coin values, plan cost |
| Escape / R / M | Pause, restart, mute |

Solid arrows are guards walking, with their arrival timer; a dashed ghost is the plan that just faded. The ring around a checkpoint fills as its room goes stale. Being seen for a third of a second, or touched, ends the run.

## Tests

- `cargo test --release --locked`: the lesson's situations solve as intended, and SolverForge reaches the exhaustive-search optimum on 120 random nights.
- `godot --headless --path . --script tests/heist.gd` (after `./play` has imported the project): proves both jewels are unreachable without coins, exercises TAB+SPACE and free clicks, replays each trick with and without its coins on identical routes (escape against caught), and covers the whole lesson.
- `tools/package` builds the Linux archive with the native library and notices; it needs matching Godot export templates.

Code: Apache-2.0. The shared geometry keeps the Grim Delver MIT notice. Kenney and Lucide notices are in `assets/`. Cordelia is a SolverForge character; her overhead sprite was drawn for this game.
