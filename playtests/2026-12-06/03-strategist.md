# Playtest review: The Strategist
**Score:** 4/10 · **Played:** ~3.3 min of game time (time_scale 3x) · **Outcome:** unfinished. Both Foundries at full HP (1500/1500) when I stopped. My economy had collapsed, my Constructor was dead, and my Factory was under attack (547/1000 HP).

## Summary
The opening is readable and quick to set up: the Foundry deploys with one key, Harvesters and the Factory come out on time, and the build panel shows costs and locks clearly. The macro game falls apart fast, though. The ON MAP counter went 520 → 430 → 160 → 20 → 0 between about 0:30 and 1:45, so the whole scrap economy is spent before the mid-game starts. Once it hits zero, there is nothing left to build with except the banked scrap and wreck drops, so the Tech Center (100) and the Constructor I had just built never really got a chance. Red's commander stripped the map at the same rate and raided my Harvesters and Constructor, which were both easy to reach.

## What worked / was fun
- Foundry deploy (select + H) is one key and immediate. The "Foundry deployed" banner and the build-panel footer hints are clear.
- The build panel is informative: costs are on every line, the Factory locks show "needs Tech Center", and "Not enough scrap" appears when you can't afford something. The tech gate (Light/Heavy/Artillery before Tech Center, Rocket/Assault after) reads as a real decision point.
- The Tips are useful for a first game (Factory rolls out packed, Constructor builds Tech Center with T, wrecks drop their cost, ON MAP runs out).
- Harvesters keep working on their own, which is good for a passive economy view.
- Once the Factory is up, its rollout ("Deploying 45%") and queue are visible in the panel and over the building.

## What frustrated me
- **The map runs dry at about 1:45.** ON MAP fell to 0 while the Factory was still deploying. Scrap income ends almost entirely, so the match becomes a race for the banked stock plus wrecks. I could not see any way to reach a mid-game army with the starting field, and I did not find a second expansion or any scrap I could claim. If that is intended, the game should say so early; as it is, it looks like a bug.
- **Build choices don't feel meaningful.** With ON MAP at 0, the decisions were: spend scrap on a Tech Center or a light tank. There was no real trade-off between economy and army because the economy was gone.
- **Constructor is fragile.** My Constructor (90 HP at first) was reduced to 6 HP and died while I was trying to order it home. It was sitting next to the front line with no escort. Its build order also got lost: the Tech Center ghost was placed at 105 scrap, scrap dropped to 10, and when I checked later the Tech Center was not in the unit list. I could not tell whether the site was cancelled, finished, or destroyed.
- **Constructor cost shows "00"** in the Foundry panel (and in the Factory panel). Either the cost is really 0 or it is a display bug; a player can't tell which.
- **Red's commander is a competent raider.** It sent a tank and a Scout at my Harvesters and Constructor almost immediately, while keeping its own Harvesters alive. It also out-expanded me on the map.
- **Army control through the eval tool is slow**, so I did not get a real army fight. My single Light Tank (100 HP) took damage defending the base and I could not micro it well. This is partly a tool limit, not a game problem.

## Bugs
1. **Constructor build order lost (possible).** Placed the Tech Center (order_here, E) at mouse (-1640, 170) with 105 scrap; scrap dropped to 10. Afterward the Tech Center did not appear among units in the group list, and no completed building was visible. Expected: a Tech Center construction site that either completes or stays visible. Repro: Foundry deployed, build 1 Harvester, build 5 Factory, wait for Constructor, select Constructor, press T, E.
2. **Possibly wrong cost display.** Constructor shows "00" in the Foundry and Factory build panels. Expected: a real cost, or no cost if it is free.
3. **Scrap ON MAP drains to 0 by about 1:45 and does not come back.** Not a crash, but I could not find any remaining scrap to gather. If this is not intended, it is a bug in field generation or depletion.

## Suggestions (ranked)
1. **Make the scrap pool last longer, or add a second source.** Right now the economy is gone before the Factory is up. Either increase the field totals, slow depletion, or add secondary fields that Harvesters can reach in the mid-game. This is the single biggest problem for a strategist.
2. **Show the scrap timeline.** An ON MAP projection ("~1 min of scrap left") or a warning when it drops under about 200 would let players plan a tech path or an expansion before it's too late.
3. **Protect the Constructor.** Make it harder to lose, for example by letting it retreat faster, or by making Red's raid visible earlier (the "Base under attack" banner came too late to save it).
4. **Fix or explain the Constructor's "00" cost,** and show the Tech Center's status (building %, cancelled, or done) in the Constructor's panel.
5. **Make the Tech Center cost worth it.** Right now it costs 100 and unlocks only Rocket/Assault. Consider a faster unlock path or an early mid-game unit, so early scrap is not all spent on the Factory.

## Session log
- 0:00 Started game, time_scale 3. Scrap 60, ON MAP 520, Red already had Harvesters, Sentries and a Scout.
- 0:18 Deployed Foundry (select + H). Scrap rising.
- ~0:40 Queued 2 Harvesters (40 each). Blue Harvesters out and gathering.
- 1:01 Scrap 70, ON MAP 160. Red had 3 Harvesters, 2 Sentries, a Scout.
- 1:28 Factory building (80). ON MAP 20. Factory 26%.
- 1:48 Factory built. ON MAP 0. Constructor queued at 50%. "Base under attack" banner.
- 2:00 Factory deploying. Harvesters under attack at the west edge.
- 2:23 Constructor selected, Tech Center placed at (-1640, 170) for 100 scrap. Scrap 10 after placement.
- 2:40 Tech Center not visible in the unit list. Constructor at 6 HP.
- 3:18 Constructor dead (units 5). Sent it to Foundry first, too late. Factory at 547/1000 HP, Light Tank queued at 47%.
- ~3:25 Stopped game. Both Foundries at 1500/1500.
