# Guía técnica de Xiuhcóatl 2.2.0

Xiuhcóatl configura una sesión de Hyprland. El perfil incluye los controles del sistema, la capa de escritorio Órbita y el cajón de aplicaciones. La serie 2.x funciona de forma independiente de Serpantinum. La [portada](README.md) explica el origen del nombre y la navegación básica.

## Mapa del código

| Bloque | Archivos de trabajo | Función |
| --- | --- | --- |
| Arranque | `hyprland.lua`, `hypr/autostart.lua`, `hypr/env.lua` | Hyprland carga los módulos propios, inicia el historial de portapapeles y llama a `xiuhcoatl start`. Las integraciones opcionales de KWallet y DVG OS se ejecutan solo si existen. |
| Ventanas y teclado | `hypr/keybinds.lua`, `hypr/settings.lua`, `hypr/rules.lua`, `hypr/monitors.lua`, `hypr/dvg.lua` | Atajos, disposición, gestos, scratchpad y reglas. El perfil toma la distribución elegida en el sistema y usa `latam` como alternativa. |
| Sesión | `bin/xiuhcoatl` | Mantiene una instancia por compositor. Inicia Quickshell, Órbita e Hypridle. Las teclas y los botones comparten comandos. Los procesos se detienen al desaparecer la sesión. |
| Servicios del escritorio | `bin/xiuh/`, `shell/Request.qml` | El controlador recibe peticiones de energía, grabación, capturas, teléfono, pantallas y actualizaciones. Devuelve los resultados sin bloquear el panel. |
| Barra y escritorio | `shell/shell.qml`, `shell/Hub.qml`, `shell/Bar.qml`, `shell/Desktop.qml`, `shell/Dock.qml` | Quickshell crea capas por monitor. La barra permite ir a Inicio con el ratón. El dock se repliega cuando hay ventanas y vuelve al acercar el puntero al borde inferior. |
| Bienvenida | `shell/Welcome.qml`, `shell/WelcomeLesson.qml`, `shell/WelcomeButton.qml`, `shell/FireSerpent.qml` | El recorrido se carga en el monitor elegido cuando está abierto. La cabeza y las escamas siguen una trayectoria circular ondulada. |
| Reloj y ajustes | `shell/Herald.qml`, `shell/Clocks.qml`, `shell/SettingsPage.qml`, `shell/Agenda.qml`, `shell/Walls.qml` | Reloj heráldico, digital u oculto, calendario y fondos. Elige una imagen de la carpeta DVG o de su subcarpeta `medievales`. |
| Bluetooth | `shell/Radio*.qml`, `bin/xiuh/bluetooth.py` | Equipos conectados y guardados, búsqueda, batería, alias y agente temporal para emparejar. |
| Paneles | `shell/Panels.qml`, `shell/Control.qml`, `shell/RadioPage.qml`, `shell/Sound.qml`, `shell/Music.qml`, `shell/Power.qml` | Red, Bluetooth, PipeWire, brillo, reproductores MPRIS y sesión. Las acciones de energía requieren un segundo botón de confirmación. |
| Capturas y grabaciones | `bin/xiuhcoatl`, `capture.cpp`, `capture.h`, `windowrecord.cpp`, `qml/Capture.qml`, `qml/CaptureBar.qml` | El selector comparte los modos de foto y video por monitor. Grim proporciona la imagen. wf-recorder graba una zona o el monitor y FFmpeg codifica la ventana elegida mediante Wayland. |
| Avisos y listas | `shell/Notice.qml`, `shell/Inbox.qml`, `shell/HeadsUp.qml`, `shell/Lists.qml` | Notificaciones, indicadores breves, ventanas, atajos e historial. El panel de portapapeles consulta `cliphist` al abrirse. |
| Inicio persistente | `supervisor.cpp`, `home.cpp`, `home.h`, `qml/Inicio.qml` | Una capa inferior muestra hasta seis aplicaciones, la esfera y dos medidores. Recibe clics en controles concretos. El supervisor usa eventos de Hyprland para pausar la esfera cuando una ventana a pantalla completa o el mosaico cubren el escritorio. |
| Aplicaciones | `main.cpp`, `catalog.cpp`, `qml/Main.qml`, `qml/TopBar.qml`, `qml/Drawer.qml`, `qml/Tile.qml`, `qml/ActionMenu.qml` | GIO enumera los archivos `.desktop` visibles. El buscador admite nombres, categorías y alias. Las entradas de Waydroid se agrupan en Android. |
| Esfera | `qml/Orb.qml`, `qml/Halo.qml`, `qml/Design.qml`, `plasma.cpp`, `assets/orbita/` | Dos pasadas OpenGL dibujan la animación. Quince imágenes estáticas cubren tres formas y cinco luces. El destino es una aplicación del catálogo. Vincular Jarvis abre su acceso local y no presupone una API de voz. |
| Indicadores | `catalog.cpp`, `qml/Instrument.qml`, `qml/Meter.qml` | Cada cinco segundos se consultan `MemTotal − MemAvailable` y el sistema de archivos raíz. Los indicadores abren Mission Center y Filelight si están instalados. |
| Bloqueo | `hyprlock.conf`, `hypridle.conf` | Hyprlock usa PAM. Hypridle procesa las señales de bloqueo de la sesión y prepara el bloqueo antes de suspender. El agente de autorización es `hyprpolkitagent`. |
| Instalación | `instalar.py`, `migracion.py` | Exportación, comprobación de Lua, activación, copias privadas y recuperación. Solo el instalador reconoce el formato anterior durante una migración o su reversión. |

