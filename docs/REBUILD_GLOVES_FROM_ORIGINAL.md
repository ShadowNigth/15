# Reconstrucción de guantes y mangas: trabajo en curso

**No está terminada ni validada visualmente.** El juego y el visor usan por
defecto la implementación anterior; existe una integración experimental
explícitamente optativa. No presentar este estado como versión de entrega.

Los archivos experimentales no publicados de una sesión anterior no estaban
presentes al iniciar este entorno. Se recuperó el último commit publicado de
esta misma rama (`cc0ce8b`) y se volvió a crear esta parte desde las fuentes.
Las pruebas de la sesión anterior no demuestran nada sobre los archivos que no
sobrevivieron y deben repetirse con los archivos actuales.

`data/glove_rebuild_sources.json` fija nueve modelos originales de CS2Go y sus
SHA-256. Para reproducir la descarga, decodificación y extracción:

```sh
npm ci --prefix tools/source/modern_agents
python3 tools/source/rebuild_original_arms.py
python3 tools/pak.py unpack -j 2
python3 tools/test_clean_retarget.py
# Auditoría estructural opcional de todos los viewmodels en lotes:
python3 tools/test_clean_retarget.py --all
```

La extracción conserva los nodos first-person y las pieles originales, elimina
las animaciones de origen y no modifica atributos. El verificador compara
atributos, índices, orden y nombres de huesos y matrices inverse bind con los
originales decodificados. Resultado: nueve modelos y 28 primitivas idénticas.
Los nueve modelos reconstruidos están también en
`packs/models_clean_arms_000.pak`; `python3 tools/pak.py verify --deep -j 2`
comprobó la recuperación bit a bit de los 6409 archivos empaquetados.

`CleanHandRetarget.gd` se ha recreado a partir de los restos de la implementación
experimental anterior: calcula transformaciones desde los reposos originales,
intercambia literalmente las manos de guantes sin reflejar y estabiliza los
huesos del puño. La prueba aislada actual pasó 11.877 comprobaciones
estructurales con AK, Glock, AWP y cuchillo. `--all` también terminó sin fallos
en los 65 viewmodels (192.954 comprobaciones para idle/inspect); no evalúa
todos los clips de todas las armas. La auditoría de todos los clips de AK,
Glock, AWP y cuchillo pasó 612 combinaciones de modelo/clip y 98.776
comprobaciones. La prueba de selección de superficies y cobertura de huesos pasó 188.820 comprobaciones sin fallos para
esas cuatro armas y nueve modelos originales. El recorte de antebrazo del
agente 5105 es heurístico; todavía hay que comprobar sus bordes visualmente.
La auditoría de deformación se volvió a ejecutar sobre 220 casos: sin errores
de cálculo, con peor razón p99 1,914× y elongación máxima 21,415 mm. Esos
valores indican que todavía hay deformación y no acreditan agarre ni aspecto.
La peor arista aparece en Sport, cuchillo/inspect al 50 %, entre vértices con
pesos de dedos medio y anular. Se ensayó una relajación opcional del primer
hueso de cada dedo, desactivada por defecto (`finger_base_relaxation = 0`):
`CLEAN_FINGER_RELAX=0.5 python3 tools/test_clean_retarget.py` redujo el peor
p99 a 1,841× y la elongación máxima a 13,066 mm en las mismas muestras. Puede
alterar el agarre y el movimiento, por lo que no debe activarse sin comparar
contacto y apariencia; estas cifras no prueban que sea una mejora visual.

## Acabados y montaje experimental

Se reconstruyeron los 27 acabados con los paints y shaders originales de la
revisión fijada. Los 162 mapas se registran en `data/clean_glove_materials.json`
con SHA-256 y se almacenan en tres archivos `packs/textures_clean_gloves_*.pak`.
Con `python3 tools/pak.py unpack -j 2` se restauran; ejecutar
`python3 tests/check_clean_glove_materials.py` verifica los 27 acabados y 162
mapas. Para reproducir el horneado desde las fuentes:

```sh
npm ci --prefix tools/source/cosmetics
python3 -m venv .cache/clean-paint-venv
.cache/clean-paint-venv/bin/pip install numpy Pillow
.cache/clean-paint-venv/bin/python tools/source/rebuild_clean_glove_finishes.py
python3 tools/test_clean_retarget.py --materials
```

El constructor de materiales y `CleanViewAssembly.gd` no reemplazan el
runtime activo por defecto. La prueba aislada `--materials` aprobó 73 comprobaciones de materiales,
630 de montaje/fallo seguro con cuatro armas, siete agentes y dos guantes más
la opción predeterminada, y 1.524 de correspondencia entre las selecciones y
sus fuentes. La cobertura numérica de la geometría predeterminada pasó 614.060
comprobaciones. `--all-finishes` también ensambla los 27 acabados en esas cuatro
armas con el agente SAS y verificó 1.188 condiciones, incluidos los tres mapas
de cada mano. El recorte de 5105 para manos predeterminadas es heurístico y no
está validado visualmente. Ninguna de estas pruebas acredita imágenes, contacto
ni costuras; no sustituye una prueba gráfica real.

## Puente optativo para el juego y el visor

El puente experimental se activa únicamente iniciando Godot con la variable
`CS15_CLEAN_VIEW_EXPERIMENTAL=1`. Tras desempaquetar los recursos, por ejemplo:

```sh
CS15_CLEAN_VIEW_EXPERIMENTAL=1 tools/godot/godot --path .
```

