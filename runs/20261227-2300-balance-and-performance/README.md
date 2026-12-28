Commits: before 9821ca5, after b5dca1c (balance) and 54b3507 (performance).
Godot 4.8 (4.8.stable.arch_linux), headless, `--fixed-fps 60`. Seeds are in the scripts.
The scripts expect copies of the repo in ~/.cache/bztop-agent (see ab.sh).

Frame time, ms, old and new in turns (420 frames, laptop on battery):
  endless  old 22.45/50.52 mean/p95, new 16.94/30.22
  endless  old 22.65/50.95,          new 16.72/29.14
  skirmish old 34.39/95.76,          new 24.59/29.79
Endless in Chromium, drawing off, new version: 38.67/136.40, max 309.60
Route grid of a rebake: map_01 148 -> 30, map_02 580 -> 125
