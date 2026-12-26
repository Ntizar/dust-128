# DUST 128 — visor en primera persona (Dust2) 

**Jugar ya, desde el móvil o el navegador: <https://ntizar.github.io/dust-128/>**

Juego web en **primera persona** (raycaster en JS, 256×192, estilo retro) sobre el mapa **Dust2** de
32×21 celdas: te plantas en el centro del mapa, **giras la vista 360°** y **disparas a los policías
que asoman** por pasillos, esquinas y la zona A. 60 segundos por ronda: cuerpo 100 puntos, headshot
150, se lleva la cuenta de tiros, aciertos, precisión y se guarda el récord.

- Render: paredes de ladrillo y hormigón texturizadas (DDA por columna), **suelo con textura**
  (floor casting), cielo con degradado, sprites *billboard* de los policías con sombreado por
  distancia, arma en primera persona con retroceso y fogonazo, mira en cruz y marca de impacto.
- Apuntado en **ángulo horizontal y vertical** (pitch): la mira se pone en el cuerpo o en la cabeza.
- Si un policía aparece fuera de tu vista, un **triángulo rojo** en el borde indica hacia dónde girar.
- Sonido sintetizado con WebAudio (disparo, impacto, headshot, recarga). Sin dependencias, sin
  assets externos: la página se basta sola.
- **No desaparecen rápido**: cada policía aguanta 6,2 s al principio y 4,2 s al final de la ronda,
  con 2 → 4 a la vez en pantalla. Los tres tipos: normal (100 / 150 de cabeza), **móvil** (se
  desliza de lado) y **dorado** (250 / 400 y sonido propio).
- **COMBO**: cada acierto seguido sube el multiplicador (x1,1 → x2,0); se pierde si dejas escapar a
  uno o pasas 6 s sin acertar. Números flotantes «+150 / HEADSHOT», partículas, fogonazo y sacudida
  de pantalla al acertar.
- **Alturas**: 40 % de los policías salen subidos a una caja de madera (una o dos cajas: 0,30 o 0,55
  de altura), todos brotan del suelo en 0,3 s y los premios flotan.
- **Premios**: cada 5 policías abatidos aparece una **estrella dorada** que flota 9 s (aviso «¡PREMIO!»
  y silbido). Al dispararle: +500 puntos y un power-up al azar — **+10 s** de tiempo, **RÁFAGA**
  (6 s disparando al doble de cadencia y sin gastar balas) o **x2** (8 s a doble puntuación). La HUD
  lleva la cuenta `PREMIO 3/5`.
- **Marcador**: la HUD muestra **MUERTOS** (policías abatidos) y **VIVOS** (los que hay ahora mismo
  en pantalla), además de puntos, tiempo, combo, balas y progreso de premio.
- **Progresión guardada** en `localStorage`: XP total, nivel (umbral `800·(n-1)²`), barra de nivel y
  récord. Los niveles se anuncian en pantalla durante la partida.
- Controles: **arrastra** (o mueve el ratón) para girar, **FUEGO** para disparar (en PC, clic con
  pointer lock; también SPACE), **RECARGAR** / R (cargador de 30, recarga automática al vaciarse).

## ROM de primera persona para ZX Spectrum 128K (`build/dustfp.tap`)

`docs/fp.html` corre **la ROM de verdad** (Z80, 128K, 19,8 KB) dentro del emulador Z80 en JS: es el
mismo visor en primera persona, pero sin JavaScript que dibuje la escena — la pinta el Spectrum.

- **Raycaster de 32 columnas** (8 px cada una), 128 direcciones, horizonte con *pitch*.
- **Campo de visión de 90°** (32 columnas × 2,8°) y **paredes planas por color** (ladrillo rojo,
  hormigón blanco), **cielo azul** y **suelo arena**
  por atributos, sin texturas: cada bloque de 8×8 es un byte de tinta y otro de papel.
- **Tabla de rayos precalculada al arrancar** (128 direcciones × 32 columnas = 4 KB de distancias +
  4 KB de tintas): el jugador no se mueve, así que la marcha de rayos con bisección se hace una vez
  (~8 s con «CALCULANDO MAPA...») y cada fotograma solo lee la tabla. El ritmo lo marca la
  **interrupción del 50 Hz** (IM 2 en 0xBEFF): el juego espera 3 ticks por fotograma, así que va a
  **16,7 fps constantes** (209 664 T) tanto girando como quieto, y el reloj de ronda son segundos
  de verdad.
- **Policías en silueta** 16×24: sprite blanco sobre bloque negro (muro), azul (cielo) o arena
  (suelo), con **z-buffer** por columna y **cuatro alturas** (suelo o subido a caja).
- **Reglas**: 100 puntos por policía (250 el dorado), **combo** cada acierto seguido (hasta x2),
  **premio** estrella cada 5 muertes (+500 y +10 s), que sale a la altura de la mira. 60 s de ronda,
  récord en pantalla final. Hasta **4 policías vivos** a la vez (3 al principio), que aguantan
  **9,4 s** y bajan hasta 6 s según subes muertes.
- **Sonido**: pitidos del chip **AY** por puerto 0xFFFD/0xBFFD (disparo, acierto, premio). En el
  navegador suenan de verdad: el visor sintetiza el canal A con WebAudio.
- **Controles**: `O`/`P` girar, `Q`/`A` mirar arriba/abajo, `SPACE` disparar.
- Ficheros: `src/fp.asm` (motor: teclado, objetivos, raycaster, relleno) + `src/fp2.asm` (sprites,
  textos, HUD, juego) + `build_fp.py` (genera fuente, mapa, tabla de alturas, sprites y ensambla).
  El TAP lleva el cargador BASIC (`CLEAR 32767: LOAD "" CODE: RANDOMIZE USR 32768`), código en
  0x8000 y datos (fuente, mapa, 64 puntos de aparición, tabla de alturas, direcciones) en 0xC000.

`docs/zx.html` es la versión anterior: la ROM de ZX Spectrum 128K (mapa cenital) corriendo dentro de
un emulador Z80 en JS con una vista 3D superpuesta. Se queda como recuerdo; el juego de la portada
ya no usa el emulador.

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
