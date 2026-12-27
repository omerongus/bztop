---
title: Test the web build's input grab with real keystrokes
date: 2026-12-27
status: active
tags: [web, tests, xvfb, xdotool, chromium, firefox]
related: [ui/web_grab.js, tools/export.sh, kb/decisions/2026-12-27-web-input-grab.md]
---

- DevTools key events skip the browser's own shortcuts, so they cannot prove
  anything about Ctrl+W. Send real X11 input instead.
1. In a throwaway clone, export the Web preset (web part of `tools/export.sh`;
   needs the 4.8 export templates) and serve `build/web` on localhost.
2. `Xvfb :91 -screen 0 640x443x24`, then Chromium on it with
   `--remote-debugging-port`, `--use-angle=swiftshader`,
   `--enable-unsafe-swiftshader`, `--mute-audio`, `--window-size=640,443`.
   Small windows matter: software rendering at 1280x800 takes seconds to react.
3. Input with `xdotool` (`mousedown` and `mouseup` 0.1 s apart; use
   `mousemove_relative` once the mouse is locked). Read state over DevTools:
   `document.fullscreenElement`, `document.pointerLockElement`, open tabs.
4. Control: Ctrl+W in the main menu must raise the `beforeunload` dialog.

# Checked on 2026-12-27
- Chromium: grab, Ctrl+W/T/N, click on a build button, Ctrl+drag box, Esc
  pauses and frees the mouse, Esc resumes, Restart regrabs, setting off,
  losing fullscreen pauses.
- Firefox (WebDriver BiDi): mouse lock and software cursor work. The
  fullscreen request never settled on Xvfb without a window manager, so
  fullscreen in Firefox is not verified.
