# Menú de compra inspirado en CS2

El menú muestra todas las categorías a la vez en cinco columnas: equipo, pistolas, intermedio (escopetas, ametralladoras y subfusiles), rifles y granadas. A la derecha aparece una vista animada del personaje, con el artículo señalado; abajo se muestra el equipo que lleva el jugador. Los acentos, iconos y precios usan el color configurado para el HUD, incluido el modo RGB. El equipo y las granadas se presentan en español; los nombres propios de las armas se conservan. La rueda del ratón desplaza la cuadrícula si hay más artículos que filas visibles.

- Clic izquierdo: comprar; el botón × cierra el menú.
- B o Esc: cerrar; si se está usando una categoría numérica, Esc vuelve al nivel anterior.
- Atajos clásicos: 1–6 seleccionan categoría y 1–9 compran el artículo correspondiente. Los números pequeños de las tarjetas indican categoría y artículo.
- La visión nocturna ya no aparece ni en las tarjetas ni en los atajos de compra. Los objetos para el otro equipo no se muestran. Los precios, dinero, zona y tiempo de compra, inventario y reposición automática de munición siguen las reglas existentes del juego. Las tarjetas no sustituyen la validación de compra del jugador.

La interfaz está inspirada en la organización de CS2, no es una copia exacta: no incorpora la devolución de compras ni su sistema de equipamiento previo.

`python3 tools/test_buy_grid.py` ejecuta pruebas de integración en un proyecto reducido con Godot 4.3 y el PlayerController real. `--capture-dir` guarda capturas gráficas y requiere un servidor de pantalla.