Sin esa variable sigue la implementación anterior. Si la selección, los
catálogos o los recursos faltan, la instalación experimental falla antes de
modificar la malla y el juego conserva el montaje anterior. Los modelos nuevos
no pasan por el estilizado antiguo de materiales. El visor utiliza el mismo
puente para inspeccionar los guantes o manos predeterminadas; todavía necesita
revisión visual en un entorno gráfico real.

`python3 tools/test_clean_player_integration.py` importa un proyecto reducido con
los scripts reales del juego y prueba el `PlayerController` y `MainMenu` reales
con la opción activada, desactivada y una selección inválida. Última ejecución:
1.127 comprobaciones del controlador y 56 del visor sin fallos (las cifras no
cuentan imágenes y pueden aumentar al añadir pruebas). La sesión de pruebas fue
headless, no demuestra que el juego completo arranque ni que el visor se vea bien.

Pendiente: probar el montaje con todas las combinaciones y animaciones y
verificar visualmente la selección de superficies; validar el juego completo
y visor; revisar visualmente agarre, deformación y costuras; solo entonces retirar
la implementación previa y preparar una única descarga editable. Conservar la
orientación de guantes aprobada por el usuario, sin invertirla por suposición.

## Primera revisión de capturas gráficas

La acción `Experimental clean glove visual review` generó 32 imágenes con
Godot 4.3 y OpenGL por software, utilizando `PlayerController` y su SubViewport
real en un proyecto reducido. Las imágenes se corrigieron por el espejo 2D del
contenedor para que correspondan a la presentación en pantalla. Las 14 muestras
persistidas en `docs/clean_view_evidence/` incluyen el adaptador nuevo, el
ensayo de relajación de dedos y una referencia de la implementación anterior.
No son una partida ni cubren todas las animaciones, agentes o armas.

En las capturas del AK con guantes personalizados nuevos, la mano de apoyo
queda mayormente oculta detrás del arma y no se aprecian los dedos sujetando el
guardamanos; debe investigarse la orientación/posición y el contacto, sin
suponer que la orientación aprobada por el usuario debe invertirse. En la
inspección del cuchillo la relajación experimental cambia el cierre de los
dedos y reduce la deformación numérica, pero una imagen fija no demuestra que
el agarre sea correcto durante el movimiento. Por ello sigue desactivada. La
referencia anterior también presenta deformaciones visibles, de modo que no
se debe adoptar ciegamente como implementación nueva.

Las capturas se produjeron en un entorno reducido sin mapa. Falta revisar el
visor gráficamente, comprobar movimiento y contacto en partida y resolver los
problemas detectados antes de habilitar el reemplazo por defecto o retirar el
código antiguo. Un resultado exitoso del workflow solo significa que las
capturas se generaron, no que hayan superado la revisión visual.

## Ensayo de seguimiento de articulaciones

Se añadió un ajuste experimental de dedos mediante rotaciones iterativas de
huesos (`finger_contact_weight`), **desactivado por defecto**. Apunta las
articulaciones distales a las trayectorias de la animación existente; no mide
contacto real con la superficie del arma. En 1.100 comparaciones con valor
0,5, 786 distancias a esas trayectorias bajaron y ninguna subió; el percentil
95 pasó de 92,93 mm a 32,24 mm y se conservaron las longitudes de los dos
segmentos en 2.200 verificaciones. Sin embargo, en las 220 muestras de malla
el peor p99 de estiramiento subió de 1,914× a 2,475× y la elongación máxima de
21,415 mm a 25,232 mm. Por tanto **no debe activarse como solución**: mejorar
la distancia a los huesos de destino no garantiza un buen agarre ni una malla
sin deformaciones. Se capturan variantes con el ajuste y con doble cara para
comparación, sin cambiar la orientación de manos aceptada por el usuario.

### Primer plano diagnóstico del AK

Las cámaras adicionales alrededor de ambas muñecas (`*_ak47_idle_detail_l/r.png`,
run 46962757582) muestran que las manos están abiertas junto al arma en la pose
predeterminada: desde el encuadre de juego la mano de apoyo está oculta, pero
el primer plano revela que sus dedos no rodean el guardamanos. La otra mano
tampoco demuestra un agarre correcto. Esto es un fallo real del retarget,
no simplemente un problema de caras traseras. El ajuste CCD anterior continúa
experimental: acercar huesos a sus objetivos por sí solo no prueba contacto y
empeoró métricas de deformación. No se ha alterado la orientación aprobada.

### Investigación: pose de reposo del arma

La auditoría `CleanAnimationPoseAudit` encontró que las articulaciones de los
cuatro rifles/pistola muestreados tienen rotación local idéntica al reposo en
`idle` (AK, Glock y AWP), mientras `inspect` y `reload` sí las cambian. El
retarget anterior preserva el reposo abierto del guante en esa situación, en
vez de recuperar la forma de agarre incorporada en el reposo del arma. Esto
explica por qué el CCD anterior, cuyos objetivos conservaban ese reposo del
nuevo guante, no corregía el agarre en idle.

Existe ahora una variante diagnóstica desactivada
`finger_use_weapon_joint_goals`: usa posiciones de articulaciones del arma
como objetivos y mantiene intercambio literal sin reflejos. En 1.100 casos el
error p95 se redujo de 137,78 a 49,22 mm; pero la deformación p99 de malla
empeoró de 1,914 a 2,112 (elongación máxima 22,77 mm). No es prueba de
contacto, ni solución aceptada: requiere revisión gráfica y mejor adaptación.

