# Skins nuevas de cuchillos

Se añaden **Case Hardened, Crimson Web y Slaughter** para 20 modelos: Bayonet, Bowie, Butterfly, Survival, Paracord, Classic, Falchion, Flip, Gut, Karambit, Kukri, M9 Bayonet, Navaja, Nomad, Shadow Daggers, Skeleton, Stiletto, Huntsman, Talon y Ursus. Son 60 opciones nuevas, además de los acabados que ya tenía el proyecto. Se eligen en el arsenal después de seleccionar el modelo de cuchillo.

Los dos cuchillos de equipo predeterminados CT/T y el cuchillo original de CS 1.5 conservan sus apariencias anteriores: no se encontró una correspondencia de pintura apropiada en este catálogo. No se modificaron modelos, animaciones ni guantes.

## Origen y límites

Las pinturas y sus descripciones proceden de [3kh0/cs2go, revisión fb970df](https://github.com/3kh0/cs2go/tree/fb970df0ee8175d9b212d310f6a928f9f61014f2), con composición fuera del juego, semilla 1 y desgaste 0,07. Cada imagen de 1024 × 1024 se asigna al material existente. El atlas base del catálogo se comparó con la textura de fábrica instalada de [ScCsgoKnives](https://github.com/zh667/ScCsgoKnives/tree/1eb8067fd0b7214df5bccf3ac3807fbaa3aee70d): hay coincidencia de color en la mayoría de modelos; Bowie tiene un tono base distinto y se verificó la coincidencia de estructuras del atlas, no de color. `data/cs2go_knife_finishes.json` contiene hashes y métricas por acabado.

No es el compositor oficial en tiempo real: el patrón y desgaste son fijos y la textura añadida solo aporta color, no nuevos mapas de brillo o relieve. La coincidencia del atlas y las pruebas numéricas no garantizan el aspecto final ni la ausencia de defectos: queda pendiente la revisión visual en juego. Los derechos corresponden a Valve y a los autores; acceso público no implica permiso de redistribución.

## Verificación y reconstrucción

- `python3 tools/pak.py unpack -j 2` restaura las imágenes editables.
- `python3 tools/pak.py verify --deep -j 2` verifica los paquetes.
- `python3 tools/test_knife_finishes.py` comprueba selección, menú y aplicación a modelos de primera persona, en mano y en el suelo con Godot 4.3, en un proyecto reducido.
- Para reconstruir: instalar las dependencias indicadas en `docs/CS2GO_COSMETIC_BATCH.md`, ejecutar `python -m tools.source.add_cs2go_knife_skins` y luego `python tools/append_skin_pack.py` para archivos nuevos. Si se modifican archivos ya empaquetados, usar `python tools/pak.py pack`.
