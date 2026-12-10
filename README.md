# Last Look

Cordelia is in a museum after hours. Two jewels, two guarded doors, a few coins. The night watch is planned by SolverForge, and the only way in is to make it plan the door open.

## What SolverForge decides

Every 3 seconds SolverForge re-plans all three guards at once. Each guard either holds its post or walks to a linked one. Two guards never share or swap a post. Every post is worth points, and the plan that collects the most wins:

- **Vault door: 30. Emerald door: 20.** A and B stand in those doorways, so a quiet watch never opens them. A test proves neither jewel can be reached while they hold.
- **Rotunda posts:** one point per beat nobody has checked them. That is what keeps guard C patrolling.
- **A coin: +100** on the stud it lands on.
- **Walking: −2** per guard that moves.

The numbers are painted on the floor, and the plan card shows SolverForge's next orders, their score and the runner-up it rejected. Throwing a coin re-plans the watch at once.

## The lesson

ENTER on the title runs three short steps on the live solver:

| 1 · Pin | 2 · Handoff | 3 · Pin and pull |
|---|---|---|
| ![A coin on B's own door pins him there](artifacts/lesson-1-pin.png) | ![A walks to the coin; B leaves his door to cover the Vault](artifacts/lesson-2-handoff.png) | ![B is pinned, A is pulled away, nobody covers the Vault](artifacts/lesson-3-vault.png) |
| The obvious throw, at B's door, earns him 120 for holding it. The door stays shut. | A coin next to the Vault draws A. Predict who covers the Vault, then use the door B leaves. | Pin B and pull A in the same beat. The Vault stands empty until the pin wears off. |

![Predict step: who will stand in the Vault doorway next?](artifacts/lesson-2-predict.png)

After the lesson, the full heist starts with both jewels and three coins. F on the title skips the lesson.

## Play on Linux x86-64

With Rust and Godot 4.7 installed, run `./play`. Set `GODOT_BIN` if Godot is not on PATH. The packaged build runs with `./last-look/LastLook`.

| Control | Action |
|---|---|
| Enter | Start the lesson, continue, retry |
| F | Full heist from the title |
| WASD / arrows | Move |
| Hold E | Lift a jewel; at the street door, leave with the bag |
| Click a brass stud | Throw a coin there (in range, not behind a wall) |
| Tab, then Space | Select a stud and throw with the keyboard |
| 1 to 4 | Answer the lesson's prediction |
| H | Hide or show the plan card |
| Escape / R / M | Pause, restart, mute |

Solid arrows are guards walking now; dashed arrows are their next orders. Being seen for a third of a second, or touched, ends the run.

## Tests

- `cargo test --release --locked`: the lesson's four situations solve as intended, and SolverForge reaches the exhaustive-search optimum on 200 random nights.
- `godot --headless --path . --script tests/heist.gd` (after `./play` has imported the project): proves both jewels are unreachable without coins, checks the controls, plays each trick twice on the same route (with the coin Cordelia escapes, without it she is caught), and walks through the whole lesson.
- `tools/package` builds the Linux archive with the native library and notices; it needs matching Godot export templates.

Code: Apache-2.0. The shared geometry keeps the Grim Delver MIT notice. Kenney and Lucide notices are in `assets/`. Cordelia is a SolverForge character; her overhead sprite was drawn for this game.