La revisión gráfica posterior (run 46967918570, 60 capturas) confirma que la
variante con objetivos directos sí modifica el agarre de AK, pero en primer
plano los dedos se doblan de manera exagerada y no rodean correctamente el
guardamanos; en la inspección del cuchillo tampoco se verifica un agarre
natural. Por ello continúa desactivada. Las imágenes `_weaponfit` y
`_weaponfit_detail_l/r` son diagnósticas, no evidencia de corrección. Aún se
necesita una correspondencia anatómica entre ambos esqueletos que respete el
intercambio literal aprobado, con prueba de contacto y deformación por arma.

### Prueba alternativa de dirección de segmentos

`finger_direction_weight` está desactivado por defecto. En vez de dirigir las
articulaciones a posiciones absolutas, gira cada segmento hacia la dirección
correspondiente del arma, sin alterar las longitudes ni reflejar los modelos.
Con peso 0,5, en 2.200 muestras de AK, Glock, AWP y cuchillo, el error angular
medio bajó de 85,86° a 36,67°, conservando las longitudes (4.401 checks, cero
fallos). La auditoría de 220 poses dio p99 máximo 1,951 frente a 1,914 sin
ajuste, y elongación máxima 19,64 mm frente a 21,42 mm. Estos indicadores no
prueban agarre, continuidad anatómica ni ausencia de intersecciones: la
variante requiere inspección visual y no se activa en el juego.

La revisión gráfica de la variante por segmentos (run 46970867811, 68
capturas) muestra dedos desalineados y separados del guardamanos del AK y un
agarre del cuchillo aún incorrecto. Aunque conserva las longitudes y mejora el
error angular, no se considera una corrección y sigue desactivada. El mero
parecido de direcciones entre esqueletos no controla la posición de los
nudillos ni garantiza contacto con superficies; hará falta una adaptación de
mano y dedos que considere la geometría del arma y las limitaciones de la
malla, con evaluación en animaciones completas.

### Corrección solicitada de palma y dorso (experimental)

El usuario señaló que en el primer plano `*_direction_detail_l` el diseño del
dorso estaba del lado de la palma. La evaluación anterior que daba esa
orientación por correcta queda invalidada. Se implementó una media vuelta
alrededor del eje longitudinal de la mano, manteniendo el intercambio literal
y sin reflejar geometría: `CLEAN_EXPERIMENTAL_PALM_FLIP=1` con la reconstrucción
experimental activa, y reconstruyendo el viewmodel. Sin esa variable no cambia
el resultado por defecto. Las pruebas verifican normal invertida, muñeca fija,
eje longitudinal conservado y determinante positivo, no anatomía ni agarre.

Las 76 capturas del run 46992873458 muestran que la zona con el diseño pasa al
lado contrario. No obstante, en AK aparecen dedos sin agarre y penetración de
la malla en el arma; en cuchillo la mano tampoco sujeta el mango. La media
vuelta es un prototipo de diagnóstico, no una solución aceptada ni apta para
activar por defecto. Falta corregir anatomía/agarre y comprobar ambos lados,
todos los modelos, animaciones y visor antes de retirar la implementación vieja.

### Corrección de lados solicitada por el usuario

El usuario indicó que las manos izquierda y derecha estaban intercambiadas.
La reconstrucción experimental ahora asigna mano y dedos izquierdos al lado
izquierdo del esqueleto del arma, y derechos al derecho; la comparación antigua
intercambiada se conserva solo mediante `CLEAN_EXPERIMENTAL_SWAP_HANDS=1`.
Esta corrección cambia la selección por defecto dentro del montaje experimental,
pero no activa ese montaje en el juego normal. La media vuelta de palma/dorso
sigue desactivada por defecto. La prueba de montaje comprueba explícitamente
ambos huesos de muñeca (798 verificaciones; cero fallos); las pruebas de jugador
y visor headless pasaron 1.127 y 56 verificaciones respectivamente.

Las capturas `_samehand` del run 46997158671 muestran ambas manos en la nueva
asignación. La mano de apoyo del AK sigue abierta y no agarra el guardamanos;
el cuchillo tampoco tiene un agarre correcto. Falta verificar la anatomía de
palma/dorso en todos los ángulos y resolver agarre y deformación. Las anteriores
métricas del ajuste CCD/dirección se obtuvieron con manos intercambiadas y no
deben interpretarse como validación de esta nueva asignación.

### Mano del cuchillo y reflejo del visor

El usuario observó que el cuchillo debía aparecer en la mano derecha, pero la
captura `_samehand` parecía mostrar la izquierda. El control del jugador puede
reflejar horizontalmente el SubViewport completo; por eso la correspondencia
entre nombres L/R del esqueleto no demuestra la lateralidad de la mano que se
ve. En el montaje experimental del jugador ahora se pasa el estado real de ese
reflejo y, cuando existe, se intercambia el origen de los guantes antes de la
presentación. El visor de inventario no usa ese SubViewport y conserva su
asignación sin reflejo. `CLEAN_EXPERIMENTAL_SWAP_HANDS` permite forzar la
comparación, no constituye la configuración normal.

Pruebas headless: 1.135 verificaciones del jugador y 56 del visor sin fallos,
incluyendo ambos ajustes de lateralidad para AK y cuchillo. El run 46999746189
generó 100 capturas, incluyendo `_display_right` y `_display_left`. Esto verifica
que el indicador de reflejo llega al montaje y muestra el efecto de la prueba;
no certifica aún la anatomía ni el agarre. La captura del cuchillo muestra que
la mano continúa sin envolver correctamente el mango. Además, el reflejo del
SubViewport también invierte texto de las texturas; necesita revisión separada.

