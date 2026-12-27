<p align="center">
  <img src="marca/logo-oro-256.png" alt="" width="104">
</p>

<h1 align="center">Xiuhcóatl</h1>

<p align="center"><strong>El escritorio de DVG OS para Hyprland</strong></p>

**Xiuhcóatl 2.0 dejó de usar Serpantinum.** Al iniciar Hyprland aparecen la barra, el reloj, el dock y el escritorio Órbita. Las aplicaciones se abren desde la barra o desde el botón dorado del dock. Ambos accesos funcionan con el ratón, incluso en una sesión VNC.

![Inicio de Xiuhcóatl con la taberna DVG, la esfera carmín, seis aplicaciones y los indicadores de memoria y almacenamiento](docs/Inicio.png)

## ¿Qué significa Xiuhcóatl?

**Xiuhcóatl** viene del náhuatl y significa **«serpiente de fuego»**. En la tradición mexica es el arma de Huitzilopochtli, como explica [Noticonquista, de la UNAM](https://www.noticonquista.unam.mx/participante/724/724). En el escritorio, el nombre se refleja en el fuego de la taberna, el movimiento de la esfera y los tonos carmín y oro.

## Qué cambió en 2.0

La serie 1.x nació como una adaptación de [Serpantinum](https://github.com/ilyamiro/serpantinum). Desde 2.0, Xiuhcóatl tiene sus propios archivos de configuración de Hyprland, paneles, controles de sesión e Inicio. El escritorio funciona sin instalar ni ejecutar Serpantinum. El asistente de migración reconoce el perfil anterior para conservar algunas preferencias y poder restaurarlo.

Hyprland sigue gestionando las ventanas. Quickshell dibuja la barra y los paneles. Órbita, escrito en C++ y Qt Quick, muestra el cajón de aplicaciones y se mantiene detrás de las ventanas. Cuando las ventanas cubren Inicio, la animación de la esfera se pausa.

## Muévete por el escritorio

| Acción | Con el ratón | Con el teclado |
| --- | --- | --- |
| Mostrar Inicio y volver al trabajo | Pulsa **Inicio** y vuelve a pulsarlo | **Alt + F1** |
| Buscar una aplicación | Pulsa **Aplicaciones** o la cuadrícula dorada | **Alt + F2**, **Super** sola o **Super + D** |
| Abrir los ajustes | Clic derecho en **Inicio** | **Super + H** |
| Controlar el brillo, el audio y las conexiones | Pulsa los deslizadores de la barra | **Super + B** |
| Abrir el calendario | Pulsa la hora | **Super + S** |
| Hacer una captura o iniciar una grabación | Abre la cámara del centro de control | **Impr Pant** |
| Ver todos los atajos | En el centro de control, pulsa el teclado | **Super + F1** |

![Cajón de aplicaciones con búsqueda, categorías de Linux y Android y una fila de favoritas](docs/Aplicaciones.png)

Con clic derecho en una aplicación puedes colocarla en Inicio, fijarla entre las favoritas o vincularla a la esfera. Si tienes instalado Jarvis, puedes abrirlo desde ahí. Las aplicaciones de Waydroid aparecen en la pestaña Android cuando el sistema publica sus accesos.

## Capturas y grabaciones

Pulsa **Impr Pant**. Elige **Recorte**, **Pantalla completa** o **Ventana**. Puedes pasar de **Captura** a **Grabación** sin perder el encuadre. El marco dorado indica una foto y el carmín indica video.

![Selector de Xiuhcóatl en Captura y Grabación, con los tres modos y los controles de edición y audio](docs/Selector-DVG.png)

Arrastra para marcar la zona. Usa los tiradores para ajustar los bordes o mueve el recorte desde el centro. **Espacio** cambia la barra de lado. **Intro** confirma y **Esc** cancela.

La captura se guarda en PNG y se copia al portapapeles. Activa **Editar** para abrirla en Satty antes de guardar. Los videos se graban en MP4, inicialmente sin audio. Para terminar, pulsa el cuadrado rojo de la barra superior o **Super + Alt + R**. [Ver atajos, destinos y opciones de audio](LEEME.md#capturas-y-grabaciones).

## Prueba la versión independiente

Desde la carpeta que contiene `CMakeLists.txt`, compila y abre una vista previa en una ventana. Necesitas CMake, Ninja, compiladores de C y C++20, Qt 6, LayerShellQt, GIO, Python 3 y los componentes de Wayland indicados en la [guía técnica](LEEME.md#dependencias).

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

El perfil queda en `perfil-xiuhcoatl/.config` y `perfil-xiuhcoatl/.local`. La sesión actual permanece intacta. Consulta la [guía técnica y de instalación](LEEME.md) para revisar las dependencias, adaptar los atajos y probar el arranque en una sesión aislada.

## Créditos

El código de Órbita y los recursos derivados de DVLauncher se incluyen bajo [GPLv3](LICENSE.txt). Los archivos Lua adaptados de la serie 1.x conservan la [AGPLv3](hypr/LICENSE.md). La tipografía Orbitron incluye su [licencia OFL](assets/orbita/OFL-Orbitron.txt). El indicador opcional de temperatura usa [Open-Meteo](https://open-meteo.com/).
