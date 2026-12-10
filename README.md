<p align="center">
  <img src="docs/media/logo.png" alt="BZTOP: hovertank command, seen from the top" width="820">
</p>

<p align="center"><b>Drive the tank. Command the army. Fight for every piece of scrap.</b></p>

BZTOP is a hovertank action-strategy game, a love letter to *Battlezone* (1998) seen from the top. You are one pilot in one hovertank, and you are also the commander. You fight at the front with your own guns while your Foundry builds, your Harvesters haul scrap home and your squads wait for orders. There is no separate strategy screen: you command from the driver's seat.

It is built in Godot 4.7, and everything in it is original: units, art, sound and story.

## You are the tank

<p align="center"><img src="docs/media/combat.gif" alt="A hovertank and two allies fight off a Brood pack on a plateau" width="720"></p>

WASD drives, the mouse aims the turret, and the left and right buttons fire the cannon and the machine gun. Hovertanks slide and drift, so you circle-strafe, boost out of trouble and take the high ground: shots reach 20% further from above. You can swap to a mortar, lay mines, and grab scrap by driving over it.

## You are the commander

<p align="center"><img src="docs/media/command.gif" alt="Q selects the squad around the player, E sends it at the enemy line, rockets fly" width="720"></p>

Q gathers the units around you and E sends them wherever the cursor points: to move, or to attack. Then you lead the push yourself. Your Foundry deploys where you choose and builds Harvesters, scouts and Factories. Factories build Light, Heavy, Rocket and Assault Tanks and Artillery, and a Constructor raises Gun Towers, Silos and a Tech Center in the field. The enemy commander plays by the same rules on three difficulties: it scouts, raids your Harvesters, builds up and attacks in waves.

## Scrap is war

There is only so much scrap on the map, and the fields never grow back. Every tank you lose is scrap on the ground for whoever holds the field. Harvesters are the economy and the first thing the enemy hunts. Terrain matters too: cliffs block the way, slopes slow you down, swamps throw off your aim, and the high ground sees and shoots further. Fog of war hides what your team can't see.

## First Contact: the Brood

<p align="center"><img src="docs/media/brood.gif" alt="Tanks attack the Hive Core and a swarm of Skitters pours out of it" width="720"></p>

Survey Team Four stopped reporting. The campaign, *First Contact*, starts as a salvage job against "claim-jumpers" and ends at the Hive. Across four missions, with radio chatter from Colonel Varga and Sergeant Mirek, you escort a Harvester into an ambush, dig in against waves and burn Spawning Pits faster than they grow. The Brood are born of scrap and eat it: their Gorgers graze your fields and carry the scrap home to hatch more of them. Kill the Gorgers on the way.

## Climb out, climb in

<p align="center"><img src="docs/media/cockpit.gif" alt="The cockpit view: Brood and allied tanks on a moonlit plain, with the vector HUD" width="720"></p>

Press Space and you are a pilot on foot with a rifle. Shoot an enemy driver through the hatch and the tank is yours to steal, disguised in the enemy's colours until you open fire. Press Y for the first-person view, on foot or from the cockpit.

## What's in it

- **Skirmish** against the AI commander on two maps, *Shattered Basin* (large) and *The Crossing* (small), with three difficulties and adjustable rules: friendly fire, fog of war and the salvage multiplier.
- **Campaign** *First Contact*: four missions against the Brood.
- **Tutorial**: four short missions, from driving to stealing a tank.
- **Online 1v1** (experimental): peer to peer with no game server. You connect by swapping codes through any chat app.
- **Your colours**: pick your team's paint, and every sprite is recoloured live.
- **Made by code**: the pixel art is drawn from part lists by a script, and every sound is synthesized when the game starts. The game ships no audio files.

## Play it

There is no packaged release yet. To play:

1. Install [Godot 4.7](https://godotengine.org/).
2. Clone this repository and open its folder in Godot. The Godot project and its save folder still use the working title, SCRAPFRONT.
3. Press **F5**. Start with **TUTORIAL**, or go straight to **CAMPAIGN**.

| Action | Input |
|---|---|
| Drive / boost | W A S D / Shift |
| Aim / fire cannon / fire machine gun | Mouse / LMB / RMB |
| Select your units nearby / order at the cursor | Q / E |
| Follow me / hold / return to base | F / H / G |
| Build at the Foundry or Factory | 1 – 5 (Tab switches building) |
| Get out / get in (any team's empty vehicle) | Space |
| First person on/off | Y |
| Pause | P |

The full list of controls is in [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md#controls).

## Status

BZTOP is early and playable: skirmish, the tutorial, the first campaign and online 1v1 all work end to end. The Brood art is a placeholder. A second human faction and its campaign are being designed ([docs/design/factions.md](docs/design/factions.md)).

## For developers

- [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md): running, releases, architecture, modules and conventions.
- [docs/design/](docs/design/): the campaign and faction design documents.
- `tools/`: the map, art and logo generators (`tools/make_logo.py` draws the logo above).

Fonts: IBM Plex Mono and IBM Plex Sans Condensed (SIL Open Font License).
