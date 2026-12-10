document.getElementById('canvas').style.imageRendering = 'pixelated';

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
