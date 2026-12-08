# Style

Decided with the owner over six review rounds. Change it only when he asks.

## The look

Military retro-futurism: cold-war hardware, gritty salvage, night. Pixel art that should never feel too digital.

- **Pixel size.** The world is drawn at 640x360. At 1080p each art pixel is 3x3 screen pixels. One art pixel is 1.8 game px in the 1152x648 layout.
- **Colour.** One five-step ramp per material, shadows cool, highlights warm (`scripts/sfgfx/palette.py`). Never average or blend colours in a sprite.
- **Outline.** Near-black on the shaded side, soft on the lit side.
- **Shading.** Irregular grain, never a regular checker pattern. Paint is dirty and chipped. The ground grid is wobbly and broken.
- **Light.** The sun is fixed at the upper left, so every heading is a separate drawing. Lift fans glow in team colour and light the ground. Headlights are warm cones.
- **Teams.** Blue is the player in single player, red is the enemy.

## Three screen effects

| Effect | Where | Why |
|---|---|---|
| Tired Tube | top-down view | you command through an old console |
| Field Glass | cockpit and on foot | you look through scratched glass |
| Bad Feed | only when something is wrong: heavy damage, jamming, losing a unit | tiring if it stays on |

The owner approved the strength at 1.0. This replaces the older "no CRT overlay over a match" rule, but the effects need an off switch in the options. Never bend the picture: clicks must land where they look. HUD text and markers stay sharp, drawn above the effects.

## Two looks kept for later

These are guidelines, not existing mechanics. Don't build the mechanics unless asked.

- **Scanner** (`export --scanner`): what a scanner would show beyond normal sight. Friends green, enemies amber, scrap white.
- **Target camera** (`camera`): the smooth render, for a target camera, briefings and unit cards.

## Interface

The HUD keeps the existing system: `HudTheme`, phosphor green and amber, IBM Plex Mono and Plex Sans Condensed, cut-corner panels. Restyle it through the shared theme classes.

## Originality

Evoke 90s hovertank games, phosphor terminals and riveted instrument panels. Never copy their names, logos, fonts, models, sounds, layouts or unit designs.

## Already rejected

Flat outlined vector art, printed field-manual look, full wireframe, contour-map scan, plain daylight realism. Don't bring these back as the main look.
