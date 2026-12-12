# Rescate en el Bosque — La Bellota de Ámbar

Plataformas 8-bit en Godot 4.7: dos ratones de campo, cajas para lanzar, 10 niveles,
jefes guardianes (con barrera de energía que se abre solo al derrotarlos) y modo de 2 jugadores.
El arte, la música y los efectos se generan por código. La web móvil usa una copia precalculada de la música.

## Jugar en la web

El export Web completo de Godot (`index.html` + `index.wasm` + `index.pck` + `index.js` y assets,
con rutas relativas) vive en la **raíz del repo**. El juego se publica con **GitHub Pages** en
**https://martinc2015.github.io/chipdale/**.
También anda con cualquier servidor estático, por ejemplo localmente desde la raíz del repo:

```
python -m http.server 8060 --bind 127.0.0.1
```

y abrí `http://127.0.0.1:8060`.

## Versionado web

El workflow `Versionar y publicar web` ejecuta las pruebas nativas con Godot 4.7.2 y
genera el PCK de Pages desde el código del commit. Si falla una prueba, no publica.
El PCK de la raíz sigue disponible para jugar con un servidor estático local.
La versión arranca en **1.000** en el commit que introduce el workflow y suma **0.001**
por cada commit posterior incorporado al historial de `main`. Si un push incorpora
varios commits, la versión avanza por todos ellos. Reejecutar el mismo commit no suma versión.

Al pie del menú web se muestran la versión, el usuario de GitHub del commit desplegado
(si está disponible) y la fecha y hora de publicación en Córdoba. No se modifica el HTML
del repositorio ni se crean commits automáticos; un export local sin estampar no muestra versión.

Para activarlo en GitHub: **Settings → Pages → Build and deployment → Source → GitHub Actions**.
Si el primer push se hizo antes de cambiar el origen, ejecutá el workflow
manualmente desde **Actions** en `main`.

Pruebas del estampado: `python3 -B -m unittest discover -s scripts -p 'test_*.py'`.

## Jugar en Windows

El ejecutable (`RescateEnElBosque.exe`, 104 MB) **no está en el repo** porque supera el límite
de 100 MB por archivo de GitHub. Se publica como ZIP en **GitHub Releases**: descargalo,
descomprimí la carpeta entera y ejecutá el `.exe` (el `.pck` tiene que quedar junto al `.exe`).

## Controles

| | Mover | Saltar | Caja (levantar/lanzar) |
|---|---|---|---|
| 1 jugador | Flechas o WASD | Z / Espacio | X / 1 / . |
| J1 (2 jugadores) | WASD | F | G / 1 / . |
| J2 (2 jugadores) | Flechas | K | L |

La edición actual inicia en un jugador y oculta el selector cooperativo del menú.

Abajo con una caja en mano: esconderse. Arriba + lanzar: tiro vertical.
En el cartel de la puerta: entrá con el botón de salto.
ESC o P: pausa · M: sonido · Menús: flechas + Z/Enter (el mouse está deshabilitado).
Funciona con hasta 2 mandos (A salta, B/X caja, Start pausa).

## Estructura del repo

```
rescate-godot/      Proyecto Godot 4.7 (código y escenas)
  scripts/          main.gd (lógica), game_data.gd (niveles), synth.gd (música/SFX), arte procedural
  tests/            run_tests.gd, fuzz.gd, shots.gd, bench.gd, perf.gd
  export_presets.cfg  Presets "Web" y "Windows Desktop"
index.html (+ index.wasm, index.pck, index.js, ...)
                    Export Web en la raíz del repo, listo para GitHub Pages
```

No se suben (están en `.gitignore`): `tools/` (Godot local), `dist/` (build de Windows),
`.godot/` (caché del editor), `.claude/` ni atajos `.lnk` (rutas de esta PC).

## Compilar desde el código

1. Descargá Godot **4.7.2** desde https://godotengine.org/download/windows/
   y ponelo en `tools/godot/` (o abrilo desde donde lo tengas).
2. Abrí la carpeta `rescate-godot/` en el editor y apretá F5, o usá `rescate-godot/jugar.bat`
   (busca Godot en `../tools/godot`).
3. Para exportar: menú Proyecto → Exportar. Los presets ya apuntan a
   `../index.html` (Web, en la raíz del repo) y `../dist/Rescate en el Bosque/RescateEnElBosque.exe` (Windows).

Si cambia la música de `synth.gd`, regenerá `mobile_music.res` antes de exportar la web con
`godot --headless --path rescate-godot -s tests/bake_mobile_music.gd`.

## Pruebas

```
tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --audio-driver Dummy --path rescate-godot -s tests/run_tests.gd
tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --audio-driver Dummy --path rescate-godot -s tests/fuzz.gd
```

La suite valida reglas de juego, guardado y los 10 niveles. El fuzz recorre los mapas
con uno y dos jugadores y devuelve un estado de error si detecta un problema.

## Nota sobre la subida a GitHub

- El código y el export Web pesan ~39 MB en total, pero `index.wasm` (37,7 MB)
  **supera el límite de 25 MB de la subida por la web de GitHub**: usá GitHub Desktop o `git push`.
- Ningún archivo del repo debe superar 100 MB (límite duro de GitHub). Por eso el `.exe` de
  Windows y el de Godot quedan fuera: el primero va en Releases y el segundo se descarga.

Hecho con Godot Engine (licencia MIT, ver `dist/.../LICENCIA-GODOT.txt` en el ZIP de Windows).
