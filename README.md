# Last Look

Cordelia has two coins and a clear view of three jewels. The Glass Wing's night watch moves as a team. Distract one guard and watch who takes their place. Make it back to the street with your haul.

![The Glass Wing](artifacts/opening.jpg)

## Play on Linux x86-64

With Rust and Godot 4.7 installed, run `./play`. Set `GODOT_BIN` to the Godot executable if it is not on PATH. The first launch builds the native SolverForge extension. An exported package runs directly via `./LastLook`.

| Control | Action |
|---|---|
| Enter | Begin or retry |
| WASD / arrows | Move |
| Hold E | Lift a nearby jewel; use at the south exit to bank the bag |
| Click a brass stud | Throw a coin if close enough and unobstructed |
| Tab, then Space | Select a stud and throw via keyboard |
| Escape / R / M | Pause, restart, mute |

Solid tracks mark committed movement. Dots show a possible next patrol. Glass cases block movement, tall partitions also block sight. Get spotted or touch a guard and you lose the bag.

## Build and verification

`cargo test --release --locked` exercises the native watch. After `./play` has built and imported the project, `godot --headless --path . --script tests/heist.gd` exercises extraction, distraction, capture and restart. `tools/package` produces a portable Linux archive with the native library and notices; it requires matching Godot export templates.

[Design and acceptance targets](IMPLEMENTATION.md). Code: Apache-2.0; shared geometry retains the Grim Delver MIT notice. Kenney and Lucide notices are in `assets/`. Cordelia is a SolverForge character; her overhead player sprite was drawn for this game.
