# Cordelia

Original Cordelia expression portraits from SolverForge/solverforge-demoscene, `valbondione_14/assets`, revision `7850a66`. Converted the original PPMs to PNG, keying the backing color to transparency. The overhead player art is original to Last Look. These portraits are SolverForge character assets, not part of the Kenney pack.

The concern and humor frames are the approved dark-mode states from the
SolverForge brand direction (`assets/dark/cordelia-concern.png`,
`cordelia-humor.png`), center-cropped to the 272x272 portrait framing used by
the other states.


## overhead.png (playable floor sprite)
Generated with image_generate (openai gpt-image-2-medium, request ea6d3455-aef9-4753-990f-97fdbdecc2ca,
2026-12-10) from three references: the approved Cordelia ink expression atlas and ink key composition
(solverforge-brand-direction) and the approved Valbondione Cordelia game sprite (valbondione_14/assets/sprites,
CC-BY-4.0 as noted above) as the game-sprite register anchor. Magenta field keyed to alpha with ImageMagick,
trimmed and squared to 96x96. Drawn rotated by facing in gallery.gd at 50 px; facial detail is not expected at
this scale, identity is carried by the silver high ponytail, the black circuit clip at the tie and the
black leather moto jacket.
The striding frame (overhead-walk.png, imagegen request 6de196b5-931a-45f3-b966-ee27118ee676) is an edit of
the same source image, posed with a real pedestrian-overhead photograph (Wikimedia Commons, "Walking in the
Warehouse District, New Orleans, seen from above") as the walking-anatomy reference; keyed and squared the
same way. gallery.gd alternates the two frames on the gait phase with a bob, a lean and a painted shadow.
