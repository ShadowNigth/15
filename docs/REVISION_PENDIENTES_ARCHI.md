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
