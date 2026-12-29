<p align="center">
  <img src="marca/logo-oro-256.png" alt="" width="104">
</p>

<h1 align="center">Xiuhcóatl</h1>

<p align="center"><strong>El escritorio de DVG OS para Hyprland</strong></p>

**Xiuhcóatl 2.2.0** reúne el escritorio Órbita, la barra y el centro de control de DVG OS. Pulsa **Impr Pant** para capturar o grabar, **Super + B** para ver las herramientas y **Super + H** para personalizar el escritorio.

![Inicio de Xiuhcóatl con la taberna DVG, la esfera carmín, seis aplicaciones y los indicadores de memoria y almacenamiento](escritorio/docs/Inicio.png)

## Bienvenida a Xiuhcóatl

En la primera activación de un perfil nuevo, la serpiente de fuego rodea Órbita. Explora Inicio, prueba los cinco colores del escritorio y consulta los atajos de espacios de trabajo, conexiones y capturas. Para guardar un color, pulsa **Aplicar** junto al nombre que elegiste.

![La serpiente de fuego rodea el agujero negro de Órbita en la bienvenida de Xiuhcóatl](escritorio/docs/Bienvenida.jpg)

Puedes omitir la guía con **Esc** o repetirla desde **Super + H → Bienvenida a Xiuhcóatl**. La actualización de un perfil existente conserva el arranque habitual. [Ver controles del recorrido](escritorio/LEEME.md#bienvenida-a-xiuhcóatl).

## Bluetooth

Abre **Bluetooth** desde la barra o con **Super + B → Bluetooth**. Un punto verde junto al icono indica que hay equipos conectados. Las ayudas aparecen fuera de los botones y dejan pasar los clics.

| Gestionar dispositivos | Detalles del equipo |
| :---: | :---: |
| [![Equipos conectados y guardados, con nivel de batería](escritorio/docs/Bluetooth-DVG.png)](escritorio/docs/Bluetooth-DVG.png) | [![Cambiar el nombre, autorizar reconexiones u olvidar el equipo](escritorio/docs/Gestionar-DVG.png)](escritorio/docs/Gestionar-DVG.png) |

- Para conectar un equipo guardado, pulsa **Conectar**. Usa **Ctrl + F** para filtrar por nombre. La órbita muestra el nivel de batería cuando el equipo lo comunica.
- Pulsa el nombre para ver sus detalles, cambiar su nombre local o quitarlo de la lista. La opción **Equipo de confianza** permite autorizar la reconexión por separado.
- Para agregar otro equipo, ponlo en modo de emparejamiento y pulsa **Emparejar**. Selecciona el equipo y compara el código en ambas pantallas. Si coinciden, pulsa **Coincide**. Si es un teclado, sigue la indicación de dónde escribir el código.

| Buscar cerca | Confirmar el código |
| :---: | :---: |
| [![Búsqueda de treinta segundos con radar animado](escritorio/docs/Emparejar-DVG.png)](escritorio/docs/Emparejar-DVG.png) | [![Confirmación en ambos equipos con un código de prueba](escritorio/docs/Codigo-DVG.png)](escritorio/docs/Codigo-DVG.png) |

[Ver los 20 segundos de demostración con equipos simulados](escritorio/docs/Bluetooth-DVG.mp4) · [Cómo funciona Bluetooth](escritorio/LEEME.md#bluetooth)

## Autorización DVG

El tema opcional de Polkit aplica el marco carmín y oro al diálogo de permisos de Hyprland. Con el perfil del paquete ya activo, ejecuta `xiuhcoatl-v2 --autenticacion dvg` desde tu cuenta. Para recuperar el aspecto original usa `xiuhcoatl-v2 --autenticacion original`.

[![Ejemplo del diálogo de autorización de Hyprland con el campo de contraseña vacío](escritorio/docs/Autenticacion-DVG.png)](escritorio/docs/Autenticacion-DVG.png)

Algunos textos del agente vienen en inglés. Consulta la [configuración desde el código fuente](escritorio/LEEME.md#autenticación-dvg).

## Conexiones de red

Pulsa **Super + N** o el icono de red de la barra. El aro muestra la intensidad de señal Wi-Fi o la velocidad del enlace Ethernet. Usa **Ctrl + F** para buscar una red y **Enter** para revisar la conexión. Las redes guardadas aparecen primero.

| Wi-Fi y señal | Conectar otra red |
| :---: | :---: |
| [![Redes cercanas y conexión actual](escritorio/docs/Red-DVG.png)](escritorio/docs/Red-DVG.png) | [![Confirmación y campo de contraseña vacío](escritorio/docs/Conexion-WiFi.png)](escritorio/docs/Conexion-WiFi.png) |

[Ver la demostración con datos de ejemplo](escritorio/docs/Red-DVG.mp4) · [Consultar los controles de red](escritorio/LEEME.md#conexiones-de-red)

## Capturas y grabaciones

Pulsa **Impr Pant** o abre la cámara del centro de control. Alterna entre **Captura** (C) y **Grabación** (G) sin perder el encuadre. El marco dorado indica una foto y el carmín indica video.

![Selector DVG con los controles de Captura, Grabación, edición y audio](escritorio/docs/Selector-DVG.png)

| Recorte · R | Pantalla completa · P | Ventana · V |
| :---: | :---: | :---: |
| [![Un marco dorado delimita la esfera de Órbita y muestra sus medidas](escritorio/docs/Recorte.jpg)](escritorio/docs/Recorte.jpg) | [![El borde carmín rodea el monitor y se muestran las cuatro opciones de audio](escritorio/docs/Pantalla.jpg)](escritorio/docs/Pantalla.jpg) | [![La ventana del cajón de aplicaciones queda seleccionada sobre el escritorio atenuado](escritorio/docs/Ventana.jpg)](escritorio/docs/Ventana.jpg) |
| Arrastra para marcar una zona. Ajusta los bordes o mueve el centro. | Lleva el puntero al monitor que quieres capturar. | Elige una aplicación con un clic o con **Tab**. El video la sigue si la mueves. |

Pulsa una imagen para ampliarla. Puedes comparar el [recorte de la esfera en PNG](escritorio/docs/Orbita.png) con [cuatro segundos de video en MP4](escritorio/docs/Orbita.mp4), ambos de 362 × 362 píxeles.

**Espacio** mueve la barra arriba o abajo. **Intro** confirma y **Esc** cancela.

- **Captura** guarda un PNG y lo copia al portapapeles. Activa **Editar** para abrirlo en Satty antes de guardar.
- **Grabación** empieza sin audio. Elige **Sistema**, **Micrófono** o **Sistema + micrófono** si quieres sonido. El contador de la barra pausa o reanuda el video y el audio juntos. Pulsa **Impr Pant** de nuevo para guardar el MP4, incluso durante una pausa. También sirven el cuadrado rojo y **Super + Alt + R**.
- **Privacidad al grabar** oculta los avisos emergentes de Xiuhcóatl hasta que se guarda el video. Puedes cambiarlo en **Ajustes → Grabación**.
- **Super + B → Capturas** abre la galería. Filtra las fotos y los videos, edita un PNG, recorta una copia del MP4 o comparte un archivo con tu teléfono.

[Ver todos los atajos y las carpetas de destino](escritorio/LEEME.md#capturas-y-grabaciones).

| Historial de capturas | Recorte de video |
| :---: | :---: |
| [![Galería de fotos y videos con duración y tamaño](escritorio/docs/Historial.png)](escritorio/docs/Historial.png) | [![Editor con inicio y fin ajustables y botón para guardar otro MP4](escritorio/docs/Editor.png)](escritorio/docs/Editor.png) |

## Órbita en actividad

[![La esfera cambia a dorado al escuchar, azul al procesar, carmín al grabar, ámbar en pausa y verde al terminar una transferencia](escritorio/docs/Estados.jpg)](escritorio/docs/Estados-Orbita.mp4)

[Ver la demostración de Órbita en MP4](escritorio/docs/Estados-Orbita.mp4) · [Abrir los controles de apariencia](escritorio/docs/Controles.png)

Las señales de Jarvis dependen de los avisos de dictado que Waydroid entregue al escritorio. La señal verde requiere que la aplicación comunique el fin de la transferencia. El conector para las copias internas de Tanatl se prueba por separado. Puedes apagar los estados o reducir el movimiento con poca batería en **Ajustes → Apariencia**.

### Música en Órbita

La esfera de Inicio se convierte en un reproductor mientras hay una pista en curso o en pausa. La portada queda fija y las barras alrededor del disco responden a la salida de audio. Si el reproductor no ofrece una imagen local compatible, la esfera de DVG ocupa el centro.

[![Reproductor azul con portada, barras iluminadas, título, artista y controles](escritorio/docs/Musica-en-Orbita.png)](escritorio/docs/Musica-en-Orbita.mp4)

[Ver la demo silenciosa de 13 segundos](escritorio/docs/Musica-en-Orbita.mp4) · [Consultar los controles y la privacidad](escritorio/LEEME.md#reproducción-en-la-esfera)

- Abre Inicio con **Alt + F1**. Haz clic en el centro para pausar o continuar. Arrastra el aro exterior o la barra para cambiar de posición.
- Pulsa la nota musical o **Super + M** para elegir el reproductor y ver sus controles. El botón de ondas abre la aplicación vinculada a Órbita.
- En **Ajustes → Apariencia** puedes desactivar **Pulso musical** o volver a la esfera habitual con **Música en Órbita**.
- Para [grabar el disco en movimiento](escritorio/docs/Musica-al-grabar.mp4), activa **Mostrar música al grabar** en **Super + M** o en **Ajustes → Grabación**. Puedes mantener los avisos ocultos. Si quieres incluir el sonido, elige **Sistema** en el selector de grabación.

## Centro de control

| Energía | Pantallas |
| :---: | :---: |
| [![Centro de energía de la sesión de prueba con potencia, ciclos y perfiles](escritorio/docs/Energia.png)](escritorio/docs/Energia.png) | [![Dos monitores virtuales con la segunda pantalla encima de la primera](escritorio/docs/Pantallas.png)](escritorio/docs/Pantallas.png) |

- Pulsa la **batería** para ver el tiempo estimado, los vatios, la salud, los ciclos y los perfiles que admita el equipo. Los avisos se activan al bajar al 15 % y al 5 %.
- **Pantallas** ajusta resolución, frecuencia, escala, posición y duplicación. Si no confirmas el cambio en 20 segundos, se recupera la disposición anterior.
- **Teléfono** usa KDE Connect para compartir archivos, enviar el portapapeles, hacer sonar el móvil o abrir sus carpetas en Tanatl. Los dos equipos deben estar vinculados y disponibles.
- **Actualizaciones** muestra los paquetes pendientes y las novedades de DVG OS. La instalación se realiza desde DVG Software.
- **Música** controla reproductores MPRIS y permite abrir DISAYLIX o Subsonic Player cuando está instalado.

![Escritorio con el tema azul, el reloj a la izquierda y los indicadores de almacenamiento y memoria intercambiados](escritorio/docs/Apariencia.jpg)

En **Super + H → Apariencia** elige DVG, Ámbar, Azul, Jade o Amatista. Ajusta la opacidad, cambia el tamaño del dock o intercambia la posición de los indicadores y los accesos directos.

## Instalación en DVG OS

Puedes instalar el paquete opcional junto con `xiuhcoatl` 1.1.2. En un sistema actualizado, ejecuta esta orden.

```sh
sudo pacman -S --needed xiuhcoatl-v2
```

En Hyprland, abre **Capturas DVG** desde el menú de aplicaciones o ejecuta `xiuhcoatl-v2 --captura`. Para detener la grabación, vuelve a abrir la aplicación. La instalación conserva tus atajos y el escritorio activo.

Para usar el escritorio completo o actualizar un perfil v2 compatible, ejecuta `xiuhcoatl-v2 --activar` desde tu sesión de Hyprland con tu usuario. Comprueba el resultado con `xiuhcoatl-v2 --estado`.

Para ver Órbita en una ventana, ejecuta `xiuhcoatl-v2 --vista-previa`. Consulta la [guía del paquete](escritorio/LEEME.md#paquete-opcional-en-dvg-os) antes de activar el escritorio completo o volver al perfil anterior.

## ¿Qué significa Xiuhcóatl?

**Xiuhcóatl** viene del náhuatl y significa **«serpiente de fuego»**. En la tradición mexica es el arma de Huitzilopochtli, como explica [Noticonquista, de la UNAM](https://www.noticonquista.unam.mx/participante/724/724). En el escritorio, el nombre se refleja en el fuego de la taberna, el movimiento de la esfera y los tonos carmín y oro.

## Un escritorio independiente desde 2.0

La serie 1.x nació como una adaptación de [Serpantinum](https://github.com/ilyamiro/serpantinum). En la versión 2.0, Xiuhcóatl dejó de usar Serpantinum. Ahora incluye sus propios archivos de configuración de Hyprland, paneles, controles de sesión e Inicio. El asistente de migración reconoce el perfil anterior para conservar algunas preferencias y poder restaurarlo.

**Código actual** · La carpeta [`escritorio/`](escritorio/) contiene la versión 2.2.0 completa. La rama `xiuhcoatl-v2` ofrece los mismos archivos directamente en la raíz. En `main` se conservan las rutas de la serie 1.x para quienes aún mantienen el paquete 1.1.2 de DVG OS. Las [instrucciones de 1.x](README-1.x.md) corresponden a esa versión.

Hyprland sigue gestionando las ventanas. Quickshell dibuja la barra y los paneles. Órbita, escrito en C++ y Qt Quick, muestra el cajón de aplicaciones y se mantiene detrás de las ventanas. Cuando las ventanas cubren Inicio, la animación de la esfera se pausa.

## Muévete por el escritorio

En el [dock de Inicio](escritorio/docs/Dock-DVG.mp4), deja el puntero sobre un icono para ver su nombre. La barra se mantiene fija al recorrerla. El icono de batería muestra el nivel de carga, con un rayo al lado mientras se carga.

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

![Cajón de aplicaciones con búsqueda, categorías de Linux y Android y una fila de favoritas](escritorio/docs/Aplicaciones.png)

Con clic derecho en una aplicación puedes colocarla en Inicio, fijarla entre las favoritas o vincularla a la esfera. Si tienes instalado Jarvis, puedes abrirlo desde ahí. Las aplicaciones de Waydroid aparecen en la pestaña Android cuando el sistema publica sus accesos.

## Prueba la versión independiente

Si estás en `main`, entra primero en `escritorio/`. Si estás en la rama `xiuhcoatl-v2`, usa la raíz. Estos comandos compilan Órbita y abren una vista previa en una ventana. Necesitas CMake, Ninja, compiladores de C y C++20, Qt 6, LayerShellQt, GIO, Python 3, `python-gobject`, `dbus-run-session` y los componentes de Wayland indicados en la [guía técnica](escritorio/LEEME.md#dependencias).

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

El código de Órbita y los recursos derivados de DVLauncher se incluyen bajo [GPLv3](escritorio/LICENSE.txt). Los archivos Lua adaptados de la serie 1.x conservan la [AGPLv3](escritorio/hypr/LICENSE.md). La tipografía Orbitron incluye su [licencia OFL](escritorio/assets/orbita/OFL-Orbitron.txt). El indicador opcional de temperatura usa [Open-Meteo](https://open-meteo.com/).
