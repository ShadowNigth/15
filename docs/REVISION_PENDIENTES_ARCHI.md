# Revisión de guantes, mangas y acciones

## Resultado

La instalación carga en el catálogo, pero **la revisión visual no está
aprobada**. No se ha modificado la geometría ni se ha afirmado que los agarres
sean correctos en esta revisión.

### Comprobado

- Integridad de los 25 archivos de packs y reconstrucción bit a bit de 6475
  recursos (`python3 tools/pak.py verify --deep -j 2 -q`).
- Catálogo: 43 modelos base de guantes, 65 mangas específicas para modelos de
  arma/cuchillo y 26 acabados Sport, sin recursos vacíos o ausentes
  (`python3 tools/check_archi_catalog.py`). Esto no comprueba sus colores ni
  todos los acabados en pantalla.
- Montaje real de jugador y visor: respectivamente 1457 y 59 comprobaciones,
  sin fallos en proyecto reducido.
- Auditoría numérica del montaje real para 65 modelos, 974 clips y tres fases
  por clip: 544812 comprobaciones de binds y muestras de vértices, sin fallos
  numéricos (`tools/test_clean_player_integration.py --animation-audit`). Las
  muestras finitas no demuestran contacto, ausencia de penetración o aspecto.
- 105 fotogramas reales del visor en idle, draw, inspect, shoot/reload o ataques
  de AK, Glock, AWP, cuchillo original, Butterfly, Karambit y Shadow Daggers,
  con 3 fases de cada clip existente. Una muestra no valida toda la animación.
  Resultados: [motion_review_status.txt](clean_view_evidence/motion_review_status.txt).

### Hallazgos visuales y pendientes

1. **Agarres de cuchillo:** en [inspección del original](clean_view_evidence/motion_knife_original_inspect_50.png)
   los dedos no quedan juntos alrededor del mango como se pidió; en
   [inspección Butterfly](clean_view_evidence/motion_knife_butterfly_inspect_50.png)
   el encaje también requiere revisión. Las poses idle/caminar e inspección son
   distintas y ambas deben ajustarse a las referencias del usuario.
2. **Puños:** se siguen viendo fragmentos o solapes en
   [inspección de Shadow Daggers](clean_view_evidence/motion_knife_push_inspect_90.png)
   y [recarga AK](clean_view_evidence/motion_ak47_reload_50.png). El giro de
   puño permanece solo en AK, tal como se solicitó; no se ha cerrado su costura.
3. **Fotogramas fuera de cámara:** 12 muestras del montaje actual tienen menos
   de 32 muestras visibles. En la comparación con el rig anterior, 11 se
   marcaron igualmente casi vacías; la duodécima (draw de Karambit al inicio)
   solo muestra un pequeño fragmento de brazo en una esquina. Esto sugiere que
   el encuadre proviene de los clips/vista existentes, pero no demuestra que el
   comportamiento sea correcto en partida. Ver
   [actual](clean_view_evidence/motion_knife_karambit_draw_00.png),
   [anterior](clean_view_evidence/baseline_knife_karambit_draw_00.png) y
   [estado de comparación](clean_view_evidence/motion_baseline_status.txt).
4. **Agentes:** por solicitud de aplicar el diseño ensayado, se usa la misma
   manga CT para todos los agentes. Las apariencias individuales de sus mangas
   aún no están preservadas en esta ruta.
5. **Cobertura restante:** quedan por revisar visualmente los demás clips,
   transiciones, caminata y juego real, ambos lados, todos los agentes y acabados;
   las comprobaciones numéricas y fotogramas sueltos no sustituyen esa revisión.
6. **Entrega:** el ZIP editable único sigue pendiente; no se debe presentar la
   reconstrucción como terminada mientras persistan estos problemas.

Las capturas de idle de todas las variantes están en
[INDEX_ALL_ARCHI.md](clean_view_evidence/INDEX_ALL_ARCHI.md).

## Actualización: reducción parcial y comparación de mangas

- Se aplicó una reducción radial del 10 % a los binds del puño únicamente si
  se instalaron las mangas de origen. No se modifican los binds de mano o
  dedos; el giro permanece solo en AK. La comparación visual muestra mejoras
  parciales, pero también solapes que permanecen o empeoran. No se garantiza
  una costura libre de penetraciones.
- El usuario indicó que los dedos separados en las poses de cuchillo pueden
  quedar así. El punto 1 anterior se conserva como registro, no como una
  condición pendiente para esta entrega.
