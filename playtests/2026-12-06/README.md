# Playtest 2026-12-06: five AI testers (UX/UI takeaways)

Five Claude Haiku agents played `main` at `6e13957`, after PR #28. They played one after another on the same Godot instance, through the godot-ai MCP tools, with different focuses. Their raw reviews are below. Much of what they reported came from playing badly through the tools: missed shots, getting lost, losing units, balance verdicts based on a few clumsy minutes. **This index keeps only the UX/UI observations worth acting on.**

| # | Persona | Focus | Review |
|---|---|---|---|
| 1 | Newcomer | onboarding, tips, clarity | [01-newcomer.md](01-newcomer.md) |
| 2 | Tank Ace | driving, aiming, combat feel | [02-tank-ace.md](02-tank-ace.md) |
| 3 | Strategist | economy, tech tree | [03-strategist.md](03-strategist.md) |
| 4 | Infiltrator | pilot, first person | [04-infiltrator.md](04-infiltrator.md) |
| 5 | Commander | orders, HUD | [05-commander.md](05-commander.md) |

## Onboarding and HUD text
1. **Tips follow a timer, not your progress** (1). The Factory tip appears before you have a Factory, and the on-foot tip comes when it no longer matters. Advance tips on actions, and add a "Next:" line, for example "Next: build a Harvester (1)". When scrap piles up unspent, switch it to "Spend your scrap".
2. **One key, two labels** (1). The Foundry panel says "H = deploy here" while the bottom bar says "H hold". Use one wording, or say that H on a building means deploy.
3. **Greyed build rows without a reason** (1). Locked rows say "needs X", but unaffordable rows are just grey. Add "not enough scrap" (or the amount missing) to the row.
4. **Dense key-hint bar, no controls reference** (1). Add a small controls card ("?" or in the pause menu) that explains each key in one line.
5. **Unclear what the selection bar describes** (1, 5). It says "1 selected" (the Foundry) while you drive your tank. Also, Q never includes your own tank, and nothing says so.

## Alerts and status
6. **No alert when your own tank is under fire** (5, 2). Add an alert ("Your tank is under fire") with a direction marker. On death, show what killed you.
7. **Silent unit losses** (5). Show "Scout lost" in the alert feed for your units.
8. **The pilot's life is invisible** (4). Say when your pilot dies and a new tank spawns at base ("Pilot killed: new tank at base"), and when you get out, show where the pilot is.
9. **No scrap outlook** (3). ON MAP is only a number. Warn when it gets low ("Scrap fields almost empty"), or show a rough time left.
10. **Construction-site status is hidden** (3). The Constructor's panel should show its job: building N %, cancelled, or destroyed.

## Order and combat feedback
11. **Off-screen order targets** (5). When the target is off-screen, the route runs off the edge with nothing to show where it ends. Add an arrow at the screen edge and a marker on the minimap.
12. **The FOLLOW label sits on the leader** (5). It reads as if your tank had the order. Put the label on the followers, or write "FOLLOWING YOU".
13. **A refused deploy gives no way forward** (5). "Can't deploy here: too close to rocks or buildings" (for example, a Factory right where it rolls out). Point to the nearest valid spot, or offer to drive there.
14. **Weapon state on the HUD** (2). The weapon bars show reload time in small text. Show clearly when a weapon won't fire (reloading, out of range, no ammo). Hits on the target could also be more visible.
15. **Walls don't read as solid at their edges** (2, 4). A tank caught on a corner looks stuck for no reason. This happens east of the spawn, where `RidgeNorthW` ends on the spawn row (y = -160). Give block edges a clearer outline, or let tanks slide off corners.

## First-person view
16. **The "SPACE get in" prompt covers the crosshair** (4). Move it below the centre.
17. **Placeholder shapes are hard to tell apart** (4). Tank, Harvester and scrap boxes look alike. Use distinct silhouettes or labels, and make the hatch stand out more.
18. **No threat ranges on foot** (4). Show a hint, such as a ring when near an enemy Sentry, so approaching on foot is a choice rather than a surprise.