## Dependencias

La referencia de prueba es Linux x86-64 con Hyprland 0.57.2 en modo Lua, Qt 6.12.1, Quickshell 0.3.2 y systemd de usuario.

- Se compila con CMake 3.22 o superior, Ninja, C, C++20, pkg-config, Qt 6.7 o superior con Quick, OpenGL, SVG, Network, Concurrent y Test, LayerShellQt y GIO Unix. Se necesitan `wayland-client`, `wayland-scanner` y los XML de `wayland-protocols` para `ext-foreign-toplevel-list-v1`, `ext-image-capture-source-v1` y `ext-image-copy-capture-v1`.
- **Sesión.** Python 3, Hyprland con `hyprctl`, Quickshell con sus módulos de Wayland, Hyprland, Bluetooth, red, bandeja, notificaciones, MPRIS, PipeWire y UPower. Se usan también `hypridle`, `hyprlock`, `hyprpolkitagent`, `loginctl`, `systemctl`, `busctl`, `gtk-launch`, Kitty y las utilidades XDG.
- **Controles.** `wpctl`, `playerctl`, `pavucontrol`, NetworkManager con `nmcli`, Quickshell.Networking, BlueZ con el servicio de Bluetooth activo, `python-gobject` para Gio, `kcmshell6` con `plasma-nm` para la gestión avanzada, `notify-send`, `cliphist` y `wl-clipboard`. El brillo se ajusta mediante logind y un dispositivo de `/sys/class/backlight`.
- Para capturar se usan Grim con soporte de `-T`, Satty, wf-recorder, FFmpeg con libx264, AAC y PulseAudio, `pactl` y las utilidades de wl-clipboard. El cuentagotas usa Slurp e ImageMagick.
- El centro de energía lee `/sys/class/power_supply`. Instala `power-profiles-daemon` para cambiar de perfil si el equipo lo permite. Para Teléfono usa `kdeconnect`, más `kdialog` o `zenity` para elegir un archivo. Para consultar versiones se necesitan `dvg-software` y `pacman-contrib`.
- **Opcionales.** Fira Sans, Noto Serif, Waydroid, Jarvis, Tanatl, Temoa, DVG Software, DVG Pantallas, Mission Center y Filelight. Los nombres de aplicaciones y los iconos se pueden adaptar.

## Paquete opcional en DVG OS

El paquete `xiuhcoatl-v2` puede convivir con `xiuhcoatl` 1.1.2. No reemplaza el panel, el comando `xiuhcoatl` ni los archivos de tu cuenta al instalarse. En DVG OS actualizado, instala el paquete con pacman. Después ejecuta los comandos de escritorio con tu usuario.

```sh
sudo pacman -S --needed xiuhcoatl-v2
xiuhcoatl-v2 --captura
```

**Para usar solo las capturas**, abre **Capturas DVG** desde el menú de aplicaciones de Hyprland. Ábrelo otra vez para detener el video o ejecuta `xiuhcoatl-v2 --detener`. Impr Pant conserva la función del escritorio que tengas activo.

| Comando | Acción |
| --- | --- |
| `xiuhcoatl-v2 --pausar` y `xiuhcoatl-v2 --reanudar` | Pausa o continúa la grabación, también con el selector independiente. |
| `xiuhcoatl-v2 --vista-previa` | Muestra Órbita en una ventana de prueba. |
| `xiuhcoatl-v2 --comprobar` | Revisa las dependencias y la configuración Lua. |
| `xiuhcoatl-v2 --exportar ./mi-perfil` | Prepara los archivos en una carpeta nueva sin recargar la sesión. |
| `xiuhcoatl-v2 --activar` | Respalda un perfil compatible y activa o actualiza el escritorio completo para esa cuenta. |
| `xiuhcoatl-v2 --estado` | Verifica el perfil activado y los servicios de la sesión. |
| `xiuhcoatl-v2 --quitar` | Recupera la configuración de antes de la primera activación. |

