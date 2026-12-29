---
title: Tests that start a studio module fail now and then in the check of a job
date: 2026-12-28
status: active
tags: [studio, tests, uv, sandbox]
related: [.claude/skills/studio/scripts/modules.py:77, .claude/skills/studio/scripts/checks.py, .claude/skills/graphics/tests/test_workbench.py]
---

- **Symptom**: `test_the_module_answers_the_page` fails in the studio's check
  ("The module Art does not start"), passes minutes before with the same code.
  The studio keeps the last 3000 characters: warnings hid the error.
- **Cause**: a module starts with `uv run --with ...`. uv trusts its list of
  packages for 10 minutes; then it asks PyPI, and the check has no network.
- **Verified**: list 667 s old and no network: fails; the same with
  `UV_OFFLINE=1`: starts.
- **Fix**: the two tests that start a module set `UV_OFFLINE`. With a
  list 616 s old and no network: 39 of 39 pass, while the module started
  without it fails.
- Hypothesis: this is what happened in the check of 19:33. The full output is
  gone, but the test died before the module saved its first picture.
- **Second flaw, also fixed**: the module's process took `STUDIO_HOME`, in a
  job the owner's folder. The test failed there for an agent ("Read-only file
  system") and elsewhere wrote into that folder.
- Open: `checks.walled()` could set `UV_OFFLINE` for every test it runs.
