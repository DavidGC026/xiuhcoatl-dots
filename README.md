<p align="center">
  <img src="marca/logo-oro-256.png" alt="" width="104">
</p>

<h1 align="center">Xiuhcóatl</h1>

<p align="center"><strong>El escritorio de DVG OS para Hyprland</strong></p>

**Xiuhcóatl 2.0 dejó de usar Serpantinum.** Al iniciar Hyprland aparecen la barra, el reloj, el dock y el escritorio Órbita. Las aplicaciones se abren desde la barra o desde el botón dorado del dock. Ambos accesos funcionan con el ratón, incluso en una sesión VNC.

![Inicio de Xiuhcóatl con la taberna DVG, la esfera carmín, seis aplicaciones y los indicadores de memoria y almacenamiento](escritorio/docs/Inicio.png)

## ¿Qué significa Xiuhcóatl?

**Xiuhcóatl** viene del náhuatl y significa **«serpiente de fuego»**. En la tradición mexica es el arma de Huitzilopochtli, como explica [Noticonquista, de la UNAM](https://www.noticonquista.unam.mx/participante/724/724). En el escritorio, el nombre se refleja en el fuego de la taberna, el movimiento de la esfera y los tonos carmín y oro.

## Qué cambió en 2.0

La serie 1.x nació como una adaptación de [Serpantinum](https://github.com/ilyamiro/serpantinum). Desde 2.0, Xiuhcóatl tiene sus propios archivos de configuración de Hyprland, paneles, controles de sesión e Inicio. El escritorio funciona sin instalar ni ejecutar Serpantinum. El asistente de migración reconoce el perfil anterior para conservar algunas preferencias y poder restaurarlo.

**Código actual** · La carpeta [`escritorio/`](escritorio/) contiene la versión 2.0 completa. La rama `xiuhcoatl-v2` ofrece los mismos archivos directamente en la raíz. En `main` se conservan las rutas de la serie 1.x para quienes aún mantienen el paquete 1.1.2 de DVG OS. Las [instrucciones de 1.x](README-1.x.md) corresponden a esa versión.

Hyprland sigue gestionando las ventanas. Quickshell dibuja la barra y los paneles. Órbita, escrito en C++ y Qt Quick, muestra el cajón de aplicaciones y se mantiene detrás de las ventanas. Cuando las ventanas cubren Inicio, la animación de la esfera se pausa.

## Muévete por el escritorio

| Acción | Con el ratón | Con el teclado |
| --- | --- | --- |
| Mostrar Inicio y volver al trabajo | Pulsa **Inicio** y vuelve a pulsarlo | **Alt + F1** |
| Buscar una aplicación | Pulsa **Aplicaciones** o la cuadrícula dorada | **Alt + F2**, **Super** sola o **Super + D** |
| Abrir los ajustes | Clic derecho en **Inicio** | **Super + H** |
| Controlar el brillo, el audio y las conexiones | Pulsa los deslizadores de la barra | **Super + B** |
| Abrir el calendario | Pulsa la hora | **Super + S** |
| Ver todos los atajos | En el centro de control, pulsa el teclado | **Super + F1** |

![Cajón de aplicaciones con búsqueda, categorías de Linux y Android y una fila de favoritas](escritorio/docs/Aplicaciones.png)

Con clic derecho en una aplicación puedes colocarla en Inicio, fijarla entre las favoritas o vincularla a la esfera. Si tienes instalado Jarvis, puedes abrirlo desde ahí. Las aplicaciones de Waydroid aparecen en la pestaña Android cuando el sistema publica sus accesos.

## Prueba la versión independiente

Si estás en `main`, entra primero en `escritorio/`. Si estás en la rama `xiuhcoatl-v2`, usa la raíz. Estos comandos compilan Órbita y abren una vista previa en una ventana. Necesitas CMake, Ninja, un compilador C++20, Qt 6, LayerShellQt y GIO.

```sh
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DDVG_TESTS=ON
cmake --build build -j 3
ctest --test-dir build --output-on-failure
./build/dvg-orbita --home-preview --size 1600x1000 --fondo "$PWD/fondos/taberna.png"
```

Para obtener los dots completos en una carpeta nueva, con Hyprland Lua instalado, ejecuta lo siguiente.

```sh
python3 -B instalar.py --exportar ./perfil-xiuhcoatl --binario build/dvg-orbita
```

El perfil queda en `perfil-xiuhcoatl/.config` y `perfil-xiuhcoatl/.local`. La sesión actual permanece intacta. Consulta la [guía técnica y de instalación](escritorio/LEEME.md) para revisar las dependencias, adaptar los atajos y probar el arranque en una sesión aislada.

## Historia y mantenimiento

La última versión de la línea anterior que acompaña a esta transición está en la etiqueta `v1.1.2`. Cambiar de rama en este repositorio no actualiza los paquetes de DVG OS ni modifica una sesión de Hyprland que ya está en uso.

## Créditos

El código de Órbita y los recursos derivados de DVLauncher se incluyen bajo [GPLv3](escritorio/LICENSE.txt). Los archivos Lua adaptados de la serie 1.x conservan la [AGPLv3](escritorio/hypr/LICENSE.md). La tipografía Orbitron incluye su [licencia OFL](escritorio/assets/orbita/OFL-Orbitron.txt). El indicador opcional de temperatura usa [Open-Meteo](https://open-meteo.com/). El [código histórico de 1.x](README-1.x.md) conserva su [licencia AGPLv3](LICENSE.md) y los [créditos del proyecto original](README.serpantinum.md).
