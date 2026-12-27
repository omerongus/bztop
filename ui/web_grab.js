// Browser side of WebGrab (ui/web_grab.gd): fullscreen, keyboard lock and
// pointer lock. While the grab is on, the pointer is locked to the page and
// this script moves a software cursor; the engine gets ordinary mouse events
// from it, so the game needs no changes.
//
// Browsers only allow fullscreen and pointer lock after a click or a key, so
// whatever is missing is asked for again at the next one. Keyboard lock (what
// stops Ctrl+W) exists only in Chromium browsers, over HTTPS and in fullscreen.
(() => {
	if (window.bztopGrab) {
		return;
	}
	const canvas = document.querySelector('canvas');
	const page = document.documentElement;
	// Keys kept while the pointer is free: Esc closes the pause menu instead
	// of leaving fullscreen, and Ctrl+W still can't close the game.
	const PAUSE_KEYS = ['Escape', 'KeyW'];
	const ARROW = '<svg xmlns="http://www.w3.org/2000/svg" width="14" height="21">'
		+ '<path d="M1 1v16l4-4 3 7 3-1-3-7h5z" fill="#fff" stroke="#000"/></svg>';

	let on = false; // the game wants the grab
	let held = false; // the pointer was grabbed: losing it is news for the game
	let requesting = false;
	let onLost = null;
	const pos = { x: innerWidth / 2, y: innerHeight / 2 };

	const cursor = document.createElement('div');
	cursor.innerHTML = ARROW;
	cursor.style.cssText = 'position:fixed;left:0;top:0;z-index:10;pointer-events:none;display:none;line-height:0';
	document.body.appendChild(cursor);

	const locked = () => document.pointerLockElement === page;

	function drawCursor() {
		cursor.style.display = locked() ? 'block' : 'none';
		cursor.style.transform = `translate(${pos.x - 1}px, ${pos.y - 1}px)`;
	}

	function lockKeys() {
		if (document.fullscreenElement && navigator.keyboard?.lock) {
			const keys = on ? [] : PAUSE_KEYS;
			navigator.keyboard.lock(keys).catch(() => {});
		}
	}

	function lost() {
		if (held && on) {
			held = false;
			onLost?.();
		}
	}

	// Locks or frees the pointer to match `on`.
	async function syncPointer() {
		if (requesting || locked() === on) {
			return;
		}
		if (!on) {
			document.exitPointerLock();
			return;
		}
		requesting = true;
		let granted = true;
		try {
			await page.requestPointerLock();
		} catch {
			granted = false; // needs a click or a key first
		}
		requesting = false;
		if (!granted) {
			lost();
		} else if (!on) {
			syncPointer(); // paused meanwhile
		}
	}

	async function grab() {
		if (!on) {
			return;
		}
		syncPointer(); // first: entering fullscreen uses up the click
		if (!document.fullscreenElement && page.requestFullscreen) {
			await page.requestFullscreen({ navigationUI: 'hide' }).catch(() => {});
		}
		lockKeys();
	}

	document.addEventListener('pointerlockchange', () => {
		if (locked()) {
			canvas.dispatchEvent(new MouseEvent('mouseover'));
		}
		held ||= locked();
		drawCursor();
		syncPointer();
	});
	document.addEventListener('fullscreenchange', () => {
		if (document.fullscreenElement) {
			lockKeys();
		} else {
			lost();
		}
	});
	window.addEventListener('blur', lost);

	// While the software cursor is on, the browser sends every mouse event to
	// the page without a position: pass them to the canvas at the cursor's.
	function forward(event) {
		if (!event.isTrusted) {
			return;
		}
		if (!locked()) {
			pos.x = event.clientX;
			pos.y = event.clientY;
			return;
		}
		event.stopImmediatePropagation();
		event.preventDefault();
		if (event.type === 'pointermove') {
			pos.x = Math.min(Math.max(pos.x + event.movementX, 0), innerWidth - 1);
			pos.y = Math.min(Math.max(pos.y + event.movementY, 0), innerHeight - 1);
			drawCursor();
		}
		const init = { bubbles: true, cancelable: true, clientX: pos.x, clientY: pos.y };
		for (const key of ['movementX', 'movementY', 'button', 'buttons', 'shiftKey', 'altKey',
			'ctrlKey', 'metaKey', 'deltaX', 'deltaY', 'deltaMode', 'pressure', 'pointerType']) {
			if (event[key] !== undefined) {
				init[key] = event[key];
			}
		}
		canvas.dispatchEvent(new event.constructor(event.type, init));
	}
	for (const type of ['pointermove', 'mousedown', 'mouseup', 'wheel']) {
		window.addEventListener(type, forward, { capture: true, passive: false });
	}
	for (const type of ['contextmenu', 'mouseleave']) {
		window.addEventListener(type, (event) => {
			if (locked() && event.isTrusted) {
				event.stopImmediatePropagation();
				event.preventDefault();
			}
		}, true);
	}

	// Clicks and keys are when the browser lets us grab.
	for (const type of ['mouseup', 'keydown']) {
		window.addEventListener(type, (event) => {
			const complete = document.fullscreenElement && locked();
			if (event.isTrusted && event.key !== 'Escape' && !complete) {
				grab();
			}
		}, true);
	}

	window.bztopGrab = {
		setOn(next) {
			on = next;
			if (on && (navigator.userActivation?.isActive ?? true)) {
				grab();
				return;
			}
			held &&= on;
			lockKeys();
			syncPointer();
		},
		setOnLost(callback) {
			onLost = callback;
		},
	};
})();