### Auditoría posterior a la corrección de lateralidad

El run 47007341438 capturó las dos pruebas previas de agarre usando la
asignación de manos que corresponde al reflejo real del jugador. En AK los dedos
se curvan, pero no rodean el guardamanos correctamente; en cuchillo tampoco se
constata contacto adecuado. No se activan como solución.

Las auditorías ahora permiten evaluar también la asignación sin intercambio con
`CLEAN_AUDIT_SAME_HAND=1`. Esto encontró 30 segmentos cuya dirección empeoraba
cuando una rotación proximal deshacía parcialmente el ajuste distal. Se
corrigió el algoritmo experimental para evitar esa regresión: 2.200 muestras,
4.401 verificaciones, cero fallos. El objetivo sigue siendo una dirección de
hueso, no la superficie del arma. Con esa asignación, el ajuste CCD a objetivos
del arma dio peor p99 de deformación 2,787 frente a 2,073 de referencia, y
elongación máxima 24,16 frente a 21,19 mm en 220 poses; acercar huesos no
resuelve el agarre de manera segura. La reconstrucción sigue sin activarse en
el juego normal. Las imágenes del run son evidencia de la prueba anterior a la
corrección de la regresión de dirección, no una validación de esta última.

### Ajuste experimental de nudillos

Se probó mover las cadenas de dedos hacia los nudillos animados del arma con
un desplazamiento limitado a 8 mm (`finger_knuckle_weight`, desactivado por
defecto), combinado con el CCD anterior. La auditoría para manos sin intercambio
comprueba en 1.100 muestras que el desplazamiento respeta el límite, no altera
las longitudes de las cadenas y no aleja el nudillo del objetivo: 5.500
verificaciones totales, cero fallos. Son objetivos de huesos, no de superficies.

En 220 poses, el peor p99 de deformación fue 2,739 y la elongación máxima
22,72 mm, frente a 2,073 y 21,19 mm de referencia para esa asignación. Las
136 capturas del run 47009673001 muestran que los dedos aún se apartan del
mango del cuchillo y que la mano del AK no lo rodea de forma natural. El
experimento no cumple el objetivo y no se activa en el juego. Hace falta una
solución basada en contacto real y límites de deformación, validada durante
las animaciones, no solo acercar articulaciones a otras articulaciones.

### Medición frente a la superficie del arma

`tests/CleanWeaponSurfaceAudit.gd` incorpora una medición geométrica: hace
skinning en CPU de las mallas del arma y del guante, selecciona un vértice
con influencia distal por dedo y calcula la distancia al triángulo de arma más
cercano en las poses centrales de `idle` e `inspect`. En el cuchillo mide solo
la mano del hueso objetivo R; en el AK mide ambas. Prueba el cálculo de punto a
triángulo con casos conocidos. `tools/test_clean_retarget.py` ejecuta ahora la
medición en AK y cuchillo, modelos 5030 y 5033, ambos clips. Un resultado sin
fallos significa que se pudo calcular la distancia, **no** que exista agarre.

En la asignación intercambiada del test aislado, sin ajuste: 60 muestras,
mediana 96,16 mm y p95 166,79 mm. Con CCD 0,5 y nudillos 1,0: mediana
31,56 mm y p95 74,36 mm; la mediana de los cinco puntos del cuchillo 5030 en
`inspect` queda en 74,00 mm. Con asignación sin intercambio y el mismo ensayo,
la mediana global es 30,84 mm y p95 59,94 mm. Estas cifras no son directamente
las métricas de pantalla: se miden en un proyecto aislado sin el reflejo 2D y
no garantizan poses ni lados idénticos a todos los casos del juego.

Limitaciones: se muestrea un único vértice por dedo, se usa el triángulo más
cercano de cualquier parte del arma (no necesariamente el mango), la distancia
es sin signo (no detecta penetración), y hay poses donde una mano no debe estar
agarrando. No usar estas cifras como criterio de aceptación ni afirmar que el
contacto está resuelto; sirven para evaluar una futura adaptación a superficies
y detectar que acercar huesos no basta.

### Prototipo puntual sobre superficie y capturas nuevas

Se incorporó `tests/CleanSurfaceGripProbe.gd`, un experimento **solo para
pruebas**, que en un fotograma toma un vértice distal de cada dedo y gira
huesos con pasos de hasta 12° hacia el triángulo visible más cercano del arma.
No forma parte del montaje de juego ni se aplica durante una animación. En una
prueba headless del cuchillo, los cinco puntos pasaron de 604,96 mm a 330,19 mm
como suma de distancias (no son medidas por dedo ni prueba de agarre). La
integración del jugador pasó 1.137 verificaciones y el visor 56, sin fallos.

El run 47200314622 generó 142 capturas, incluyendo `_surfaceprobe`: en el AK
los dedos se aproximan al guardamanos, pero no está demostrado que lo rodeen
sin atravesarlo; en el cuchillo algunos dedos permanecen separados o doblados
de forma no natural. La prueba usa el triángulo de arma más cercano, que puede
no pertenecer al mango, distancia sin signo y una sola muestra por dedo; no
previene interpenetración, no verifica deformación ni continuidad temporal.
No es una solución ni debe activarse como tal.

Durante la integración se corrigió la auditoría para ignorar mallas ocultas y
partes de agentes/guantes al construir la superficie del arma. Por esa razón,
las mediciones anteriores en esta sección no son estrictamente comparables con
las de esta versión. La nueva medición aislada con asignación sin intercambio y
sin ajuste produjo 60 muestras, mediana 62,52 mm y p95 149,59 mm. Se trata de
un indicador diagnóstico, no de un umbral de calidad o contacto físico.

