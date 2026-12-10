# Last Look

Cordelia is in a museum after hours. Two jewels, two guarded doors, a few coins. The night watch is planned by SolverForge, and the only way in is to make it plan the door open.

## What SolverForge decides

Every 3 seconds SolverForge re-plans all three guards at once, choosing the plan worth the most points. Each guard walks to one stop - a checkpoint or a coin he heard land:

- **Rooms go stale.** Entering a room pays its weight times the beats since anyone was last seen there: the Vault 14, the Emerald room 11, the main hall and rotunda 2 each. The guards always weigh the room that has waited the longest.
- **A coin is worth 60, 40, then 20** on three beats. Whoever can reach it cheapest walks for it; guards more than two hops away, or out of earshot, never consider it at all.
- **Walking costs a point a hop**, and two guards never share a stop.

Two guards start pinned to the jewel rooms, and the rooms they leave go stale fast - so the solver is always weighing a door against a noise, and the player who reads its footprints knows exactly which gap it just priced in.

## Play

Run `./play` with Godot 4.7 and Rust installed, or launch `LastLook` from the extracted Linux package. The default window is 1920×1080.

**Start heist** enters the gallery. **Practice** starts near the west door with a suggested throw; the watch and your coins follow the same rules in both modes. Watch the coloured footprints: each trail belongs to the guard wearing that colour. When the coin lands, look at the other guards too. A guard may cover a door someone else left.

Move with WASD or the arrows. Aim with the mouse and click to throw; a crossed landing ring means the throw is blocked. Tab and Space provide a keyboard alternative. Hold E beside a jewel to lift it, then use E at the street exit. Escape pauses. Music and effects have separate volume settings under Sound.

## Verification

- `cargo test --release --locked` compares watch assignments against exhaustive search on seeded nights.
- `godot --headless --path . --script tests/heist.gd` exercises both theft routes with and without a decoy, plus mouse and keyboard throws.
- `tools/package` builds the Linux archive with the native library and notices; it needs matching Godot export templates.

Code: Apache-2.0. Shared geometry retains the Grim Delver MIT notice. Asset notices are in `assets/`. Cordelia is a SolverForge character; her overhead sprite was drawn for this game.
