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
comprobó la recuperación bit a bit de los 6247 archivos empaquetados.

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
Esto no acredita agarre, materiales, deformación ni aspecto visual. No se ha repetido la auditoría de deformación
ni se han recuperado los acabados o el ensamblador experimentales perdidos.

Pendiente: reconstruir y empaquetar todos los acabados; auditar deformación,
selección de superficies de manga y animaciones; implementar y probar montaje,
visor y juego; revisar visualmente el agarre y costuras; solo entonces retirar
la implementación previa y preparar una única descarga editable. Conservar la
orientación de guantes aprobada por el usuario, sin invertirla por suposición.