### Segundo prototipo: objetivos de superficie guiados por animación

Se añadió una variante de `CleanSurfaceGripProbe` que fija un punto del arma
cercano a cada articulación distal animada, en vez de cambiar continuamente
al triángulo más cercano al vértice del guante. Es una prueba de un fotograma,
no se utiliza en el juego ni corrige todas las poses. En el cuchillo, la suma
de cinco distancias a esos objetivos bajó de 690,02 a 496,57 mm. Las pruebas
headless del jugador y del visor pasaron 1.139 y 56 verificaciones, sin validar
contacto ni anatomía.

Las 148 capturas del run 47210483820 (`*_guidedprobe`) muestran dedos del AK
fuera de posición y un dedo del cuchillo todavía alejado del mango. El método
no comprueba penetración, la continuidad temporal ni la deformación de toda la
malla, y los objetivos pueden estar en una parte inadecuada del arma. No se
considera un agarre correcto y sigue desactivado. Falta diseñar y validar una
solución con regiones de agarre por arma, restricciones anatómicas, medición
de penetración y pruebas a lo largo de todas las animaciones.

### Prueba de región local de agarre

Se ensayó una región geométrica que limita los triángulos candidatos a 90 mm
de la muñeca animada y mantiene fijo el objetivo de cada dedo. Es una esfera
heurística, no una identificación semántica del mango o guardamanos, y está
limitada a un fotograma de prueba. En el cuchillo la suma de distancias de
cinco muestras a sus objetivos bajó de 686,21 a 521,71 mm; 1.141 checks de
integración y 56 del visor no detectaron errores de ejecución. Esos números
no miden interpenetración ni prueban un agarre correcto.

Las 154 capturas del run 47214993700 muestran que el experimento aún deja dedos
separados y produce posiciones poco naturales en cuchillo y AK. Se descarta
como solución para el juego y sigue fuera de runtime. Para avanzar se requiere
identificar regiones de agarre reales por arma y validar volumen de contacto,
límites anatómicos y continuidad en todas las animaciones; el resultado previo
no permite garantizar ausencia de intersecciones.

### Dirección de los dedos del cuchillo indicada por el usuario

El usuario corrigió la dirección: en la vista presentada los dedos deben ir
hacia la izquierda, donde está el mango. Se ensayó una meta fija hacia la
izquierda de pantalla para cuatro dedos, sin mover el pulgar; la dirección se
convierte mediante la cámara y el reflejo real del SubViewport. Esta prueba es
un solo fotograma, no una animación ni una solución integrada al juego.

Las pruebas headless procesaron cuatro dedos y redujeron la suma de distancia
a sus metas visuales de 360,00 a 102,98 mm; integración del jugador: 1.143
verificaciones, visor: 56, sin fallos. El run 47228845939 produjo 156 capturas.
En `_leftwardprobe` los dedos aparecen hacia la izquierda en la vista general,
pero el primer plano muestra que permanecen extendidos en vez de envolver el
mango. La meta no usa contacto físico ni controla penetración o deformación, y
no ha sido validada en movimiento. No debe activarse por defecto ni presentarse
como agarre final.

### Ensayo de cierre adicional de la mano

A petición del usuario se probó añadir a la meta hacia la izquierda una
componente de 40 mm hacia el nudillo, con el propósito de doblar los cuatro
dedos sin alterar el pulgar. La prueba sigue siendo solo un fotograma y no se
utiliza en el juego. El run 47232804850 produjo 158 capturas; las pruebas
headless pasaron 1.145 checks de jugador y 56 de visor, sin evaluar contacto.

En `_curlprobe`, pese al cambio de objetivo, los dedos aún se ven extendidos
al otro lado del mango y no se aprecia un cierre satisfactorio. La distancia a
una meta sintética no demuestra que estén doblados alrededor del cuchillo ni
que eviten interpenetración. Por ello el prototipo no se considera una solución
y permanece desactivado; hace falta corregir flexión en las articulaciones y
validar contacto y deformación en movimiento.

### Prueba de flexión adicional de articulaciones

El usuario indicó que los dedos aún deben cerrarse más. Se probó añadir hasta
35° de flexión al segmento medio después de orientar los dedos hacia la
izquierda; es un experimento de un fotograma, no se integra al juego. Las
pruebas headless ejecutaron 1.146 checks de jugador y 56 de visor sin fallos,
pero no miden contacto ni deformación completa. El run 47236104532 generó 160
capturas.

En la captura `_flexprobe` el resultado no muestra un cierre satisfactorio:
los dedos visibles siguen extendidos detrás del mango. No se ha verificado si
atraviesan la geometría ni la continuidad de la animación. El ensayo queda
como diagnóstico y no se considera una corrección final.

### Ensayo de flexión más profunda

A petición del usuario se agregó una comparación de flexión de hasta 80° en
la articulación media de los cuatro dedos, después de dirigirlos hacia la
izquierda. Es una pose fija de prueba, no cambia el juego normal. La prueba
headless terminó con 1.147 verificaciones de jugador y 56 de visor sin fallos;
estos checks solo prueban ejecución, no contacto ni ausencia de penetración.

La suma de distancias a las metas sintéticas de pantalla fue 277,04 mm para
la flexión más profunda (frente a 156,43 mm con 35°); esas metas no son la
superficie del mango y no permiten decidir si la nueva pose es mejor. La
revisión gráfica queda pendiente; no activar ni afirmar que el agarre mejoró
hasta disponer de capturas y revisar las puntas de los dedos y la deformación.

