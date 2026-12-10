# Last Look

Cordelia has two coins and a clear view of three jewels. The Glass Wing's night watch is planned as a team by SolverForge: every beat it re-solves which posts each guard visits, weighing how long each post has gone unchecked and any noise it heard. Distract one guard and the solver moves another to cover the gap. That second move is your way in.

The game opens with a lesson. Press **Space**, predict who covers the west case once your coin lands, and watch the watch replan: dashes are the old orders, arrows the new ones. Then take the black diamond through the door the solver just opened.

| Predict | Replan | Exploit |
|---|---|---|
| ![Predict](artifacts/lesson-predict.png) | ![Reveal](artifacts/lesson-reveal.png) | ![Play](artifacts/lesson-play.png) |

## Play on Linux x86-64

With Rust and Godot 4.7 installed, run `./play`. Set `GODOT_BIN` to the Godot executable if it is not on PATH. The first launch builds the native SolverForge extension. An exported package runs directly via `./LastLook`.

| Control | Action |
|---|---|
| Space | Start the lesson (title screen) |
| 1 / 2 / 3 | Predict which guard covers the gap |
| Q (hold) | Compare old and new orders |
| Enter | Free heist, continue, or retry |
| WASD / arrows | Move |
| Hold E | Lift a nearby jewel; use at the north fire exit to bank the bag |
| Click a brass stud | Throw a coin if close enough and unobstructed |
| Tab, then Space | Select a stud and throw via keyboard |
| Escape / R / M | Pause, restart, mute |

Solid tracks mark committed movement. Dots show a possible next patrol. Glass cases block movement, tall partitions also block sight. Get spotted or touch a guard and you lose the bag.

## Build and verification

`cargo test --release --locked` exercises the native watch. After `./play` has built and imported the project, `godot --headless --path . --script tests/heist.gd` plays the same route twice from the same opening: with the coin Cordelia escapes with the black diamond, without it guard B catches her at the north door. `tools/package` produces a portable Linux archive with the native library and notices; it requires matching Godot export templates.

[Design and acceptance targets](IMPLEMENTATION.md). Code: Apache-2.0; shared geometry retains the Grim Delver MIT notice. Kenney and Lucide notices are in `assets/`. Cordelia is a SolverForge character; her overhead player sprite was drawn for this game.