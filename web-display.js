const canvas = document.getElementById('canvas');

function resizeCanvas() {
	const rect = canvas.getBoundingClientRect();
	const nativeRatio = window.devicePixelRatio || 1;
	// Keep room for the 384×224 source pixels on small screens without rendering at full panel density.
	const sourceRatio = Math.max(1, 384 / Math.max(1, rect.width), 224 / Math.max(1, rect.height));
	const ratio = document.body.classList.contains('touch-mode') ? Math.min(nativeRatio, sourceRatio) : nativeRatio;
	const width = Math.max(1, Math.round(rect.width * ratio));
	const height = Math.max(1, Math.round(rect.height * ratio));
	if (canvas.width !== width || canvas.height !== height) {
		canvas.width = width;
		canvas.height = height;
	}
}

new ResizeObserver(resizeCanvas).observe(canvas);
window.addEventListener('resize', resizeCanvas);

function watchPixelRatio() {
	const resolution = matchMedia(`(resolution: ${window.devicePixelRatio || 1}dppx)`);
	resolution.addEventListener('change', () => {
		resizeCanvas();
		watchPixelRatio();
	}, { once: true });
}
watchPixelRatio();

window.addEventListener('keydown', (event) => {
	if (event.key !== 'F11' || !document.fullscreenEnabled) {
		return;
	}

	event.preventDefault();
	if (event.repeat) {
		return;
	}

	const toggleFullscreen = document.fullscreenElement
		? document.exitFullscreen()
		: document.documentElement.requestFullscreen();
	toggleFullscreen.catch((error) => console.warn('No se pudo cambiar a pantalla completa.', error));
}, { capture: true });

const coarsePointer = matchMedia('(pointer: coarse)');
const mobileDevice = navigator.userAgentData?.mobile
	|| (navigator.maxTouchPoints > 0 && /Android|iPad|iPhone|iPod/.test(navigator.userAgent));

const controls = document.createElement('div');
controls.className = 'touch-controls';
controls.setAttribute('role', 'group');
controls.setAttribute('aria-label', 'Mando táctil');
controls.hidden = true;
controls.innerHTML = `
	<div class="touch-pad" role="group" aria-label="Cruceta">
		<button type="button" data-control="up" aria-label="Arriba">▲</button>
		<button type="button" data-control="left" aria-label="Izquierda">◀</button>
		<span class="touch-pad-center" aria-hidden="true"></span>
		<button type="button" data-control="right" aria-label="Derecha">▶</button>
		<button type="button" data-control="down" aria-label="Abajo">▼</button>
	</div>
	<button type="button" class="touch-pause" data-control="pause" aria-label="Pausa u omitir historia">Ⅱ</button>
	<div class="touch-actions">
		<button type="button" data-control="box" aria-label="B · Agarrar o lanzar caja / Volver">B</button>
		<button type="button" data-control="jump" aria-label="A · Saltar / Confirmar">A</button>
	</div>`;
document.body.append(controls);

const pad = controls.querySelector('.touch-pad');
const buttons = [...controls.querySelectorAll('button')];
const pointers = new Map();

function padDirections(event) {
	const rect = pad.getBoundingClientRect();
	const x = (event.clientX - rect.left) / rect.width - 0.5;
	const y = (event.clientY - rect.top) / rect.height - 0.5;
	const horizontal = Math.abs(x);
	const vertical = Math.abs(y);
	const directions = [];
	if (horizontal > 0.16 && horizontal >= vertical * 0.6) {
		directions.push(x < 0 ? 'left' : 'right');
	}
	if (vertical > 0.16 && vertical >= horizontal * 0.6) {
		directions.push(y < 0 ? 'up' : 'down');
	}
	return directions;
}

function sendControl(control, pressed) {
	window.chipdaleTouchInput?.(control, pressed);
}

function updateButtons() {
	const held = new Set([...pointers.values()].flat());
	for (const button of buttons) {
		const control = button.dataset.control;
		const pressed = held.has(control);
		if (button.classList.contains('is-held') !== pressed) {
			button.classList.toggle('is-held', pressed);
			sendControl(control, pressed);
		}
	}
}

function releasePointer(event) {
	if (pointers.delete(event.pointerId)) {
		updateButtons();
	}
}

function releaseAll() {
	pointers.clear();
	updateButtons();
}

controls.addEventListener('pointerdown', (event) => {
	if (event.button !== 0 || typeof window.chipdaleTouchInput !== 'function') {
		return;
	}
	const target = event.target.closest('.touch-pad, button');
	const directionPad = pad.contains(event.target);
	if (!directionPad && !target) {
		return;
	}
	event.preventDefault();
	(directionPad ? pad : target).setPointerCapture(event.pointerId);
	pointers.set(event.pointerId, directionPad ? padDirections(event) : [target.dataset.control]);
	updateButtons();
});

pad.addEventListener('pointermove', (event) => {
	if (pad.hasPointerCapture(event.pointerId) && pointers.has(event.pointerId)) {
		pointers.set(event.pointerId, padDirections(event));
		updateButtons();
	}
});

for (const type of ['pointerup', 'pointercancel', 'lostpointercapture']) {
	controls.addEventListener(type, releasePointer);
}

controls.addEventListener('click', (event) => {
	const button = event.target.closest('button');
	// Pointer taps already go through pointerdown/pointerup. Some Chromium
	// touch clicks also have detail=0; the fallback is only for keyboard/AT.
	const pointerClick = event.pointerType || event.sourceCapabilities?.firesTouchEvents;
	if (button && event.detail === 0 && !pointerClick && !button.classList.contains('is-held')) {
		sendControl(button.dataset.control, true);
		sendControl(button.dataset.control, false);
	}
});

window.addEventListener('blur', releaseAll);
document.addEventListener('visibilitychange', () => {
	if (document.hidden) {
		releaseAll();
	}
});

function updateTouchMode() {
	const enabled = coarsePointer.matches || Boolean(mobileDevice);
	const phone = enabled && (/iPhone|iPod/.test(navigator.userAgent)
		|| (navigator.maxTouchPoints > 0 && Math.min(screen.width, screen.height) < 600));
	if (!enabled) {
		releaseAll();
	}
	window.chipdaleTouchEnabled = enabled;
	window.chipdalePhoneView = phone;
	controls.hidden = !enabled;
	document.body.classList.toggle('touch-mode', enabled);
	resizeCanvas();
	sendControl('mode', enabled);
	sendControl('phone', phone);
}

function unlockPageAudio(event) {
	if (event.isTrusted && typeof window.chipdaleTouchInput === 'function') {
		sendControl('audio', true);
		window.removeEventListener('pointerup', unlockPageAudio, true);
		window.removeEventListener('keydown', unlockPageAudio, true);
	}
}

window.addEventListener('pointerup', unlockPageAudio, true);
window.addEventListener('keydown', unlockPageAudio, true);
coarsePointer.addEventListener('change', updateTouchMode);
updateTouchMode();