### Revisión de flexión profunda y prueba de puntas

La captura pendiente de la variante de 80° se recuperó mediante el run
47241822117. En la imagen `_deepflexprobe` los dedos siguen extendidos y no
alcanzan el mango de forma convincente; no se activa esa variante.

Se añadió una prueba puntual adicional que, después de orientar los dedos a la
izquierda, rota también la articulación distal hacia la superficie más cercana
del cuchillo y rechaza movimientos que aumenten la distancia a esa superficie.
La ejecución del jugador pasó 1.148 comprobaciones y el visor 56. El run
47405788959 produjo 164 capturas; en `_tipfitprobe` algunos dedos aparecen más
doblados, pero quedan fuera del mango y la pose aún no es un agarre aceptable.
El triángulo más cercano puede no ser el mango, las distancias son sin signo,
y el experimento no controla penetración, deformación completa ni movimiento.
Sigue fuera de la implementación de juego.

### Referencias del usuario: inspección e idle

La primera imagen facilitada por el usuario es la referencia del cuchillo
**durante inspección**: mano derecha, dedos cerrados alrededor del mango. La
segunda es la referencia de la postura normal **en reposo y al caminar**:
ambas manos en la vista de primera persona, cuchillo sujeto en la derecha. Son
poses distintas y la transición debe respetar las animaciones existentes. Las
capturas anteriores no cumplen aún la primera referencia; no se debe usar la
pose de inspección como sustituto de idle. Se añadieron dos muestras estáticas
del clip idle para revisar por separado. Esas muestras no representan una
prueba de movimiento ni prueban contacto o ausencia de penetración.

### Corrección de separación entre dedos

El usuario aclara que los dedos no deben quedar separados entre sí. Para el
agarre del cuchillo, comprobar visualmente los cuatro dedos contiguos cerrados
juntos alrededor del mango, además del contacto con el mango y sin que las
mallas se atraviesen. Evaluar la postura de inspección por separado de idle y
caminar, incluidas las transiciones; no basta con reducir una distancia entre
puntas en una imagen fija. El pulgar debe posicionarse anatómicamente para
sujetar el mango. Las pruebas experimentales anteriores no demuestran que se
cumplan estas condiciones y no se activan en juego.

### Prueba de proximidad entre dedos

En pruebas se agregó un paso que acerca cuatro muestras distales a metas
separadas provisionalmente 14 mm, tras la prueba de orientación y ajuste de
puntas. En un fotograma de inspección la suma de distancias a esas metas bajó
337,74 → 67,73 mm (1.150 comprobaciones del jugador y 56 del visor pasaron).
No es una medición de separación entre superficies, contacto con el mango ni
penetración, y no valida anatomía, animación o agarre en idle/caminata. La
prueba queda fuera de gameplay hasta revisión visual y validación apropiada.
La ejecución gráfica anterior falló antes de publicar las capturas idle; se
conserva diagnóstico si vuelve a fallar.

Revisión visual del run 47422195829: el prototipo de proximidad deformó y
separó visiblemente los dedos en vez de producir el agarre de referencia; no
se debe activar. La captura idle recuperada muestra ambas manos, pero la mano
que sostiene el cuchillo permanece abierta; tampoco está aprobada. La ejecución
gráfica produjo 168 imágenes y terminó con un error; el fragmento conservado
no identifica la causa, por lo que se amplió la extracción de diagnósticos.
Las capturas son fotogramas estáticos, no prueba de caminar ni de transiciones.

### Comparación aislada de brazos alternativos

A pedido del usuario se preparó una prueba que descarga por hash de blob y
únicamente en el proyecto temporal tres candidatos: GDQuest `fps_arms.glb`
(`07cd2d7315a758d00f679c027c9e9aaa63183165`, arte CC BY-NC-SA 4.0), WRAD
`arms.glb` (`be023c46705bf8571e9ab97dbd3e71d2f18f8473`, CC0) y CS2 MultiRig
`v_glove_sporty.glb` (`c6367aade639b5e12594a4a4562562f30000c17f`, licencia de
los recursos no declarada). Los modelos originales no se copian al proyecto ni
se activan en juego. Se renombran huesos en una copia temporal para la prueba y
se usa un retarget preliminar de reposo al esqueleto de cada arma. Se capturan
AK idle y cuchillo idle/inspección, sin afirmar contacto, calidad o compatibilidad.
El cuarto candidato CSS tiene otro rig y se convierte de SMD a GLB solo para
esta prueba; utiliza un material gris de diagnóstico, no la textura original.

El run 47434035411 generó 15 capturas de los tres candidatos con cero errores
al capturar. Revisión visual: ninguno muestra todavía un agarre aceptable. En
idle los dedos se ven abiertos; en inspección no rodean el mango como en la
referencia, y en la AK hay manos desalineadas. GDQuest aparece en colores de
máscara porque esta prueba carga el GLB sin su sistema de materiales del demo;
CS2 Sport aparece sin los acabados deseados, y WRAD usa su acabado básico y
estética de baja resolución. Las imágenes muestran únicamente esta adaptación
preliminar, no una prueba de que los modelos originales sean inviables. No se
validaron caminar, transiciones, penetración ni cobertura de acabados/agentes.

