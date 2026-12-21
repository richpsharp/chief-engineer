# Morrow artwork

## Ship view

`morrow.svg` is the original hull drawing. Its 1440 × 900 view box uses the same coordinates as the simulation’s cutaway. The hull, bridge, deck plates, bulkheads, lift and docking socket are separate SVG groups. Keep the background transparent.

In Open Yard, `scripts/yard/blueprint.gd` draws the elevation. Shared symbols live in `scripts/yard/drawing.gd` and top-down variants in `scripts/yard/plan.gd`. The game places each at the centre of its footprint in `ships/morrow_yard.gd`. Change `MANIFEST` to rearrange the initial fit. The usable spans, floor heights, beam, equipment depths and exterior clearance data live in the same file. They need to follow any structural change to the SVG.

## Mission board

`scripts/yard/mission_art.gd` draws the four destination scenes at 292 × 74 pixels. To replace one, put a PNG named `ferry.png`, `freight.png`, `rescue.png` or `rush.png` in `assets/derelict/missions/` and reopen the yard. The board scales the image to 876 × 222 with nearest-neighbor sampling. Leave the left 40% dark for the route text. Keep the lettering in the game so the art can be reused.

## Archived shift

The earlier shift draws its machinery, deck cuts, live service lines and lettering in `scripts/derelict/section.gd`.

To move a fixed fitting, update its drawing and the corresponding hit rectangle in `Section.ZONES`. To change usable space, update `BAYS` and `PLATES` in `scripts/derelict/refit.gd` and check the starting equipment positions. The movable parts use their bottom-left point as an anchor. The drawing does not determine collision geometry.

## Archived engine room

The local room uses a 480 × 258 pixel canvas. Replace the PNGs in place to change the art. Each entry in `layers.json` gives the left edge, top, width and height of a layer in native pixels. The deck is the background. Pipework and individual machines are transparent overlays. Preserve the fittings’ test points and moving shafts or adjust their corresponding coordinates in `scripts/derelict/room.gd`. Its `SITES` table holds hit rectangles, walking targets and inspection points.

`engineer.png` contains eight 24 × 36 frames in one horizontal strip. Use an idle frame, four walking poses, two work poses and a rear view, in that order. The renderer mirrors the strip when the engineer faces left.

`industrial.png` is the packed 18 × 18 pixel atlas from [Pixel Platformer Industrial Expansion](https://kenney.nl/assets/pixel-platformer-industrial-expansion) by Kenney, version 1.0. The [CC0 dedication](Kenney-License.txt) is included. The game draws individual cells for beams, pipes, fixtures and signs, tinting some at runtime. The atlas itself is unchanged.
