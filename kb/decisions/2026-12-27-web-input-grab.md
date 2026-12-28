---
title: The web build grabs the keyboard and the mouse during a match
date: 2026-12-27
status: active
tags: [web, input, keyboard-lock, pointer-lock, fullscreen]
related: [ui/web_grab.js, ui/web_grab.gd, ui/pause_menu.gd, export_presets.cfg, kb/howto/test-web-input-grab.md]
---

# Problem
- Command mode is Ctrl and forward is W: Ctrl+W closed the tab. A page cannot
  cancel Ctrl+W, Ctrl+T or Ctrl+N; it could only ask before leaving.

# Choice
- Fullscreen plus the Keyboard Lock API. It is the only way to receive those
  keys, needs a click or key first, and exists only in Chromium browsers.
- Pointer lock on the page (not on the canvas), with a software cursor in
  `web_grab.js` that sends the canvas ordinary mouse events. Godot has no
  MOUSE_MODE_CONFINED on the web, and CAPTURED hides the cursor and freezes
  its position. Locking the page keeps Godot in VISIBLE mode.
- Paused: the mouse is free and only Esc and W stay locked. Losing the grab
  opens the pause menu. Setting `gameplay/web/grab_input`, on by default.

# Rejected
- Another key for command mode: changes the controls everywhere to fix one
  platform. On Firefox and Safari
  the player can rebind command mode (Settings > Keys).

# Verified facts
- Ask for the pointer lock before fullscreen: in Chromium 159 fullscreen uses
  up the click and the lock is then refused ("A user gesture is required").
- Chromium 159: Ctrl+W, Ctrl+T and Ctrl+N reach the game and the tab stays.
- Firefox 162: no `navigator.keyboard`; Ctrl+W shows the leave prompt.

# Limits
- Alt+Tab and other system keys also go to the game while grabbed: hold Esc,
  or pause, to leave. With a window manager, losing the focus
  pauses the game (Chromium).