El conversor de referencia CSS conserva la jerarquía y pesos del SMD y crea
un GLB temporal sin animaciones propias ni textura original. La comparación
reutiliza las animaciones de las armas mediante mapeo experimental de huesos;
no implica compatibilidad demostrada ni autorización para distribuir recursos
Valve. La conversión no se activa ni incluye en el juego.

Revisión del run 47438200508: la conversión CSS se importó y se produjeron 20
capturas de los cuatro candidatos (cero errores de captura). En CSS, el
cuchillo en inspección sigue sin estar rodeado por los dedos y la muñeca se ve
desalineada; en idle la mano permanece abierta. En la AK el brazo/mano muestra
solapamientos o deformación visibles. El material blanco/gris es provisional;
estas imágenes no acreditan calidad ni corrección de la conversión SMD. La
prueba no valida caminata, animaciones completas, contactos ni penetración y
permanece fuera de gameplay.

### Guantes y brazos de ShadowNigth/archi

La revisión de `archi` en `43b46172606a31759637c90378782390f374c1ee` encontró
SMD de manos y mangas por equipo y familia (`Sport_gloves/Knife Rig`, `Rootns
Rig`, `Saseky Rig`), junto a texturas de acabados y mangas. El proyecto ya
incluye conversiones antiguas de los cinco SMD de guantes Rootns para cada
viewmodel y sus acabados, descritas en `tools/source/README.md`; los SMD de
mangas no forman parte de esas conversiones. El repositorio no declara licencia.

Se agregó una prueba aislada que usa las mallas Rootns ya convertidas con sus
texturas Amphibious FT, vinculadas directamente al esqueleto animado del arma.
Para la prueba se conservan mangas reconstruidas existentes; aún no se han
convertido ni probado las mangas SMD de Archi. Es una evaluación estática, no
un reemplazo activo ni una aprobación de los agarres o la geometría.

El run 47439356457 generó 25 imágenes sin errores de captura. La inspección
muestra que los cuatro dedos del guante Archi permanecen extendidos y separados,
sin rodear el mango; la AK también requiere revisión detallada y no se han
verificado penetraciones. Las capturas solo muestran fotogramas, no caminata ni
transiciones. Los resultados no cumplen todavía el agarre solicitado.

Se habilitó la integración de los guantes Archi como prueba **opt-in**, tanto en
el jugador como en el visor, con el esqueleto y las animaciones del arma y las
mangas de agente reconstruidas. Activación desde el proyecto descomprimido:

```sh
CS15_CLEAN_VIEW_EXPERIMENTAL=1 CS15_ARCHI_GLOVES_EXPERIMENTAL=1 tools/godot/godot --path .
```

Solo se instalan si existe la conversión y todas las mallas, huesos y texturas
se encuentran; si no, se conserva el montaje clean. La opción queda desactivada
por defecto mientras el agarre sea inadecuado. Pruebas headless: jugador 1156 y
visor 59 comprobaciones, sin errores; no demuestran calidad visual, ausencia
de penetración ni disponibilidad de todos los acabados. Las mangas SMD de
Archi siguen pendientes, al igual que la verificación de derechos de uso.

### Muestras temporales y tomas de Archi

El run 47440669316 probó la ruta opt-in real del jugador: AK idle y cuchillo
idle al 0 % y 50 %, y cuchillo inspect al 0 %, 25 %, 50 %, 75 % y 90 %, con
primeros planos frontal, lateral y superior en el 50 %. Los vértices del guante
obtenidos por skinning CPU fueron finitos en esas nueve muestras; la ejecución
capturó 39 imágenes de todos los candidatos sin errores. Jugador: 1156 checks;
visor: 59. Esto no detecta penetraciones, colisiones, deformaciones admisibles
ni valida continuidad o desplazamiento en partida.

Revisión visual: la inspección en 25 % y 75 % muestra dedos más cerrados, pero
en 50 % quedan separados y sobresalen; el primer plano superior muestra
estiramiento de la malla de la mano. En los detalles de AK se ven zonas de
contacto aparente, pero las tomas no permiten certificar ausencia de intersección.
El idle del cuchillo mantiene la postura de dos manos, sin certificar agarre.
No se simuló caminar ni se evaluaron transiciones entre animaciones. Mantener
la integración opt-in hasta solucionar y validar estos problemas.

### Investigación del puño del guante Archi

El usuario identifica el acabado del extremo del guante en la cara inferior;
se debe corregir solo esa zona sin voltear la mano entera. Las mallas de Archi
contienen superficies que mezclan vértices del puño y dedos, por lo que cambiar
una textura completa también modificaría otras partes. Como diagnóstico aislado
se permite girar 180° únicamente los inverse binds de los dos huesos ForeTwist,
alrededor del eje antebrazo–mano. Las pruebas comprueban que los demás binds no
cambian (1225 checks jugador y 59 visor). Esto puede separar o deformar el puño,
y requiere revisión desde varias cámaras: no es una corrección aprobada y
en ese momento solo se activaba con `CS15_ARCHI_CUFF_FLIP_TEST=1`.

Revisión del run 47442064657: el giro aislado cambia el acabado visible en el
puño de la AK, pero produce bordes abiertos, polígonos desplazados y separación
entre guante y manga; en cuchillo idle la unión queda claramente deformada.
Por tanto no se aplica como arreglo. Las 58 capturas finalizaron sin errores y
los checks de jugador/visor pasaron (1225/59), pero esas verificaciones no
miden costuras ni apariencia. Es necesario una corrección localizada de la malla
apropiadamente cosida y verificar los UVs y ambas caras para cada pose/acabado.

### Giro solicitado solo para AK