- Se compararon 40 imágenes con mangas CT, T, Anarchist y Balkan para cuatro
  clases y dos armas. Las familias adicionales son solo pruebas: no son
  equivalentes a cada aspecto de agente, y algunas cubren parte del guante.
  Por ello no se instalaron en producción; sigue la manga CT uniforme.
- Con el ajuste: 1649 comprobaciones de jugador y 59 de visor sin fallos;
  auditoría de 65 modelos/974 clips, 544812 comprobaciones numéricas sin
  fallos; y 65 capturas idle sin errores técnicos. También pasaron pruebas
  estructurales de materiales, selección y todos los acabados (1188 checks).
  Ninguno de estos resultados sustituye la revisión visual en partida.
- Se corrigió la auditoría de superficie para excluir guantes y mangas de la
  geometría que identifica como arma, evitando falsos indicios de contacto.

Ejemplos: [cuchillo con mangas T](clean_view_evidence/agent_sleeve_terror_t_knife.png),
[mangas Anarchist](clean_view_evidence/agent_sleeve_terror_anarchist_knife.png),
[mangas Balkan](clean_view_evidence/agent_sleeve_arctic_balkan_knife.png),
[comparación 90 % AK izquierda](clean_view_evidence/shrink_90_ak47_idle_l_side.png).

## Manga T instalada en todas las armas y cuchillos

Por solicitud posterior se instaló la familia T de Rootns (brazos descubiertos
con textura `bare_arm_133`) en los 65 modelos, para todos los agentes cuando
están activos los guantes Sport compatibles. La instalación conserva la
alternativa de mangas originales si faltan recursos o falla el montaje, y
no altera las animaciones, dedos, ni el giro exclusivo del AK. Los 65 GLB y
la textura se guardan en un pack adicional verificado. Las observaciones
anteriores sobre la manga CT uniforme describen el estado previo.

La comparación visual inicial de la manga T se encuentra en
[AK](clean_view_evidence/agent_sleeve_terror_t_ak47.png) y
[cuchillo](clean_view_evidence/agent_sleeve_terror_t_knife.png); son muestras
previas, no una validación de todos los movimientos ni de una partida.

## Ajuste parcial de la muñeca T

Los vértices del borde del brazo T que estaban vinculados a la mano se
reasignaron al antebrazo antes de generar los 65 modelos. En la prueba visual
elimina una punta de piel visible en Shadow Daggers, sin cambiar dedos,
animaciones ni el giro exclusivo del AK. El ajuste no corrige las costuras del
propio guante: siguen visibles deformaciones en AK y otros ángulos. No se
afirma ausencia de solapes en todas las armas o movimientos.

Comparación Shadow Daggers: [antes](clean_view_evidence/twrist_original_knife_push_idle.png)
y [después](clean_view_evidence/twrist_fixed_knife_push_idle.png).

## Investigación adicional del borde del guante

La captura señalada por el usuario corresponde al propio guante, no al pico de
piel corregido anteriormente. Se probaron dos conversiones alternativas de los
vértices de antebrazo del guante de cuchillo: reasignación a la mano (sin tocar
los dedos) y una mezcla del 50 % entre ambos enlaces. La primera mejora el
borde levantado en Shadow Daggers, pero el brazo atraviesa el guante en otras
poses; la mezcla también presenta penetraciones. Ninguna se habilitó en juego.

- [Shadow Daggers original](clean_view_evidence/handcuff_original_push_idle_l_side.png)
  y [prueba con enlace a la mano](clean_view_evidence/handcuff_hand_push_idle_l_side.png).
- [Cuchillo original con enlace a la mano](clean_view_evidence/handcuff_hand_original_idle.png)
  y [mezcla 50 %](clean_view_evidence/blendcuff_hand_original_idle.png): se ve
  piel atravesando el guante.
- Las 36 imágenes de cada comparación se generaron sin errores técnicos, pero
  son fotogramas aislados; no prueban ausencia de defectos en las animaciones.
- El puño del AK sigue sin corregirse; su giro obligatorio continúa aplicado
  solo al AK. No se modificaron las poses de dedos ni se activaron las pruebas.

## Ajuste gradual del brazo para cuchillos

Tras la indicación del usuario se instaló la variante del puño enlazado a la
mano en los cuchillos, combinada con un estrechamiento gradual de la geometría
del brazo T cerca de la muñeca. Esto mejora el borde y evita el cruce grande
de piel observado en las tomas comparadas sin adelgazar todo el antebrazo.
Se mantienen el fallback a recursos anteriores y el giro solo en AK.
Persisten pequeños fragmentos o intersecciones en algunos ángulos de inspección;
no se garantiza ausencia de clipping en todos los clips, acabados o agentes.

