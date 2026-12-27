---
title: Web build (GitHub Pages) has no sound: SFX bus added at runtime
date: 2026-12-13
status: active
tags: [web, audio, bus, export, godot-4.7]
related: [default_bus_layout.tres, audio/audio_director.gd:228, tests/test_sound.gd, export_presets.cfg, .github/workflows/release.yml, tag:v0.1.2]
---

# Symptom
- The web build at https://omerongus.github.io/bztop/ (tag v0.1.2, Pages job
  of `release.yml`) plays no sound. Desktop builds play sound.

# Cause (verified)
- `AudioDirector._ensure_bus()` added the "SFX" bus at runtime
  (`AudioServer.add_bus()`). On the web export of Godot 4.7.2 that runtime
  bus makes the whole Master output silent: a loud looped tone on Master is
  silent too, not only the SFX bus.
- The same tone on a bus declared in `default_bus_layout.tres` is audible.
- Method: headless Chromium (software GL) on a throwaway clone with the web
  export, `AudioNode.prototype.connect` tapped to an AnalyserNode, one
  OscillatorNode control in a second context (reads 0.2 peak).
  - Runtime SFX bus, loud tone on Master: silent (reproduced 1 of 1 runs,
    with an identical control run audible in the other runs).
  - Layout SFX bus, tone on SFX: audible for 40 s.
  - Game's own `AudioDirector` (no match), alert and two explosions, with
    the layout bus: audible at each event (peaks 0.04-0.20).
  - Game's `AudioDirector` with the runtime bus (the shipped v0.1.2 code):
    silent for the full 45 s.

# Ruled out
- Playback type: `audio/general/default_playback_type.web` read 1 (Stream)
  in both the default build and a build forcing Stream. Forcing Sample (2)
  was not measured. Changing it did not change the silent result, so it is
  not the cause. The Godot 4.3 docs say the web default is Sample; the
  4.7.2 build reports 1 here, so that claim is unverified for 4.7.2.
- Browser autoplay: the AudioContext is `running` in the test run.
- Missing assets: the deployed pck contains the audio scripts and resources,
  and the worklets return 200.
- Main menu silence: `AudioDirector` exists only in `MatchSystems`, so the
  menu is silent by design. Test sound in a match.

# Fix
- Declare the SFX bus (send Master) in `default_bus_layout.tres`, which
  Godot loads at start on every platform. `_ensure_bus()` finds the bus and
  adds nothing. Regression test: `tests/test_sound.gd`
  `test_sfx_bus_is_declared_in_the_default_layout` (fails on the old setup).

# Limits
- Measured in headless Chromium. Confirmed working on the live build by the
  user (reported 2026-12-27).
- Desktop was not measured with the new layout; the bus is the same one
  that was created at runtime.
- The 38 `--script` failures seen on 2026-12-13 (clean main too) do not occur
  on Godot 4.8: see kb/howto/run-tests.md.
