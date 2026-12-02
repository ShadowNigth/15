# Reconstrucción de guantes y mangas: trabajo en curso

**No está terminada ni integrada en el juego o visor.** La implementación
anterior sigue activa; no presentar este estado como versión de entrega.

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
todas las animaciones. La prueba de selección de
superficies y cobertura de huesos pasó 188.820 comprobaciones sin fallos para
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

El constructor de materiales y `CleanViewAssembly.gd` son independientes del
runtime activo. La prueba aislada `--materials` aprobó 73 comprobaciones de materiales,
630 de montaje/fallo seguro con cuatro armas, siete agentes y dos guantes más
la opción predeterminada, y 1.524 de correspondencia entre las selecciones y
sus fuentes. La cobertura numérica de la geometría predeterminada pasó 614.060
comprobaciones. `--all-finishes` también ensambla los 27 acabados en esas cuatro
armas con el agente SAS y verificó 1.188 condiciones, incluidos los tres mapas
de cada mano. El recorte de 5105 para manos predeterminadas es heurístico y no
está validado visualmente. Ninguna de estas pruebas acredita visor, juego,
imágenes, contacto ni costuras; no sustituye una prueba gráfica real.

Pendiente: probar el montaje con todas las combinaciones y animaciones y
verificar visualmente la selección de superficies; integrar y validar juego
y visor; revisar visualmente agarre, deformación y costuras; solo entonces retirar
la implementación previa y preparar una única descarga editable. Conservar la
orientación de guantes aprobada por el usuario, sin invertirla por suposición.
