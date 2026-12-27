---
title: Pages build stuck on the Godot loading screen: index.wasm served empty to gzip clients
date: 2026-12-13
status: active
tags: [web, pages, wasm, release]
related: [.github/workflows/release.yml, tag:v0.1.3, tag:v0.1.2]
---

# Symptom
- https://omerongus.github.io/bztop/ (v0.1.3) stays on the Godot loading screen.
- Chromium console: `CompileError: WebAssembly.instantiateStreaming(): expected 4 bytes, fell off end @+0`.

# Verified facts
- Live `index.wasm` (39514754 bytes) is served with HTTP 200 and
  `Content-Length: 0` to any request with `Accept-Encoding: gzip` (or `br`,
  `zstd`). Browsers send these, so the game cannot load. Checked with curl
  and headless Chromium, 2026-12-13 22:00-22:20 UTC.
- The same URL with `Accept-Encoding: identity` returns the full file.
- Query-string variants (`?v=...`) also return 0 bytes with gzip.
- `index.pck` and `index.js` gzip fine (pck 11.9 MB -> 6.9 MB on the wire).
- `index.wasm` is byte-identical in v0.1.2, v0.1.3 and a local export of
  main (md5 83e2f97a...). The local export reaches the main menu headless.
- So the fault is in GitHub Pages delivery of this file, not in the build.
- GitHub status page: all components operational at 21:54 UTC.
- Re-running only the `pages` job of run 49166227669 failed: "Multiple
  artifacts named github-pages". The rerun uploaded a second artifact, so
  the live site is still the first deploy (21:30 UTC).

# Hypothesis (not confirmed)
- Hypothesis: Pages' on-the-fly compression of this 39.5 MB wasm returns an
  empty body for the current deploy. A fresh deploy might fix it; not tested.

# Options (not applied)
1. New tag (e.g. v0.1.4) for a fresh deploy. Public release noise.
2. Delete the duplicate `github-pages` artifact of the run, then re-run pages.
3. Ship the wasm pre-gzipped and have the shell decompress it (DecompressionStream). Real work; untested.

# Resolution (2026-12-13, v0.1.4)
- Tag v0.1.4 (same commit as v0.1.3, 1b67c35) redeployed the site. The
  release and pages jobs succeeded.
- Afterwards, `index.wasm` with `Accept-Encoding: gzip, deflate, br, zstd`
  returns 10248949 bytes on the wire (was 0). The live page reaches the
  main menu in headless Chromium.
- The fix was the fresh deploy (option 1), not a change to the build.
