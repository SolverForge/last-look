# Last Look

<img src="assets/mascot/mascot.png" width="220" align="right" alt="The Last Look watchman: a museum guard whose face is the gold coin you throw">

Cordelia is in a museum after hours. Two jewels, two guarded doors, ten coins. The night watch is planned by SolverForge, and the only way in is to make it plan the door open.

![48 seconds of the evidence beat: the coin moves the watch, the watch learns, and the door Cordelia opened is closed behind her](https://github.com/SolverForge/last-look/releases/download/v0.1.6/last-look-busted.mp4)

![Seed Round: Cordelia works the main hall while the watch holds its posts](artifacts/practice-heist.png)

## What SolverForge decides

Every 3 seconds SolverForge re-plans all three guards at once, choosing the plan worth the most points. Each guard walks to one stop - a checkpoint or a coin he heard land:

- **Rooms go stale.** Entering a room pays its weight times the beats since anyone was last seen there: the Vault 14, the Emerald room 11, the main hall and rotunda 2 each. The guards always weigh the room that has waited the longest.
- **A coin is worth 60, 40, then 20** on three beats. Whoever can reach it cheapest walks for it; guards more than two hops away, or out of earshot, never consider it at all.
- **A found coin is evidence.** The guard who reaches it bags it and radios it in: that room draws extra watch for the rest of the run and every later coin pays half, because the watch no longer buys a sound on faith. Luring the guards out of the room you are robbing closes the door behind you.
- **Walking costs a point a hop**, and two guards never share a stop.

Two guards start pinned to the jewel rooms, and the rooms they leave go stale fast - so the solver is always weighing a door against a noise.

## Play

Run `./play` with Godot 4.7 and Rust installed, or launch `LastLook` from the extracted Linux package (`make install` puts it on your PATH). Windows: run the MSI installer from the release page — it installs the game with a Start Menu shortcut and its own icon. The default window is 1920×1080.

**Practice** puts Cordelia beside the west gallery with ten coins. Press Shift to sneak, then click the suggested landing spot or choose your own. The doorway cue watches the guards themselves: wait until the guard moves and the cones clear, cross with WASD, hold E at the emerald, then return to the street. **Start heist** drops the cues and starts you already sneaking.

**Shift toggles stealth.** Running is faster. Your heels echo on the marble, nearby guards turn toward the last step they actually heard, and the faint area around each guard shows where they can spot a runner even outside their cone. Walls block sight and footfall alerts. Sneaking quiets Cordelia’s steps and removes that near-field visibility; crossing a cone or touching a guard is still dangerous. Her portrait and stance change with the toggle.

![The runway picker: ten, seven or five coins, easiest first](artifacts/difficulty.png)

![Aiming the first throw from the west hall](artifacts/practice-aim.png)

The first screenshot shows the cyan guard out of the doorway. Wait too long and the watch can close it again, as in the frame below. The extra coins let you make another opening.

![Sneak past the watch: caught in the cone, Shift breaks the stare](artifacts/practice-recovery.png)

Footsteps turn heads; coins change assignments. The watch can track three coin sounds at once. A fourth replaces the oldest, so ten throws give you room to recover rather than ten simultaneous distractions.

Move with WASD or the arrows. Aim with the mouse and click to throw; a crossed landing ring means the throw is blocked. Tab and Space provide a keyboard alternative. Hold E beside a jewel to lift it, then use E at the street exit. Escape pauses. Music and effects have separate volume settings under Sound.

## Verification

- `cargo test --release --locked` compares watch assignments against exhaustive search on seeded nights.
- `godot --headless --path . --script tests/heist.gd` exercises both theft routes with and without a decoy, plus mouse and keyboard throws.
- `tools/package` builds the Linux archive with the native library and notices; it needs matching Godot export templates.

Code: Apache-2.0. Shared geometry retains the Grim Delver MIT notice. Asset notices are in `assets/`. Cordelia is a SolverForge character; her overhead sprite was drawn for this game.
