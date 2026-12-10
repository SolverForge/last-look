# Last Look

A standalone, one-screen contemporary museum heist. Take a jewel and leave through the street exit, or risk the patrol for another. No combat. No Trench 9 content.

[Implementation plan](IMPLEMENTATION.md) — player rules, museum layout, SolverForge patrol model, milestone gates, playtesting and Linux release.

## Engine boundary

Reuse Grim Delver’s Godot 4 + Rust GDExtension approach, movement, directional sight and wall occlusion. Keep the museum, actors, objectives and patrol model local to Last Look. A decoy reports its landing position, never the thief’s coordinates. SolverForge coordinates guard coverage; the visible next leg is committed before the player acts.

## Art sources

- `assets/kenney`: Kenney Vleugels, [Top-down Shooter](https://kenney.nl/assets/top-down-shooter), [source archive](https://opengameart.org/sites/default/files/topdown-shooter.zip). CC0; original License.txt included. Contemporary floor/wall/furniture atlas and two standing figures. No armed poses imported.
- `assets/lucide`: [Lucide](https://github.com/lucide-icons/lucide), `icons/gem.svg` and `icons/diamond.svg`, for display labels and loot indicators. Original license notices included.

The assets are staged for the first gallery. This is not yet a playable build.
