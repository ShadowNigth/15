# Optimización: primera pasada para gama media

Se priorizó reducir trabajo de CPU sin cambiar la calidad gráfica ni modificar los modelos, las animaciones, el comportamiento de los botones o las mangas CT.

* **Guantes Sport con mangas CT:** al instalar correctamente ambos sustitutos, las mallas originales de manos/mangas quedan ocultas; se desactiva la actualización de su adaptador de pose. Las mallas CT y los guantes usan el esqueleto nativo, que sigue animándose. Si no se instalan las mangas o se desactivan, se mantiene la actualización de las mangas originales visibles. El acabado clásico no cambia.
* **Navegación de bots:** la búsqueda del punto cercano sin consulta de visibilidad selecciona el mínimo sin ordenar la lista completa. Ante empate exacto se usa el ordenamiento anterior, y con físicas se mantiene el algoritmo original. Las penalizaciones, restricciones, rutas y decisiones no se cambian.

## Mediciones y comprobaciones

- `python3 tools/test_bot_navigation_optimization.py`: compara 2108 resultados contra el algoritmo anterior en los datos de Dust2, Nuke e Inferno, incluidos empate, caída fuera de mapa, inicio de marcha y nodos prohibidos. En una ejecución headless en este entorno, el lote de 1053 búsquedas pasó de 507,9 ms a 214,5 ms; son **micropruebas de esa función**, no FPS de una partida.
- `CLEAN_RETARGET_BENCHMARK=1 python3 tools/test_clean_player_integration.py --animation-audit`: 1654 comprobaciones de jugador y 59 del visor sin fallo; 65 modelos / 974 clips / 544877 comprobaciones de animación sin fallo. En una ejecución headless, 200 actualizaciones de retargeting que ahora se omiten tardaron 56,69 ms en conjunto; no es una medición de FPS ni una garantía del ahorro en otro equipo.
- Los resultados pueden variar según equipo y mapa. La auditoría numérica no demuestra ausencia de clipping y no sustituye pruebas de partida real, GPU, latencia, memoria o tiempo de carga.

No se ha reducido el tamaño de los paquetes ni se han medido todavía las cargas y la RAM del juego completo. Los recursos históricos de pruebas T permanecen inactivos dentro de los packs.

## Segunda pasada: cambio de arma

La selección de superficies del agente (en especial el filtrado del modelo Leet) se repetía cada vez que se montaba un arma. Se reutilizan las mallas filtradas del agente para instancias equivalentes; la caché mantiene como máximo 24 entradas y expulsa las más antiguas. El modelo, el skin, el nombre de malla y la selección de manos forman parte de la clave. Los materiales de guantes y sus acabados siguen generándose por separado. La caché conserva recursos adicionales hasta el límite, por lo que no se afirma que reduzca el pico de RAM.

Una prueba headless midió 12 cambios calientes entre AK y cuchillo, con Leet y Sport/CT: **2129,44 ms antes y 1214 ms después**, en ejecuciones separadas en este entorno. Incluye el montaje del visor, no una carga de mapa ni los FPS. La comparación es indicativa y puede variar. Se comprobaron instalación CT, reutilización, limpieza y expulsión de la caché; la prueba de animación de 65 modelos/974 clips terminó sin fallos numéricos. No se ha medido una partida completa ni la memoria total.
