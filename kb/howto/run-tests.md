---
title: Run the test suites headless
date: 2026-12-27
status: active
tags: [tests, godot-4.8, headless, ci]
related: [tools/run_tests.sh, tools/run_tests.gd, .github/workflows/release.yml, tests/]
---

```bash
tools/run_tests.sh                   # all, about 40 s
tools/run_tests.sh --suite=endless   # one suite
tools/run_tests.sh --test=maws       # tests whose name contains "maws"
JOBS=4 tools/run_tests.sh            # fewer processes
```

- Works on a copy in `build/tests`, one home per process; logs in
  `build/test_logs`. The exit code is not 0 when a test fails.
- 282 of 282 pass on Godot 4.8 (2026-12-27).
- `release.yml` runs it before building, so a failure stops a release.
- Slow tests over many seeds share them out between processes
  (`SPLIT_SEEDS` in `tests/test_endless.gd`).

# Watch for
- Every suite needs `@tool`: without it the godot-ai runner skips the file
  without a failure.
- Expected output, not failures: `unknown state 'zzz'` and the
  `WorldView: mode ... not implemented` warnings.

# Open
- On 2026-12-13 a `--script` run gave 221 passed, 38 failed on clean main.
  Never reproduced on 4.8; the cause is unknown.