Comparación del cuchillo original: [sin ajustar brazo](clean_view_evidence/taperarm_original_original_idle.png)
y [con ajuste gradual](clean_view_evidence/taperarm_taper_original_idle.png).
[Shadow Daggers](clean_view_evidence/taperarm_taper_push_idle.png),
[inspección Butterfly](clean_view_evidence/taperarm_taper_butterfly_inspect.png)
y [detalle con fragmentos restantes](clean_view_evidence/taperarm_taper_push_inspect_r_side.png).
El puño del AK sigue pendiente y no cambia con esta corrección de cuchillos.

## Reversión solicitada

El usuario rechazó el ajuste gradual de brazo y el puño enlazado a la mano en
juego. Se restauró la selección anterior: guante original y brazo T `t_wrist`;
los recursos de prueba permanecen solo para investigación, sin activarse en
el montaje por defecto. Las capturas del ajuste gradual son evidencia histórica,
no el estado actual. El borde levantado en Shadow Daggers y el puño del AK
siguen pendientes.

## Prueba posterior a la reversión: retracción sin estrechar

Se comparó la alternativa del puño enlazado a la mano con el brazo T sin
estrechamiento, desplazado 3 y 6 cm hacia el antebrazo. Los 54 fotogramas
capturados no registraron errores técnicos, pero el resultado visual no es
aceptable: con 3 cm queda piel superpuesta y con 6 cm pueden verse huecos o
el brazo separado del puño. Se mantiene solo como prueba bajo variables de
entorno; no se habilitó en juego.

[3 cm](clean_view_evidence/offsetarm_offset3_original_idle.png),
[6 cm](clean_view_evidence/offsetarm_offset6_original_idle.png),
[Shadow Daggers 3 cm](clean_view_evidence/offsetarm_offset3_push_idle.png).
La versión activa permanece restaurada a la anterior al ajuste rechazado.

## Prueba con referencia de brazos y puños

Se probó enlazar el brazo T y el borde del guante a la mano para que compartan
la misma conversión, sin reducir el grosor del brazo ni dejarlo separado. La
versión completamente enlazada a la mano produce un encaje más continuo en
las muestras; una transición parcial al antebrazo generó un pliegue claramente
visible. Ninguna variante está activa por defecto.

Se capturaron 54 comparaciones en reposo/inspección y 105 muestras de acciones
(13 casi vacías). Las pruebas numéricas pasaron, pero estas son muestras, no
un vídeo ni una partida. En la variante completa, todo el antebrazo sigue la
mano, por lo que puede moverse de forma distinta al rig anterior. Se requiere
comprobar ese movimiento y la apariencia con el usuario antes de activarlo.
El AK no se ha cambiado. [Reposo](clean_view_evidence/jointarm_armhand_original_idle.png),
[Karambit](clean_view_evidence/jointmotion_knife_karambit_inspect_90.png),
[inspección Shadow Daggers](clean_view_evidence/jointmotion_knife_push_inspect_90.png),
[transición parcial con pliegue](clean_view_evidence/jointarm_armjoint_original_idle.png).

## Aspecto de brazos aprobado y extendido a todas las armas

Por confirmación del usuario se activa la variante con brazo T enlazado a la
mano y puño correspondiente en todos los modelos compatibles: 65 brazos y
42 modelos de guante (los cuchillos comparten `v_knife`). El AK conserva su
puño original con el giro exclusivo solicitado; también utiliza el brazo T
aprobado. Si faltan recursos de la pareja, se utiliza el montaje anterior.
Los huesos y clips de animación y las superficies de dedos no se modifican;
el brazo sigue ahora la mano y puede moverse de forma distinta al rig anterior.
Las pruebas numéricas y capturas aisladas no demuestran ausencia de solapes ni
sustituyen una partida o revisión visual completa de las animaciones.

## Cambio solicitado: volver a mangas CT

Se desactiva el montaje de brazos T y las pruebas de inversión de palma en el juego normal. Los acabados Sport vuelven a usar los modelos de guantes originales y las mangas Rootns CT para todos los agentes, armas y cuchillos; si falta el recurso CT se conserva la manga del agente. Se mantiene el giro del puño exclusivamente en la AK y el ajuste radial previo. Los datos históricos de las pruebas T permanecen empaquetados como recursos inactivos; no se instalan por defecto. El cambio no asegura que las manos ni los puños estén libres de intersecciones o deformaciones durante todas las animaciones.
