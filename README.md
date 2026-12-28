<p align="center">
  <img src="docs/media/logo.png" alt="BZTOP: a hovertank action-RTS, seen from the top" width="820">
</p>

<p align="center"><b>Drive the tank. Command the army. Fight for every piece of scrap.</b></p>

<p align="center"><i>Early build: <a href="https://omerongus.github.io/bztop/">play it in your browser</a>, or from source with Godot 4.8 (<a href="#play-it">below</a>).</i></p>

BZTOP takes the idea of *Battlezone* (1998), one pilot in one hovertank who is also the commander, and plays it from the top. It is a hovertank action-strategy game. You fight at the front with your own guns while your Foundry builds, your Harvesters haul scrap home and your squads wait for orders. There is no separate strategy screen: you command from the driver's seat.

Every sprite is drawn by code and every sound is synthesized when the game starts.

## You are the tank

<p align="center"><img src="docs/media/combat.gif" alt="Your hovertank circle-strafes a Brood pack and guns it down" width="720"></p>

WASD drives, the mouse aims the turret, and the left and right buttons fire the cannon and the machine gun. Hovertanks slide and drift, so you circle-strafe, boost out of trouble and take the high ground, which sees and shoots further. Swap the machine gun for a mortar, drop mines behind you, and grab scrap by driving over it.

## You are the commander

<p align="center"><img src="docs/media/command.gif" alt="Q selects the squad around the player, E sends it at the enemy line, rockets fly" width="720"></p>

Q gathers the units around you and E sends them wherever the cursor points. Then you lead the push yourself. Your Foundry deploys where you choose and builds Harvesters and Factories, Factories build the tanks, and a Constructor raises towers and silos in the field. The enemy commander plays by the same rules on three difficulties: it scouts, raids your Harvesters and attacks in waves.

## Scrap is war

Scrap never grows back, so every fight is about who keeps the field. Every wreck is a prize, and the Harvesters that carry it home are the first thing the enemy hunts. Lose them and your army stops growing. The ground fights too: cliffs block the way, slopes slow you down, swamps throw off your aim, and fog of war hides what your team can't see.

## First Contact: the Brood

<p align="center"><img src="docs/media/brood.gif" alt="Tanks attack the Hive Core and a swarm of Skitters pours out of it at them" width="720"></p>

Shoot the Hive and it spits Skitters by the dozen. They swarm, they bite, and they do not stop. The Brood are born of scrap and eat it: their Gorgers graze your fields and carry the scrap home, and every load hatches more of them. Kill the Gorgers before they feed the pits.

The campaign, *First Contact*, starts as a salvage job. Survey Team Four has stopped reporting, and Colonel Varga sends you and Sergeant Mirek to look for them. Across four missions you escort a Harvester into an ambush, dig in against the waves, burn Spawning Pits faster than they grow and finally break the Hive.

## Climb out, climb in

Snipe an enemy driver through the hatch and the tank is yours, disguised in the enemy's colours until you open fire. Press Space to climb out as a pilot on foot with a rifle.

## Modes

- **Skirmish** against the AI commander on two maps, with three difficulties and your own rules: friendly fire, fog of war and how much scrap wrecks leave.
- **Campaign** *First Contact*: four missions against the Brood.
- **Endless** (new): hold a generated sector against Brood waves that never stop growing. Scrap is finite, so you live off the wrecks. How far can you get?
- **Tutorial**: four short missions, from driving to stealing a tank.
- **Online 1v1** (experimental): peer to peer with no game server. You connect by swapping codes in any chat app.
- **Your colours**: pick your team's paint, and every sprite is recoloured live.

## Play it

Skirmish, the tutorial, the campaign and online 1v1 all work end to end. A second human faction is planned ([docs/design/factions.md](docs/design/factions.md)). To play:

1. Install [Godot 4.8](https://godotengine.org/).
2. Clone this repository and open its folder in Godot.
3. Press **F5**. Start with **TUTORIAL**, or go straight to **CAMPAIGN**.

| Action | Input |
|---|---|
| Drive / boost | W A S D / Shift |
| Aim / fire cannon / fire machine gun | Mouse / LMB / RMB |
| Select your units nearby / order at the cursor | Q / E |
| Follow me / hold / return to base | F / H / G |
| Build at the Foundry or Factory | 1 – 5 (Tab switches building) |
| Get out / get in (any team's empty vehicle) | Space |
| Pause | P |

The full list of controls is in [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md#controls).

## For developers

- [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md): running, releases, architecture, modules and conventions.
- [docs/design/](docs/design/): the campaign and faction design documents.
- **BZTOP Studio**: `python3 .claude/skills/studio/scripts/studio.py page` opens one local page to work with the agents of the project (Claude Code, `uv`, `bubblewrap` and `socat` needed). Each kind of work is a module, and each module belongs to a skill with its own command line tool:
  - `.claude/skills/graphics/`: Art. The code that draws everything, with a live view of a unit, sliders and spots to mark.
  - `.claude/skills/balance/`: Balance. Automatic battles, who beats whom, replays.
  - `.claude/skills/analysis/`: Matches. Whole matches, computer against computer: length, turns, scrap, units that get stuck.
  - `.claude/skills/campaign/`: Campaign. The missions step by step, what is wrong with them, and a bot that plays them. Its agent leads a team of writers, mission designers and testers.
  - `.claude/skills/levels/`: Maps. A map from above: scrap, routes, narrow places, fairness.
  - `.claude/skills/sound/`: Sounds. Hear, measure and tune the synthesized effects.
  - `.claude/skills/tasks/`: Tasks. `TODO.md` as a list, and handing a task to an agent.
  - `.claude/skills/playtest/`: Playtest. Clips and reports of real matches.
- `tools/`: the map, art and logo generators (`tools/make_logo.py` draws the logo above).

## License

BZTOP's code and art are free software under the
[GNU General Public License](LICENSE), version 3 or later.

Third-party parts keep their own licenses: the game is built with
[Godot](https://godotengine.org/license) (MIT); the fonts are IBM Plex Mono
and IBM Plex Sans Condensed ([SIL Open Font License](assets/fonts/OFL.txt));
the add-ons carry their licenses in `addons/`.