Por indicación del usuario, la integración Archi experimental aplica el giro
solo a `v_ak47`; el cuchillo y demás armas conservan los binds originales.
Se verificaron los binds comparándolos con las mallas originales: únicamente
dos ForeTwist de AK cambiaron y los del cuchillo no cambiaron. Jugador: 1338
comprobaciones; visor: 59, sin errores. El giro de AK conserva los defectos de
costura previamente observados; no representa una corrección final y la
integración Archi permanece opt-in.

### Guantes Sport Archi en el catálogo completo

Al elegir un acabado Sport, el jugador y el visor intentan instalar los guantes
Archi sin variables de entorno. Amphibious Field-Tested es la selección inicial;
las demás opciones siguen disponibles. El giro del puño sigue limitado a AK y
los cuchillos conservan los binds originales. Si falla el montaje, se conserva
la ruta de respaldo; no se garantiza calidad visual por el mero montaje.
`CS15_CLEAN_VIEW_EXPERIMENTAL=0` o `CS15_ARCHI_GLOVES_EXPERIMENTAL=0`
permiten desactivar esta ruta para comparar.

La revisión de 65 modelos cubre un fotograma idle por arma y variante de cuchillo,
no demuestra agarre, costuras cerradas, colisiones, inspección o caminata. La
costura de AK y los agarres siguen pendientes de corrección. Los guantes usan
mangas clean existentes, no las mangas Archi. Las capturas anteriores de la
revisión reducida pueden mostrar cuchillos blancos si faltaban sus texturas.

### Diagnóstico de los extremos de guantes (revisión de puños)

Se compararon las muñecas de AK, AWP, Glock y cuchillo, incluyendo idle y tres
momentos de inspección del cuchillo. Los guantes Rootns convertidos y las mangas
clean de agentes proceden de rigs distintos: en las imágenes se observan bordes
desplazados o atravesados. En AK permanece además la deformación derivada del
medio giro de los binds ForeTwist que solicitó el usuario.

Se probó `CS15_ARCHI_CUFF_RIGID_TEST=1`, que remapea los binds ForeTwist a la
mano conservando su transformación de reposo y el giro exclusivo de AK. La prueba
no resolvió la unión: en el cuchillo cambia la forma del borde y sigue solapándose
con la manga; en la AK no corrige la abertura. Por tanto permanece desactivada y
no debe considerarse una solución. Las comprobaciones de binds/valores finitos
no certifican continuidad, colisiones, ni calidad visual. La revisión de cuatro
modelos tampoco demuestra que el resto de modelos o poses estén corregidos.

La corrección requiere reconstruir y ajustar conjuntamente el borde del guante y
la manga desde las fuentes, manteniendo orientación y animación, y después
comprobar ambos lados en todos los modelos y fases de movimiento. Referencia de
pruebas: `docs/clean_view_evidence/cuff_review_status.txt` y capturas
`cuff_original_*`/`cuff_rigid_*`.

#### Ensayo de mangas Rootns originales

Se convirtió para diagnóstico `Ct Arms/ct_1.smd`, `ct_2.smd`, `ct_3.smd`
y `sleeve.bmp` del mismo rig Rootns que los guantes. Es una prueba aislada,
no sustituye las mangas de los agentes en el juego. Las referencias tienen
esqueletos distintos en orden y tamaño, y se remapearon por nombre al rig del
guante; se respetó el winding según el determinante del target. Se compararon
cuatro armas, ambos lados y tres puntos de inspección del cuchillo, con y sin
rotación de la manga en AK. 84 capturas; 1450 y 59 checks sin fallos.

Resultado visual: la manga de la misma fuente cubre gran parte del puño, pero
quedan fragmentos del guante atravesando la tela en el cuchillo; girar la manga
no corrige la deformación propia del puño de AK. Además sustituir las mangas por
una sola textura CT perdería la apariencia de los demás agentes. Por ello no se
ha activado como solución: sigue pendiente ajustar la geometría y validar todos
los agentes, armas y animaciones. La prueba es reproducible con
`tools/source/build_archi_sleeve_test.py` y `.github/workflows/cuff-review.yml`.

#### Instalación de la manga Rootns CT solicitada

Tras la comparación, el usuario pidió aplicar esa manga a todas las armas y
cuchillos. Hay 43 conversiones de manga Rootns CT en
`assets/models/archi_sleeves/`; las variantes de cuchillo reutilizan el modelo
`v_knife`. Los recursos se incluyen en `packs/archi_sleeves_000.pak` y el índice
verifica su SHA-256. Al seleccionar un acabado Sport, la instalación conserva
los clips y el giro de guante solo en AK. La manga no recibe ese giro. Si falta
el recurso o falla el mapeo, se conserva la manga clean del agente.

**Limitaciones:** esta elección usa el mismo acabado de manga CT para todos los
agentes, no preserva sus texturas individuales. El guante puede atravesar la
manga (visible en el cuchillo) y la abertura de AK no está corregida. Las pruebas
no certifican agarre, costura, penetración ni todas las poses. Puede desactivarse
solo la manga Rootns con `CS15_ARCHI_SLEEVES=0`.

Para regenerar desde la revisión `43b46172606a31759637c90378782390f374c1ee`,
usar `python -m tools.source.build_archi_sleeve_test RUTA/Sport_gloves
assets/models/archi_sleeves --all` con numpy y Pillow. Para la primera adición
al pack se utilizó `tools.source.append_sleeve_pack` sobre un pack aislado;
para cambios posteriores se debe regenerar mediante `python tools/pak.py pack`.
