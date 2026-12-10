# HUD inspirado en CS2

El marcador incorpora placas de color de equipo alrededor del reloj y mantiene los retratos reales de los jugadores. La zona inferior utiliza fondos translúcidos para dinero, vida, blindaje y munición; una línea indica la vida restante. La ranura activa del inventario se destaca con una barra lateral. El radar circular, las tarjetas de bajas, las alertas y el editor de posición, escala, opacidad y color siguen disponibles. Se mantienen los colores personalizados guardados; el rojo de vida crítica y las advertencias de munición tienen prioridad.

`python3 tools/test_hud_cs2.py` comprueba el HUD con un jugador real en un proyecto aislado. Con `--capture-dir` y una pantalla gráfica guarda imágenes de una pequeña escena de prueba, no de una partida completa.
