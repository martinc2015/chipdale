# Rescate en el Bosque (Godot 4.7)

Port a Godot del juego HTML original. Mismos 10 niveles, jefes, cajas, ruta alta y modo de 2 jugadores.

## Jugar

- Doble clic en `jugar.bat` (usa el Godot de `../tools/godot`).
- O abrí la carpeta en el editor de Godot 4.7 y apretá F5.

| | Mover | Saltar | Caja (levantar/lanzar) |
|---|---|---|---|
| 1 jugador | Flechas o WASD | Z / Espacio | X / 1 / . |
| J1 (2 jugadores) | WASD | F | G / 1 / . |
| J2 (2 jugadores) | Flechas | K | L |

Abajo con una caja en mano: esconderse. Arriba + lanzar: tiro vertical. ESC o P: pausa. M: sonido. Funciona con hasta 2 mandos (A salta, B/X caja, Start pausa).
En los menús: flechas para elegir, Z/Enter para aceptar, X/ESC para volver.

## Cómo está hecho

- `scripts/main.gd`: lógica, menús, HUD y dibujo. Cada cuadro se pinta en una imagen de 384×224 que se escala sin suavizado.
- `scripts/art.gd`: sprites, baldosas y fondos con objetos gigantes.
- `scripts/synth.gd`: efectos y música chiptune generados al iniciar (no hay archivos de audio).
- `scripts/pixel_font.gd`: fuente de píxeles 5×7.
- `scripts/game_data.gd`: mapas y niveles, generados desde la versión HTML.

## Pruebas

```
..\tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/run_tests.gd -- C:\ruta\capturas
```

Juega en modo headless (sin ventana): salto, cajas, esconderse, pisotones, pozos, resortes, los 10 jefes y niveles hasta la victoria, guardado y modo de 2 jugadores. Si se pasa una carpeta, guarda capturas PNG.
