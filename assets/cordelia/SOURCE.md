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
The two striding frames (overhead-walk.png, imagegen request 180d1553-4c80-4a5d-ab57-2e0be5f03cb2;
overhead-walk2.png, imagegen request 7fbe5446-756c-418d-9fef-af1fbcdaf291) are edits of the same source
image, posed with a real pedestrian-overhead photograph (Wikimedia Commons, "Walking in the Warehouse
District, New Orleans, seen from above") as the walking-anatomy reference; keyed (flood-fill alpha for the
charcoal field) and squared the same way, aligned by body centroid. The strides sit on opposite diagonals -
one fist breaking the outline upper-right, the other lower-left - so the cycle alternates arms and legs
contralaterally. gallery.gd cycles gather, stride, gather, opposite stride on the gait phase with a bob, a
lean and a painted shadow.
