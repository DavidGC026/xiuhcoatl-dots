-- Reglas de ventana de Xiuhcóatl.

-- El marco acompaña al tema opcional del agente de Polkit.
local home = os and os.getenv("HOME")
local tema = home and io and io.open(home .. "/.config/xiuhcoatl/autenticacion/hypr/hyprtoolkit.conf", "r")
if tema then
  tema:close()
  hl.window_rule({
    name = "autenticacion-dvg",
    match = { class = "^hyprpolkitagent$" },
    float = true,
    center = true,
    rounding = 24,
    dim_around = true,
    border_size = 2,
    border_color = {
      colors = { "rgb(ffde89)", "rgb(bb1031)", "rgb(ffd77c)", "rgb(ee2347)" },
      angle = 150,
    },
  })
end

-- Dialogos de archivo (GTK/portal) flotando y centrados.
hl.window_rule({
  name = "dialogos-archivo",
  match = { title = "^(Abrir|Guardar|Seleccionar|Open|Save|Select).*(archivo|carpeta|File|Folder|Files).*$" },
  float = true,
  center = true,
  size = "60% 65%",
})
hl.window_rule({
  name = "portal-selector-archivos",
  match = { class = "^(xdg-desktop-portal-gtk|org.freedesktop.impl.portal.desktop.kde)$" },
  float = true,
  center = true,
  size = "60% 65%",
})

-- Picture-in-Picture de los navegadores: flotante, fijo en todos los
-- espacios y en la esquina inferior derecha.
hl.window_rule({
  name = "picture-in-picture",
  match = { title = "^(Picture.in.[Pp]icture|Imagen en imagen)$" },
  float = true,
  pin = true,
  keep_aspect_ratio = true,
  size = "480 270",
  move = "monitor_w-500 monitor_h-300",
})

-- Utilidades pequenas: flotantes y centradas.
hl.window_rule({
  name = "utilidades-flotantes",
  match = { class = "^(org.pulseaudio.pavucontrol|pavucontrol|com.github.wwmm.easyeffects|blueman-manager|nm-connection-editor|org.gnome.Calculator|hyprland-share-picker)$" },
  float = true,
  center = true,
  size = "55% 60%",
})

-- Scratchpad: si abres una terminal ahi, que flote grande y centrada.
hl.window_rule({
  name = "scratchpad-flotante",
  match = { workspace = "special:scratch" },
  float = true,
  center = true,
  size = "85% 85%",
})

-- No mostrar el fundido del selector en los primeros fotogramas del vídeo.
hl.layer_rule({
  name = "captura-inmediata",
  match = { namespace = "^dvg-captura$" },
  no_anim = true,
})
