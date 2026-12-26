# Mapa de Xiuhcóatl

La [portada](README.md) explica el nombre del proyecto y el cambio de base en la versión 2.0. Los detalles de compilación, dependencias, pruebas, instalación y reversión están en la [guía del escritorio independiente](escritorio/LEEME.md).

| Bloque de la versión 2.0 | Ruta en `main` |
| --- | --- |
| Arranque, reglas, monitores y atajos | [escritorio/hypr](escritorio/hypr/) |
| Barra, dock, reloj, notificaciones y paneles | [escritorio/shell](escritorio/shell/) |
| Inicio Órbita, cajón, medidores y personalización | [escritorio/qml](escritorio/qml/) y los archivos C++ de [escritorio](escritorio/) |
| Ilustraciones, fuentes de los iconos y generadores | [escritorio/art](escritorio/art/) y [escritorio/tools](escritorio/tools/) |
| Recursos compilados y fondos | [escritorio/assets](escritorio/assets/) y [escritorio/fondos](escritorio/fondos/) |
| Aplicación del perfil y recuperación | [escritorio/instalar.py](escritorio/instalar.py) y [escritorio/migracion.py](escritorio/migracion.py) |
| Pruebas de Qt y de una sesión de Hyprland aislada | [escritorio/tests](escritorio/tests/) |

La rama `xiuhcoatl-v2` contiene el mismo árbol que `escritorio/`. Al trabajar sobre ella se omite el prefijo. Para incorporar cambios desde esa rama se puede usar `git subtree merge --prefix=escritorio xiuhcoatl-v2` en una copia limpia de `main`.

El resto de las rutas anteriores a esta integración conserva el historial y el empaquetado de la serie 1.x. El [manual de la serie 1.x](README-1.x.md) documenta esa estructura. Los instaladores anteriores ubicados en la raíz pertenecen a la serie 1.x.
