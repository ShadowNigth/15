# HUD inspirado en CS2

El marcador conserva el reloj y los retratos reales de los jugadores. Siguiendo la referencia, la zona inferior no lleva paneles opacos: dinero a la izquierda, vida subrayada, medalla central propia de cada equipo con líneas finas, munición y pequeño icono de bala junto al centro y armadura e inventario a la derecha. El radar es circular sin borde brillante. Las tarjetas de bajas, las alertas y el editor de posición, escala, opacidad y color siguen disponibles; la armadura se mueve con el grupo de equipamiento en el editor. Se mantienen los colores personalizados guardados; el rojo de vida crítica y las advertencias de munición tienen prioridad.

`python3 tools/test_hud_cs2.py` comprueba el HUD con un jugador real en un proyecto aislado. Con `--capture-dir` y una pantalla gráfica guarda imágenes de una pequeña escena de prueba, no de una partida completa.

## Efecto de baja

Una baja enemiga confirmada del jugador activa un haz naranja con base ancha y punta ascendente desvanecida y brillo que envuelve el emblema sin borde recto, destello cálido y pequeñas partículas sobre el emblema. El haz se desvanece mientras las tarjetas acumuladas permanecen hasta el cambio de ronda. Las bajas propias o del mismo equipo no activan el efecto. El color del haz es independiente del color elegido para el HUD; los emblemas de equipo y los contadores existentes se conservan.