**Antes de activar el escritorio completo**, guarda el trabajo abierto y mantén instalado el paquete original si vas a volver a 1.x. En el perfil de fábrica 1.1.2, los paneles de vista general, equipos, modos y respaldo y sus atajos **Super + Tab**, **Super + Mayús + E/P/S** pertenecen al escritorio anterior. Se recuperan al restaurarlo. Si personalizaste los módulos Lua del perfil de fábrica, utiliza la exportación para comparar los cambios. Para usar solo el selector, basta con instalar el paquete.

La activación copia los archivos a la cuenta. Al actualizar el paquete con pacman, ejecuta `xiuhcoatl-v2 --activar` si quieres actualizar también ese perfil. Si activaste el escritorio y quieres volver al anterior, ejecuta `xiuhcoatl-v2 --quitar` dentro de Hyprland antes de desinstalar `xiuhcoatl-v2`. Quitar el paquete por sí solo conserva los datos de usuario.

## Bienvenida a Xiuhcóatl

Al activar por primera vez un perfil nuevo, la guía aparece en un solo monitor. Instalar el paquete opcional, abrir el selector de capturas o actualizar un perfil activo conserva el arranque habitual. Para repetir el recorrido, abre **Super + H → Bienvenida a Xiuhcóatl** o ejecuta `xiuhcoatl panel welcome` desde el perfil activo.

- Pulsa los nombres de la parte inferior, las flechas laterales o los números **1** a **6** para saltar entre secciones. Con **Tab** puedes enfocar cada control. **Intro** lo activa.
- En **Apariencia**, elige un color para probarlo. La acción **Aplicar** guarda ese color y continúa. Si cambias de sección o sales con **Esc**, se descarta la vista previa. Conexiones y Capturas muestran ejemplos sin operar los dispositivos.
- Los botones superiores permiten reiniciar o pausar la animación y omitir la guía. Si desactivaste el movimiento de Órbita o está en reposo por batería baja, la serpiente aparece quieta. **Ver Inicio** termina el recorrido y muestra el escritorio.
- El instalador deja `pendiente` en `~/.local/state/xiuhcoatl/bienvenida` al preparar un perfil nuevo. El panel escribe `vista` una vez que carga la guía. Esta marca de la cuenta se conserva al restaurar el escritorio anterior para evitar que la guía reaparezca. La exportación usa el estado del directorio de destino.

## Conexiones de red

Abre el icono de la barra, el acceso de red en el centro de control o **Super + N**. La pestaña **Wi-Fi** muestra la intensidad, la seguridad, la banda y la dirección IPv4 cuando están disponibles. El estado de internet refleja la última comprobación de NetworkManager para el equipo. **Ethernet** indica si hay cable y la velocidad del enlace físico.

- Usa **Ctrl + F**, escribe parte del nombre y pulsa **↓** para recorrer las redes. **Enter** muestra el destino antes de conectar. **Esc** cancela el formulario, limpia la búsqueda o cierra la hoja.
- La lista prioriza los perfiles guardados. El botón de actualizar pide otra búsqueda. Para borrar los perfiles de una red guardada que no esté en uso, selecciónala y confirma **Olvidar**.
- Elige **Desconectar** para dejar la red activa o **Apagar Wi-Fi** para desactivar la radio. El panel pide confirmación. Si usas VNC, un cambio de red puede interrumpir la sesión.
- El botón de ajustes abre el editor gráfico de KDE para perfiles avanzados, redes ocultas y VPN. Las redes empresariales nuevas se configuran allí.

