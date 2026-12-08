# SCRAPFRONT building rules

Same army, same salvage, so everything in `ship-rules.md` about colour, light and repairs applies here too. These are the differences.

## 1. The middle says the job

Put the working part in the centre, out in the open, as if the roof came off. Finish this sentence first: "In the middle you can see ___, so it must ___."

| Building | In the middle | Outline |
|---|---|---|
| Foundry | glowing furnace, ingots cooling, ramp in front | round, four corner fans, the biggest of all |
| Factory | half-built tank under a gantry | long, ramp in front |
| Gun Tower | twin guns | hexagon |
| Scrap Silo | open bins of scrap | three lobes |
| Tech Center | green crew dome, huge dish off one corner | block with a round ear, aerials |
| Repair Depot | empty dock with two arms over it | square, open in front |
| Mine | one warning light | tiny, four prongs |
| Power Plant (example only) | bare glowing coil | octagon, cables off one side |

## 2. Fixed or mobile must be obvious

- **Fixed** buildings sit on a cast concrete pad. No headlights, no exhaust. Any fans are small, dark cooling fans.
- **Mobile** buildings have four big lift fans at the corners, exhausts behind, and two forms:
  - **Packed:** fans lit in team colour, headlights on, everything folded and shut.
  - **Deployed:** fans dark, roof open, work going on, warm light spilling out in front.

Keep the two forms recognisable as the same machine: same deck shape, same rusty exhaust, same odd fan. The Foundry's ramp folds up onto its nose.

## 3. The front must read from any direction

+X is the front: where units come out or drive in. Mark it with a ramp, floor arrows or rows of small lights, and let warm light spill onto the ground there.

The Foundry and Factory can deploy facing any way, so both forms are exported in 32 headings. Later the player may choose the direction by hand. That's not a mechanic yet, but design for it: look at `sf.py card` and make sure you can point to the front in every heading. Check that nothing important hides behind a gantry or chimney from any side.

## 4. Uneven, like the ships

One rusty plate or bin among the good ones, one oversized part, and clutter on one side only: barrels, spare gun barrels, a tarp, cables.

## 5. Whose is it?

Team colour goes on roofs and edge plates, with team light on the ground around the base. Never on tools, bins or furnaces. A player should know the owner without selecting it.

## 6. Size

Buildings are bigger than any tank, except mines. Current widths in game px: Gun Tower about 60, Silo, Tech Center and Depot about 80, Factory about 120, Foundry about 137. The Foundry is always a little bigger than the Factory, because losing it loses the game. Absolute sizes are provisional until set in the game.

Heights: pad 4, deck 12, walls 17-28, chimneys and gantries 40 or more.

## 7. Check it

`sf.py check KEY` measures:

| Check | Pass |
|---|---|
| Outline overlap with the closest other building | 85% or less |
| Team colour, paint and lights together | 10-32% |
| Rust | 3-12% |
| Yellow stripes | 10% or less |

Mines are exempt. Then run `sf.py base` and look:

- Can you name every building at game size in a second?
- Can you tell whose it is?
- Can you tell packed from deployed?
- Does the busiest building still leave the tanks in front of it readable?
