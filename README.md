<p align="center">
  <img src="marca/logo-oro-256.png" alt="" width="104">
</p>

<h1 align="center">Xiuhcóatl</h1>

<p align="center"><strong>El escritorio de DVG OS para Hyprland</strong></p>

**Xiuhcóatl 2.0.1** reúne la barra, el reloj, el dock y el escritorio Órbita. El nuevo selector permite capturar imágenes y grabar videos con el teclado o el ratón, incluso por VNC.

![Inicio de Xiuhcóatl con la taberna DVG, la esfera carmín, seis aplicaciones y los indicadores de memoria y almacenamiento](docs/Inicio.png)

## Capturas y grabaciones

En el escritorio 2.0.1, pulsa **Impr Pant** o abre la cámara del centro de control. Alterna entre **Captura** (C) y **Grabación** (G) sin perder el encuadre. El marco dorado indica una foto y el carmín indica video.

![Selector DVG con los controles de Captura, Grabación, edición y audio](docs/Selector-DVG.png)

| Recorte · R | Pantalla completa · P | Ventana · V |
| :---: | :---: | :---: |
| [![Un marco dorado delimita la esfera de Órbita y muestra sus medidas](docs/Recorte.jpg)](docs/Recorte.jpg) | [![El borde carmín rodea el monitor y se muestran las tres opciones de audio](docs/Pantalla.jpg)](docs/Pantalla.jpg) | [![La ventana del cajón de aplicaciones queda seleccionada sobre el escritorio atenuado](docs/Ventana.jpg)](docs/Ventana.jpg) |
| Arrastra para marcar una zona. Ajusta los bordes o mueve el centro. | Lleva el puntero al monitor que quieres capturar. | Elige una aplicación con un clic o con **Tab**. El video la sigue si la mueves. |

Pulsa una imagen para ampliarla. Puedes comparar el [recorte de la esfera en PNG](docs/Orbita.png) con [cuatro segundos de video en MP4](docs/Orbita.mp4), ambos de 362 × 362 píxeles.

**Espacio** mueve la barra arriba o abajo. **Intro** confirma y **Esc** cancela.

- **Captura** guarda un PNG y lo copia al portapapeles. Activa **Editar** para abrirlo en Satty antes de guardar.
- **Grabación** empieza sin audio. Puedes elegir **Sistema** o **Micrófono** antes de grabar. Pulsa **Impr Pant** de nuevo para detener el video y guardar el MP4. También puedes usar el cuadrado rojo de la barra superior o **Super + Alt + R**.

[Ver todos los atajos y las carpetas de destino](LEEME.md#capturas-y-grabaciones).

## Probar las capturas en DVG OS

Puedes instalar el paquete opcional junto con `xiuhcoatl` 1.1.2. En un sistema actualizado, ejecuta esta orden.

```sh
sudo pacman -S --needed xiuhcoatl-v2
```

En Hyprland, abre **Capturas DVG** desde el menú de aplicaciones o ejecuta `xiuhcoatl-v2 --captura`. Para detener la grabación, vuelve a abrir la aplicación. La instalación conserva tus atajos y el escritorio activo.

Para ver Órbita en una ventana, ejecuta `xiuhcoatl-v2 --vista-previa`. Consulta la [guía del paquete](LEEME.md#paquete-opcional-en-dvg-os) antes de activar el escritorio completo o volver al perfil anterior.

## ¿Qué significa Xiuhcóatl?

**Xiuhcóatl** viene del náhuatl y significa **«serpiente de fuego»**. En la tradición mexica es el arma de Huitzilopochtli, como explica [Noticonquista, de la UNAM](https://www.noticonquista.unam.mx/participante/724/724). En el escritorio, el nombre se refleja en el fuego de la taberna, el movimiento de la esfera y los tonos carmín y oro.

## Un escritorio independiente desde 2.0

La serie 1.x nació como una adaptación de [Serpantinum](https://github.com/ilyamiro/serpantinum). En la versión 2.0, Xiuhcóatl dejó de usar Serpantinum. Ahora incluye sus propios archivos de configuración de Hyprland, paneles, controles de sesión e Inicio. El asistente de migración reconoce el perfil anterior para conservar algunas preferencias y poder restaurarlo.

Hyprland sigue gestionando las ventanas. Quickshell dibuja la barra y los paneles. Órbita, escrito en C++ y Qt Quick, muestra el cajón de aplicaciones y se mantiene detrás de las ventanas. Cuando las ventanas cubren Inicio, la animación de la esfera se pausa.

## Muévete por el escritorio

En el [dock de Inicio](docs/Dock-DVG.mp4), deja el puntero sobre un icono para ver su nombre. La barra se mantiene fija al recorrerla. El icono de batería muestra el nivel de carga, con un rayo al lado mientras se carga.

| Acción | Con el ratón | Con el teclado |
| --- | --- | --- |
| Mostrar Inicio y volver al trabajo | Pulsa **Inicio** y vuelve a pulsarlo | **Alt + F1** |
| Buscar una aplicación | Pulsa **Aplicaciones** o la cuadrícula dorada | **Alt + F2**, **Super** sola o **Super + D** |
| Abrir los ajustes | Clic derecho en **Inicio** | **Super + H** |
| Controlar el brillo, el audio y las conexiones | Pulsa los deslizadores de la barra | **Super + B** |
| Abrir el calendario | Pulsa la hora | **Super + S** |
| Hacer una captura o iniciar una grabación | Abre la cámara del centro de control | **Impr Pant** |
| Detener el video y guardar el MP4 | Pulsa el cuadrado rojo de la barra | **Impr Pant** |
| Ver todos los atajos | En el centro de control, pulsa el teclado | **Super + F1** |

![Cajón de aplicaciones con búsqueda, categorías de Linux y Android y una fila de favoritas](docs/Aplicaciones.png)

Con clic derecho en una aplicación puedes colocarla en Inicio, fijarla entre las favoritas o vincularla a la esfera. Si tienes instalado Jarvis, puedes abrirlo desde ahí. Las aplicaciones de Waydroid aparecen en la pestaña Android cuando el sistema publica sus accesos.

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
