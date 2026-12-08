# Ampliación de skins para armas de fuego

Las opciones marcadas **CS2 catalog** de la imagen provienen de las texturas horneadas de [zh667/ScCsgoKnives](https://github.com/zh667/ScCsgoKnives/tree/1eb8067fd0b7214df5bccf3ac3807fbaa3aee70d); los nombres y paint kits se identificaron usando [SteamDatabase/GameTracking-CS2](https://github.com/SteamDatabase/GameTracking-CS2/tree/1a3016b053eb006daaf741396f0d0416388519ca). Las marcadas **cs2go**, incluidas las nuevas, proceden de [3kh0/cs2go](https://github.com/3kh0/cs2go/tree/fb970df0ee8175d9b212d310f6a928f9f61014f2). No se han obtenido de una tienda ni del inventario de Steam.

Se añadió una apariencia por cada una de las 34 armas de fuego compatibles; se conservan las 68 anteriores de cs2go y las demás opciones. No se han añadido acabados de cuchillos, granadas, C4 o Zeus: son categorías distintas y la fuente fijada no ofrece pinturas HD compatibles para Zeus en este catálogo. Algunos nombres clásicos usan el modelo moderno equivalente de la fuente (por ejemplo, P228/P250, M3/Nova, TMP/MP9 y Scout/SSG08), por lo que no son texturas originales de CS 1.5.

Las pinturas se componen sin conexión con desgaste 0,07 y semilla 1, y se transfieren geométricamente a las UV del modelo instalado. Son aproximaciones de color de 512 píxeles, no el compositor oficial ni desgaste ajustable. La correspondencia puede dejar defectos, especialmente en piezas pequeñas; las pruebas automáticas no sustituyen la revisión visual. No se modificaron guantes ni animaciones. Los derechos de Valve y autores corresponden a sus titulares; la disponibilidad pública no demuestra permiso de redistribución.

| Arma del juego | Nuevo acabado cs2go |
| --- | --- |
| ak47 | Crane Flight |
| aug | Creep |
| awp | Queen's Gambit |
| bizon | Thermal Currents |
| cz75 | Pink Pearl |
| deagle | The Daily Deagle |
| elite | Angel Eyes |
| famas | Vendetta |
| fiveseven | Fraise Crane |
| g3sg1 | New Roots |
| galil | Green Apple |
| glock18 | Fully Tuned |
| m249 | Sage Camo |
| m3 | Currents |
| m4a1 | Party Animal |
| m4a4 | Zubastick |
| mac10 | Snow Splash |
| mag7 | Resupply |
| mp5navy | Focus |
| mp7 | Coral Paisley |
| negev | Wall Bang |
| p2000 | Royal Baroque |
| p228 | Sleet |
| p90 | Straight Dimes |
| revolver | Mauve Aside |
| sawedoff | Crimson Batik |
| scout | Memorial |
| sg550 | Zinc |
| sg552 | Basket Halftone |
| tec9 | Banana Leaf |
| tmp | Urban Sovereign |
| ump45 | Continuum |
| usp | Sleeping Potion |
| xm1014 | Mockingbird |

## Verificación y reproducción

`python3 tools/pak.py unpack` restaura las texturas editables; `python3 tools/pak.py verify --deep -j 2` comprueba la integridad. `python3 tools/test_extra_weapon_skins.py` comprueba selección, textura y materiales en vista, sostenida y caída con Godot 4.3 en un proyecto reducido. El informe `data/cs2go_cosmetics.json` conserva IDs, origen, hashes y errores de reproyección.

Para agregar otra tanda se requieren las dependencias descritas en `docs/CS2GO_COSMETIC_BATCH.md`, ejecutar `python -m tools.source.expand_cs2go_cosmetics --per-weapon 1` y empaquetar los nuevos PNG con `python tools/append_skin_pack.py` (o usar `python tools/pak.py pack` para una reconstrucción completa). La herramienta agrega las opciones nuevas sin borrar las anteriores; no modifica agentes ni guantes.