`NetworkPage.qml` presenta la conexión, `SignalOrbit.qml` dibuja el indicador y `NetworkList.qml` actualiza las filas sin reiniciar la lista. `NetworkPrompt.qml` entrega la clave al [componente Wi-Fi de Quickshell](https://quickshell.org/docs/v0.3.2/types/Quickshell.Networking/WifiNetwork/) por medio de `NetworkModel.qml`. NetworkManager gestiona los perfiles guardados. La clave no se escribe en las preferencias de Xiuhcóatl ni se pasa como argumento de un proceso. El modelo usa `nmcli` en segundo plano para consultar la interfaz y pedir una búsqueda manual. Las pruebas de conexión de `tests/redes.qml` utilizan dispositivos simulados en la sesión aislada.

## Bluetooth

Abre el panel con el icono de Bluetooth, desde **Super + B** o con `~/.local/bin/xiuhcoatl panel bluetooth`. La pestaña **Gestionar dispositivos** muestra las conexiones y los equipos guardados. **Emparejar** busca equipos cercanos durante 30 segundos. Puedes detener la búsqueda, cambiar de pestaña o cerrar el panel.

- **Ctrl + F** lleva al filtro. Escribe el nombre con o sin acentos y usa las flechas e **Intro** para abrir el equipo. **Esc** cancela la solicitud actual, limpia el filtro o vuelve a la lista, según la vista.
- La ficha de cada dispositivo muestra su dirección. La batería aparece solo si el equipo conectado la comunica. El nombre que guardas es un alias local de BlueZ.
- Compara los códigos antes de confirmar. Algunos equipos muestran un PIN, otros requieren escribirlo y algunos prescinden del código. **Equipo de confianza** solicita una confirmación independiente. Para borrar un emparejamiento, elige **Olvidar equipo**.
- Si un teclado o un ratón Bluetooth es tu único medio de entrada, ten otro disponible antes de desconectarlo. Al apagar Bluetooth con equipos conectados aparece una confirmación.

`RadioModel.qml` lee el adaptador predeterminado y sus equipos mediante [Quickshell.Bluetooth](https://quickshell.org/docs/v0.3.2/types/Quickshell.Bluetooth/BluetoothDevice/). `bin/xiuh/bluetooth.py` usa Gio en el bus del sistema para operar sobre [el adaptador](https://bluez.readthedocs.io/en/latest/adapter-api/) y [el dispositivo elegido](https://bluez.readthedocs.io/en/latest/device-api/). Cada búsqueda tiene su propia conexión. El panel conserva las preferencias de visibilidad del adaptador.

El [agente de BlueZ](https://bluez.readthedocs.io/en/latest/agent-api/) se registra únicamente para una solicitud de emparejamiento iniciada aquí. Comprueba el remitente y la ruta del equipo antes de mostrar el código. El PIN viaja por la entrada estándar del proceso y se elimina del campo al terminar. El agente se retira al terminar, al cancelar o al vencer el plazo de 90 segundos. El agente predeterminado sigue atendiendo las peticiones iniciadas desde otras aplicaciones.

`python3 -B tests/bluetooth.py` prueba el intercambio con un servicio simulado en un bus privado. La prueba de sesión desde el código fuente también comprueba la búsqueda, el emparejamiento, las acciones, la batería y la retirada del adaptador mediante `tests/bluetooth.qml`.

## Autenticación DVG

El tema opcional da un marco carmín y oro a la autorización de Polkit. Usa Fira Sans Medium para los controles e Iosevka Nerd Font Mono para el comando. El botón **Show details** permite revisar la acción y los datos que envía la aplicación. [Hyprpolkitagent 0.2.0](https://github.com/hyprwm/hyprpolkitagent/blob/v0.2.0/src/ui/Dialog.cpp) fija varios rótulos en inglés y abrevia los comandos largos.

Con el perfil ya activado, usa `xiuhcoatl-v2 --autenticacion dvg` si instalaste el paquete. Para desactivar el tema usa `xiuhcoatl-v2 --autenticacion original`. Si trabajas desde el código fuente, ejecuta el comando que corresponda desde el directorio del proyecto en tu sesión de Hyprland.

| Acción | Comando |
| --- | --- |
| Aplicar el tema | `python3 -B instalar.py --autenticacion dvg` |
| Verificar el perfil | `python3 -B instalar.py --estado` |
| Volver al aspecto anterior | `python3 -B instalar.py --autenticacion original` |

El instalador guarda una copia, comprueba que no haya una autorización pendiente y recarga Hyprland. Si el agente está activo, lo reinicia mediante su servicio de usuario. Conserva el ejecutable de la distribución, PAM y las políticas del sistema. Una configuración personal de Hyprtoolkit o del agente impide aplicar el tema hasta revisarla.

La paleta y las dimensiones viven en `~/.config/xiuhcoatl/autenticacion/`. El archivo `~/.config/systemd/user/hyprpolkitagent.service.d/50-xiuhcoatl.conf` limita esa configuración al servicio. El marco de `hypr/rules.lua` solo se activa para la clase `hyprpolkitagent` cuando está instalada la paleta. Al retirar el perfil completo con `--quitar`, se retira también el tema.

## Capturas y grabaciones

Abre el selector con **Impr Pant** o con la cámara del centro de control. El botón de grabación del mismo panel entra en video. Al hacer una foto se congela el monitor en memoria. Al cambiar a video se ve la acción en directo. El botón **Grabar** inicia la grabación después de que desaparezca el selector.

| Tecla o gesto | Resultado |
| --- | --- |
| **C** o **G** | Cambia entre foto y video, manteniendo la zona marcada. |
| **R**, **P**, **V** o **1**, **2**, **3** | Activa Recorte, Pantalla completa o Ventana. |
| Arrastre, bordes y centro | Dibuja, redimensiona y mueve el recorte. **Ctrl + arrastre** inicia uno nuevo. |
| Flechas en Recorte | Mueve la selección. **Ctrl** ajusta el tamaño y **Mayús** usa pasos de diez. |
| Clic o **Tab** en Ventana | Elige una aplicación. **Mayús + Tab** retrocede cuando hay varias. |
| **Espacio** o clic en la marca Xiuhcóatl | Pasa la barra arriba o abajo. |
| **E** en Captura | Activa o desactiva la edición posterior en Satty. |
| **Intro** o botón de acción | Guarda la captura, abre el editor o inicia el video, según las opciones. |
| **Impr Pant** durante la grabación | Detiene y guarda el MP4 sin abrir el selector. Funciona en recorte, pantalla completa y ventana. |
| **Esc**, clic derecho o repetir **Impr Pant** antes de iniciar la grabación | Cierra el selector sin guardar ni modificar el portapapeles. |
| **Mayús + Impr Pant** | Abre el selector con **Editar** activado. |
| **Super + Impr Pant** | Captura todos los monitores directamente. Añade **Mayús** para editar. |
| **Super + Alt + R** | Graba el monitor activo o detiene una grabación en curso. |
| **Super + Alt + Mayús + R** | Abre Grabación en Recorte o detiene el video activo. |

En **Pantalla completa** se selecciona el monitor bajo el puntero. Las zonas se limitan a un monitor. **Ventana** usa el identificador de la aplicación que entrega Hyprland. Una foto de ventana se toma al seleccionarla, aunque otra ventana cubra una parte. El video sigue a la aplicación si se mueve, mantiene el tamaño inicial si cambia de dimensiones y finaliza si se cierra. Si el compositor no entrega la ventana se informa del fallo. Para grabar un juego o un área fija, también puedes usar Recorte.

Los PNG van a `$(xdg-user-dir PICTURES)/Capturas de pantalla/` y se copian al portapapeles. En modo **Editar**, Satty controla el guardado y la copia. Los MP4 van a `$(xdg-user-dir VIDEOS)/Grabaciones/`. Las dimensiones de video se ajustan a píxeles pares. Elige **Sistema** para la salida predeterminada, **Micrófono** para la entrada predeterminada o **Sistema + micrófono** para mezclar las dos fuentes. Cada apertura empieza en **Sin audio**. Si la fuente elegida no está disponible, la grabación se cancela. Pulsa el cuadrado rojo de la barra para guardar el video.

Desde una terminal, `xiuhcoatl screenshot` funciona como **Impr Pant**. Abre el selector o detiene la grabación actual. `xiuhcoatl record selector` entra en Grabación. `xiuhcoatl recording` consulta el estado. `xiuhcoatl record stop` solo detiene el video que esté activo.

### Pausa, privacidad e historial

Pulsa el contador de la barra para pausar o reanudar. Un clic derecho abre los controles. La pausa cierra las fuentes de sonido y video. Al reanudar, el grabador verifica que la pantalla o la ventana sigan disponibles y comienza otro fragmento. Al detenerlo, FFmpeg une el video sin volver a comprimirlo y, si corresponde, codifica el sonido en AAC. Si falla el guardado, busca los fragmentos en la subcarpeta oculta `.xiuh-video-*` de Grabaciones.

En **Ajustes → Grabación**, la privacidad oculta los avisos emergentes de Xiuhcóatl mientras se graba, durante la pausa y hasta terminar de guardar. Al acabar se conserva el ajuste previo de **No molestar**. Las ventanas abiertas, los avisos que una aplicación dibuje por su cuenta y el sonido del sistema que hayas elegido pueden quedar en el video.

Abre **Super + B → Capturas** para examinar imágenes y videos de las carpetas DVG. Se reconocen archivos propios con nombre DVG y formato PNG o MP4. Puedes abrir, copiar, revelar en la carpeta, compartir o enviar a la papelera con confirmación. Usa Satty para las imágenes. Para video marca el inicio y el final en la barra o escribe los tiempos en minutos y segundos. **Guardar recorte** crea otra copia de al menos medio segundo. Mantén el panel abierto hasta que termine.

En el escritorio activado también puedes usar el controlador de tu cuenta.

```sh
xiuhcoatl record-status
xiuhcoatl record pause
xiuhcoatl record resume
xiuhcoatl record stop
xiuhcoatl panel history
```

## Paneles de la versión 2.2

- **Energía** muestra tiempo estimado, potencia, capacidad, salud y ciclos cuando el sistema los publica. Los perfiles disponibles dependen del hardware y del servicio activo. Puedes desactivar los avisos del 15 % y del 5 %.
- **Teléfono** muestra equipos vinculados y accesibles por KDE Connect. Activa el complemento correspondiente en ambos extremos. Para enviar desde Tanatl, copia un solo archivo local, elige el equipo y confirma el envío. Para explorar carpetas, concede acceso desde el teléfono. El botón de portapapeles comparte el contenido actual. El timbre también pide confirmación.
- **Pantallas** permite ensayar resolución, frecuencia, escala, posición y duplicación. Al aplicar se inicia una cuenta de 20 segundos. El proceso de vigilancia puede restaurar la configuración aunque cierres el panel. Al confirmar, el perfil se guarda para ese conjunto de pantallas. Termina la grabación antes de cambiar su disposición.
- **Apariencia** ajusta paleta, opacidad, tamaño del dock, posición del reloj y orden de los indicadores. El reposo reduce el movimiento al 18 % o menos sin cargador. Los estados de Órbita y el reposo se pueden desactivar por separado.
- **Actualizaciones** consulta el informe de DVG Software. Con la comprobación automática activa se consulta al iniciar con conexión y cada seis horas. Se reutilizan resultados recientes. La consulta no instala paquetes. **Novedades DVG** permite revisar los cambios por paquete.
- **Música** muestra los controles que publica el reproductor mediante MPRIS. Puedes abrir las aplicaciones instaladas de Subsonic Player o DISAYLIX desde el panel.

### Reproducción en la esfera

Pulsa **Alt + F1** para ver Inicio. Si hay una pista, haz clic en la portada o en el botón central para pausar y continuar. Las flechas cambian de pista. Para saltar a un momento, arrastra la barra o el aro. El aro empieza arriba y avanza en el sentido de las agujas del reloj. Las emisoras sin duración conservan los controles disponibles y ocultan la barra.

Pulsa la nota, haz clic derecho en el disco o usa **Super + M** para acceder al panel. El modo automático da preferencia a las sesiones que están reproduciendo. Si hay varias, puedes fijar una hasta que la cierres o vuelvas a **Elegir automáticamente**. La selección se comparte con la barra y el centro de control. El volumen de este panel corresponde al reproductor. Las opciones de volumen, repetición, orden aleatorio y avance dependen de la aplicación.

En **Ajustes → Apariencia**, **Música en Órbita** activa el widget y **Pulso musical** permite que las barras sigan el nivel de la salida predeterminada de PipeWire. Esa salida puede mezclar varias aplicaciones. El medidor usa valores de nivel, sin abrir el micrófono ni guardar audio. Al desactivar el pulso se conserva la animación del disco. Para detener también el giro, desactiva el movimiento en **Personalizar Órbita**. Al pausar, cubrir Inicio o activar el reposo por batería, se detienen el medidor y el giro.

El botón de ondas conserva el acceso a Jarvis o a la aplicación vinculada. Cuando están activos los estados de Órbita, las señales del asistente y las transferencias ocupan temporalmente el espacio del reproductor.

**Mostrar música al grabar** se configura desde **Super + M** o **Ajustes → Grabación**. Al activarlo, el disco, la portada, el título y el artista permanecen visibles mientras grabas el escritorio. Si usas los estados de Órbita, una pequeña etiqueta indica **REC** o **PAUSA**. El movimiento sigue la reproducción, aunque pauses el video. Si desactivas la opción, Xiuhcóatl oculta los datos de la pista hasta que termines de grabar. En un perfil nuevo la opción empieza desactivada.

**Privacidad al grabar** sigue controlando los avisos por separado. Para incluir el sonido en el MP4, pulsa **Impr Pant → Grabación → Sin audio → Sistema**, elige la zona y pulsa **Grabar**. También puedes [grabar el movimiento sin sonido](docs/Musica-al-grabar.mp4). Pulsa **Impr Pant** de nuevo para detener y guardar.

`shell/MusicBridge.qml` comunica el estado y los controles con `music.cpp` por un socket privado de la sesión. `qml/MusicOrbit.qml` dibuja los controles de Inicio. El disco acepta portadas locales PNG, JPEG, WebP o BMP de hasta 16 MiB y 20 megapíxeles. La carga se hace en segundo plano. Las URL remotas quedan fuera y la información de las pistas no se escribe en las preferencias.

### Integraciones de Órbita

El escritorio usa los avisos de dictado de Jarvis que llegan desde Waydroid y los títulos de transferencia completada de Tanatl. También admite eventos locales. Cada comando comunica un estado, sin transcripciones, rutas ni datos del teléfono.

```sh
xiuhcoatl orbit listening
xiuhcoatl orbit thinking
xiuhcoatl orbit idle
xiuhcoatl orbit transfer
```

El dorado indica escucha y el azul indica procesamiento. Usa `idle` al terminar. La transferencia activa el verde durante unos segundos. La grabación tiene prioridad en carmín y la pausa en ámbar. El evento `transfer` requiere un aviso compatible o una aplicación que invoque el controlador. El paquete de escritorio no modifica las otras aplicaciones.

## Compilar y ensayar

Las pruebas de Bluetooth necesitan `python-gobject` y `dbus-run-session`. El servicio simulado usa un bus privado y funciona sin un adaptador físico.

Hazlo desde el directorio que contiene este archivo. El ejecutable conserva el nombre `dvg-orbita` para que los accesos existentes sigan funcionando.

```sh
/usr/bin/cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DDVG_TESTS=ON
/usr/bin/cmake --build build -j 3
ctest --test-dir build --output-on-failure
QT_QPA_PLATFORM=offscreen ./build/dvg-orbita --check
./build/dvg-orbita --preview --size 1366x768
./build/dvg-orbita --home-preview --size 1600x1000 --fondo "$PWD/fondos/taberna.png"
```

Las vistas previas de Órbita permiten revisar el cajón y los widgets. La barra, el reloj y el dock los dibuja Quickshell en la sesión completa.

### Generar un perfil independiente

```sh
python3 -B instalar.py --exportar ./perfil-xiuhcoatl --binario build/dvg-orbita
```

El destino debe ser nuevo. Quedan tres grupos de archivos dentro del perfil.

| Ruta relativa | Contenido |
| --- | --- |
| `.config/hypr/` | Entrada Lua y módulos de Xiuhcóatl |
| `.config/xiuhcoatl/` | Barra, paneles, recursos compartidos, preferencias iniciales, bloqueo y reposo |
| `.local/` | Ejecutables en `bin` y fondos en `share/dvg-os/fondos` |

La exportación deja la sesión en curso intacta y no incorpora ubicación, historial, credenciales ni preferencias del equipo que compila. En una cuenta de prueba vacía se pueden colocar las dos carpetas ocultas del perfil en el directorio personal e iniciar Hyprland. Si ya hay un escritorio configurado, compara sus monitores, atajos y arranque antes de integrar los módulos. Activa un solo panel de notificaciones, un solo agente de autorización y un solo responsable del reposo.

### Probar la sesión completa

Con KWin Wayland, dbus-run-session, jq y Kitty instalados, ejecuta la prueba desde tu usuario normal.

```sh
tests/sesion.sh build/dvg-orbita
```

Si dispones de la configuración original de 1.1.2, puedes comprobar también la transición de todos sus módulos y la restitución de sus atajos con `tests/sesion.sh build/dvg-orbita "" /etc/skel/.config/hypr`. La prueba valida la copia dentro del directorio temporal y sustituye el arranque del panel anterior por una orden vacía.

La prueba usa un directorio temporal, un bus privado, un monitor virtual y dos arranques de Hyprland. Comprueba el inicio automático, la bienvenida solo en el primer arranque, las 91 combinaciones, los 22 paneles, la apertura y cancelación del selector, la pausa y reanudación de un video, su guardado con **Impr Pant** y la miniatura del historial, una ventana de prueba, el regreso desde Inicio, las notificaciones y la reversión. El entorno aislado omite los servicios de acceso a cuentas, el agente de autorización y los cambios de hardware. La prueba no autentica al usuario ni suspende el equipo.

Al ejecutar la prueba desde el código fuente con `python-dbus` y `python-gobject`, también se crean dos sesiones MPRIS de prueba en el bus privado. Ambas son silenciosas. Se comprueban la selección automática, la portada, la pausa, los cambios de pista, la posición, la visibilidad durante la grabación, la privacidad de avisos y el regreso tras una señal de Jarvis. La demostración usa nombres ficticios, un fondo de DVG como portada y una señal de prueba en una salida virtual.

## Migrar la instalación DVG 1.x compatible

La acción sin argumentos reconoce el perfil Lua estándar de DVG OS 1.1.2 y el perfil con Órbita 1.1. Es una activación en caliente. Si detecta un perfil distinto, usa la exportación para revisar los cambios por separado.

```sh
python3 -B instalar.py --comprobar
python3 -B instalar.py --binario build/dvg-orbita
python3 -B instalar.py --estado
```

La migración conserva las preferencias de Órbita, la opción Siempre activo, No molestar y la visibilidad de la barra. El instalador comprueba los procesos del panel anterior, los atajos, la sintaxis de Lua y la presencia de las capas. Si el cambio falla, recupera el perfil de entrada. Los módulos anteriores pasan al respaldo solo después de validar la sesión nueva.

La orden siguiente vuelve al perfil previo. Conserva instalado el paquete original si quieres poder restaurarlo. La retirada guarda otra copia con las preferencias actuales y se detiene si un archivo administrado tiene cambios locales.

```sh
python3 -B instalar.py --quitar
```

### Datos de usuario

- `~/.config/xiuhcoatl/preferencias.json` guarda fondo, reloj, segundos, barra, temperatura, apariencia y opciones de sesión.
- `~/.config/xiuhcoatl/pantallas.json` guarda las distribuciones confirmadas. `~/.cache/xiuhcoatl/` contiene las miniaturas locales y el último informe de actualizaciones.
- `~/.config/dvg-orbita/preferencias.json` se crea al editar Inicio, favoritas, movimiento, forma, luz, tema o destino de la esfera.
- `~/.local/state/xiuhcoatl/` contiene el inventario, respaldos y registros locales. Evita publicar esta carpeta.
- Si el perfil anterior tenía una ubicación, la migración guarda solo latitud y longitud redondeadas a un decimal en `~/.config/xiuhcoatl/zona.json`. Mientras la temperatura esté activa se consultan esos dos valores en [Open-Meteo](https://open-meteo.com/en/docs) cada 15 minutos. La opción se puede apagar en Ajustes.
- El perfil limpio usa reposo automático. A los 150 segundos atenúa la pantalla, a los 300 bloquea, a los 450 apaga la pantalla y a los 600 solicita suspensión. **Siempre activo** pausa las acciones por inactividad, incluido el bloqueo por tiempo. El bloqueo manual sigue disponible.

## Uso diario

Puedes abrir **Inicio** desde cualquier espacio con ventanas. Se elige un espacio libre sin mover las aplicaciones. Al repetir el gesto de Inicio allí, regresas al espacio anterior. La capa de Inicio permanece en la pantalla integrada si existe. La barra, el reloj y el fondo aparecen por monitor.

- **Clic derecho en Inicio** abre los ajustes. **Clic derecho en el reloj** elige el formato.
- **Clic derecho en una app** la vincula a la esfera, la fija en favoritas o la coloca en Inicio. Si ya hay seis, puedes elegir cuál reemplazar.
- **Ctrl + coma** abre la personalización de Órbita desde el cajón. **Esc** cierra los paneles.
- **Super + E** abre Tanatl. **Super + C** muestra el portapapeles y **Super + M** los controles de música.
- **Super + B** muestra el centro de control. **Super + L** bloquea. **Super + F1** abre la lista completa.

```sh
xiuhcoatl estado
xiuhcoatl inicio
xiuhcoatl apps
xiuhcoatl personalizar
xiuhcoatl panel settings
xiuhcoatl panel windows
```

## Recursos y reutilización

Los SVG del teléfono están en `art/android/`. El mapa por paquete es `art/waydroid.json`. Edita los trazos de Linux en `tools/glyphs.py`, el marco en `tools/frame.py` y los alias del catálogo en `art/apps.tsv`. El catálogo contiene correspondencias por identificador de aplicación. En tiempo de ejecución se muestran las aplicaciones instaladas que GIO expone.

`python3 -B tools/icons.py` regenera `art/linux/`, `assets/apps.json` y `assets/icons/`. Hace falta `rsvg-convert` para regenerar iconos. Vuelve a compilar el programa después de hacerlo. Las imágenes del dock están en `shell/dock/`. Orbitron y los recursos estáticos de la esfera se distribuyen con sus licencias.

Se pueden reutilizar por separado el catálogo GIO, los widgets de Qt Quick, la esfera y los paneles. En otro equipo conviene revisar el teclado, las salidas de vídeo, las aplicaciones fijadas en `shell/Dock.qml`, los programas DVG de `hypr/keybinds.lua` y las rutas del proveedor de brillo.

## Quickshell y la versión de Qt

Si el paquete de Quickshell avisa de que fue compilado con un Qt distinto, se puede construir una copia local desde la [fuente oficial](https://git.outfoxxed.me/quickshell/quickshell). El script fija la revisión de 0.3.2. Requiere también las cabeceras de compilación de Quickshell, incluidas CLI11, Vulkan, Qt privado, cpptrace y los módulos de Wayland. No instala paquetes del sistema.

```sh
tools/compilar-quickshell.sh ./build-motor
tests/sesion.sh build/dvg-orbita build-motor/local/bin/quickshell
python3 -B instalar.py --binario build/dvg-orbita --motor build-motor/local/bin/quickshell
```

La última orden activa el motor en el perfil compatible. Se guarda bajo `~/.local/lib/xiuhcoatl/` con la versión de Qt en el nombre. Si Qt se actualiza, Xiuhcóatl selecciona de nuevo el paquete del sistema hasta que exista una compilación correspondiente.

## Referencias

La configuración se apoya en los [atajos de Hyprland](https://wiki.hypr.land/configuring/core/binds/), [Hypridle](https://wiki.hypr.land/hypr-ecosystem/user/hypridle/), [Hyprlock](https://wiki.hypr.land/hypr-ecosystem/user/hyprlock/) y [el servidor de notificaciones de Quickshell](https://quickshell.org/docs/v0.3.0/types/Quickshell.Services.Notifications/NotificationServer/).
