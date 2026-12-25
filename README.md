# DUST 128 — Counter-Strike para ZX Spectrum 128K

**Jugar ya, desde el móvil o el navegador: <https://ntizar.github.io/dust-128/>**
(manda la imagen `docs/img.js`, los mandos táctiles y un emulador Z80 en JS — `docs/z80.mjs`.)

Shooter cenital (2D vista desde arriba) escrito en **Z80 / ensamblador** para **ZX Spectrum 128K**.
Inspirado en el mapa **Dust2** de Counter-Strike: mapa 32×21 celdas, zona **A** con marcas del site,
pasillos, cajas, puertas, HUMO, FLASH y FRAG, **AK-47** y **Desert Eagle**, escudo y casco, y la
**bomba**: plantar en A, defender 50 s y aguantar a **3 policías** que vuelven a por ti y van
aprendiendo (suben de nivel cada vez que te matan o se les mata).

## Versión web / móvil (`docs/`) — vista en primera persona

`docs/index.html` carga la ROM en un emulador Z80 en JS (`docs/z80.mjs`, imagen en `docs/img.js`),
y **pinta una vista en primera persona** (raycaster tipo Doom/Wolfenstein: 256x168, 256 rayos DDA
contra el mapa de 32x21 celdas, paredes con ladrillo y sombreado por distancia, billboards para los
policías y la bomba, arma y mira superpuestas, HUD en HTML).

El Z80 sigue llevando todo el juego —IA de los policías, disparo, daño, granadas, bomba, rondas—
pero en la web se le parchean las rutinas de dibujo 2D (`erase_*/draw_*/smk_all/attr_*` → `ret`) y
la espera de frame baja a 1/4: así el tick va a ~28 Hz reales en vez de 8. El movimiento del jugador
lo mueve la página leyendo/escribiendo `px/py` del Spectrum (misma colisión de caja ±3 px que
`blocked`), y la puntería se escribe en `pdir` con `aim_ext=1`.

Controles: en PC **WASD** mueve, el **ratón** gira (pointer lock, clic en la pantalla) y el **clic
izquierdo** dispara; E planta, 1/2 arma, 3/4/5 granada, flechas ←→ también giran. En móvil: la
cruz mueve/estrafea, **arrastrar sobre la pantalla gira**, FUEGO dispara, E planta, botones de armas
y granadas. GitHub Pages sirve la carpeta `/docs`.

## Arrancar en un Spectrum de verdad

Volcar `build/dust128.tap` en un **ZX Spectrum 128** (emulador tipo Fuse, ZXSpin, RetroVirtualMachine,
o hardware real con DivMMC) y cargarlo:

```
LOAD ""
```

El TAP trae un cargador BASIC (`CLEAR 32767: LOAD "" CODE: RANDOMIZE USR 32768`) y el bloque de
código en 0x8000 (23.9 KB, datos en 0xC000).

## Controles

| Tecla | Acción |
|---|---|
| **W A S D** o flechas (en Spectrum: **Q / A / O / P**) | mover (con diagonales) |
| **ratón** | girar la vista (clic: pointer lock) |
| **clic / SPACE** | disparar |
| **1 / 2** | AK-47 / Desert Eagle |
| **3 / 4 / 5** | granada de humo / flash / fragmentación |
| **E** (mantener) | plantar la bomba en la zona A (32 ticks) |

## Reglas

- **Fase 0 (asalto)**: llegas solo al site A y plantas la bomba (mantén E dentro de las marcas «A»).
- **Fase 1 (defensa)**: la bomba tiene 1250 ticks (~50 s). Los 3 policías vienen a por ti y a
  desactivarla. Si te ven, disparan; si no te ven, van a la bomba a desactivarla (150 ticks → pierdes).
  Si aguantas con la bomba sin desactivar hasta 0 → ronda ganada.
- **Victoria**: +200 puntos y subes de nivel de ronda. **Derrota**: te matan o desactivan la bomba.
- **Policías**: 3 bots con IA de campo de dirección (BFS sobre la rejilla): te ven (línea de visión
  con humo y paredes), reaccionan, apuntan con error según nivel y disparan con cooldown.
  Su **nivel sube**: cada vez que matas a uno (vuelve a las 34 ticks restando 2 por nivel) y cada vez
  que te matan. Más nivel = reacción más rápida, mayor alcance, menos error y más velocidad a partir
  de nivel 4. Respawn en posiciones **aleatorias** libres. El tráfico de este sube/rango/error está en
  `bt_shoot` y `hb_kill`/`dp_kill`.

## Estructura

```
src/p0_data.asm   datos, variables, tablas (org 0xC000, DATA: incbin data.bin)
src/p1_core.asm   arranque, bucle, RNG, teclado, helpers (near, mul8, rndB, tptr…)
src/p2_render.asm tiles, sprites, texto, celdas
src/p2b_hud.asm   HUD (VIDA / ESC / CASCO / AK / DGL / granadas / ronda / nivel / puntos)
src/p3_play.asm   movimiento, disparo, raycast, daño, plantar bomba
src/p3b_gren.asm  granadas humo/flash/frag, humo, trazadoras
src/p3c_draw.asm  borrar/pintar jugador, bots, granadas, marcadores
src/p4_ai.asm     pcell, aimdir, BFS sobre rejilla 34×23, mkfield (campo de dirección FIELD)
src/p4b_ai.asm    IA policías: visión, movimiento (FIELD), disparo, desactivar, respawn
src/p4c_flow.asm  tick de juego, rondas, banner fin de ronda, game over
src/dust.asm      (borrador antiguo, no se ensambla)
tools/gfxdata.py  generador de tiles/mapa/sprites → data.bin
tools/z80asm.py   ensamblador Z80 en Python (2 pasadas, sin IX/IY)
tools/z80.mjs     emulador Z80 en Node para pruebas headless
tools/run.mjs     banco de pruebas headless (KMAP, frames, capturas)
build.py          ensambla, empaqueta bin y tap
```

## Compilar

```
python3 build.py            # build/dust128.bin y build/dust128.tap
```

Salida típica: `datos: 7554 bytes (0xC000..0xDD82) libre hasta 0xF800: 6782` / `bin: 23938 tap: 24057`.

## Pruebas

```
cd tools
node -e "..."               # o node run.mjs play
```

Comprobado en ejecución headless (z80.mjs): título → SPACE → juego; movimiento QAOP; disparo con
SPACE daña/mata bots (kills, score, subida de nivel, respawn); plantar en A (fase 1, btime 1250);
victoria por tiempo (fase 2 → banner → nueva ronda con nivel+1); desactivación de la bomba por un
bot (fase 3 → derrota); granadas humo/flash/frag lanzadas y con efecto (flashT, sm_act, daño).

## Licencia

MIT (ver LICENSE).
