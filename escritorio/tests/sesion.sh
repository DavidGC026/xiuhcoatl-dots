#!/usr/bin/bash
# Prueba real de dos inicios de Hyprland, sin entrada ni bus del usuario.
set -euo pipefail
umask 077
src=$(cd "$(dirname "$0")/.." && pwd -P)
binary=$(realpath "${1:?Indica la ruta del ejecutable dvg-orbita}")
motor=${2:-}
if [[ -n "$motor" ]]; then motor=$(realpath "$motor"); fi
stock=${3:-}
if [[ -n "$stock" ]]; then stock=$(realpath "$stock"); fi
if [[ "${XIUH_TEST_PRIVATE:-}" != 1 ]]; then
    rt=$(mktemp -d /tmp/xiuh.XXXXXX)
    trap 'python3 -c "import shutil,sys;shutil.rmtree(sys.argv[1])" "$rt"' EXIT
    mkdir -p "$rt/perfil/.config/hypr" "$rt/perfil/.local/share/dvg-os/fondos"
    cp "$src/fondos/taberna.png" "$rt/perfil/.local/share/dvg-os/fondos/dvg-taberna.png"
    env -i XIUH_LAB=1 XIUH_TEST_PRIVATE=1 USER="$(id -un)" LOGNAME="$(id -un)" \
        HOME="$rt/perfil" XDG_CONFIG_HOME="$rt/perfil/.config" XDG_RUNTIME_DIR="$rt" \
        PATH="$rt/perfil/.local/bin:/usr/bin:/bin" TERM=xterm LANG=es_MX.UTF-8 \
        DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent XDG_SESSION_TYPE=wayland \
        HYPRLAND_NO_SD_NOTIFY=1 HYPRLAND_NO_SD_VARS=1 HYPRLAND_NO_RT=1 HYPRLAND_NO_DBUS=1 \
        HYPRLAND_NO_HYPRCURSOR=1 GIO_USE_VFS=local LP_NUM_THREADS=3 AQ_NO_MODIFIERS=1 \
        QT_FORCE_STDERR_LOGGING=1 KWIN_DRM_USE_MODIFIERS=0 \
        dbus-run-session -- "$src/tests/sesion.sh" "$binary" "$motor" "$stock"
    exit
fi
[[ "$XIUH_LAB" == 1 && "$XDG_RUNTIME_DIR" == /tmp/xiuh.?????? && "$HOME" == "$XDG_RUNTIME_DIR/perfil" ]]
[[ "$DBUS_SYSTEM_BUS_ADDRESS" == "unix:path=/nonexistent" ]]
cd "$XDG_RUNTIME_DIR"
args=(--binario "$binary")
if [[ -n "$motor" ]]; then args+=(--motor "$motor"); fi
inner=""
outer=""
end_session(){
    if [[ -n "$inner" && -e /proc/$inner/environ ]] &&
        tr '\0' '\n' </proc/"$inner"/environ | grep -Fx "XDG_RUNTIME_DIR=$XDG_RUNTIME_DIR" >/dev/null;then
        kill -TERM "$inner" 2>/dev/null || true
        for _ in {1..22}; do [[ -d "/proc/$inner" ]] || break; sleep .05; done
        if [[ -d /proc/$inner ]] && [[ "$(cat /proc/"$inner"/comm)" == Hyprland ]];then
            kill -KILL "$inner" 2>/dev/null || true
        fi
        wait "$inner" 2>/dev/null || true
    fi
    inner=""
}
cleanup(){
    if [[ -f "$XDG_RUNTIME_DIR/xiuhcoatl/${HYPRLAND_INSTANCE_SIGNATURE:-}/grabar.json" ]]; then
        "$HOME/.local/bin/xiuhcoatl" record stop || true
    fi
    if [[ -x "$HOME/.local/bin/xiuhcoatl" ]];then "$HOME/.local/bin/xiuhcoatl" stop || true; fi
    end_session
    if [[ -n "$outer" ]];then kill -TERM "$outer" 2>/dev/null || true; fi
}
trap cleanup EXIT
trap 'tail -n 14 "$HOME"/.local/state/xiuhcoatl/panel.log 2>/dev/null || true' ERR
kwin_wayland --virtual --no-kactivities --no-global-shortcuts --no-lockscreen \
    --socket xiuh-test --width 1920 --height 1200 >kwin.log 2>&1 &
outer=$!
for _ in {1..100};do [[ -S xiuh-test ]] && break; sleep .07; done
[[ -S xiuh-test ]]
export XDG_CURRENT_DESKTOP=Hyprland
cfg="$HOME/.config/hypr/hyprland.lua"
if [[ -n "$stock" ]]; then
    cp -r "$stock/config" "$HOME/.config/hypr/config"
    cp "$stock/hyprland.lua" "$cfg"
    # Only run the known 1.1.2 Lua. Do not launch its real daemon or the
    # system-wide first-login assistant in this isolated profile.
    python3 -B - "$src" <<'PY'
import sys
from pathlib import Path
sys.path.insert(0, sys.argv[1])
import migracion
if not migracion.stock_profile(Path.home() / ".config/hypr/hyprland.lua"):
    raise SystemExit("El perfil de prueba no coincide con el de DVG OS 1.1.2")
PY
    mkdir -p "$HOME/.local/bin"
    for helper in serpantinumd xiuhcoatl-primer-inicio;do
        ln -s /usr/bin/true "$HOME/.local/bin/$helper"
    done
else
    echo 'hl.monitor({output="",mode="preferred",position="auto",scale=1})
hl.bind("SUPER + E", hl.dsp.exec_cmd("true"))
hl.bind("SUPER + D", hl.dsp.exec_cmd("true"))' > "$cfg"
fi
cp "$cfg" original.lua
begin(){
    unset HYPRLAND_INSTANCE_SIGNATURE
    WAYLAND_DISPLAY=xiuh-test Hyprland --config "$cfg" >hyprland.log 2>&1 &
    inner=$!
    for _ in {1..110};do
        which_sig=$(find "$XDG_RUNTIME_DIR/hypr" -mindepth 1 -maxdepth 1 -type d -printf "%T@ %f\n" 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2 || true)
        if [[ -n "$which_sig" && -S "$XDG_RUNTIME_DIR/hypr/$which_sig/.socket.sock" ]];then
            export HYPRLAND_INSTANCE_SIGNATURE="$which_sig"
            hyprctl -j monitors 2>/dev/null | jq -e 'length>0' >/dev/null && break
        fi
        sleep .1
    done
    export WAYLAND_DISPLAY=wayland-1
    [[ -S "$XDG_RUNTIME_DIR/wayland-1" && -n "$HYPRLAND_INSTANCE_SIGNATURE" ]]
    hyprctl -j configerrors | jq -e 'map(select(.!=""))|length==0' >/dev/null
}
begin
old_bindings=$(hyprctl -j binds | jq -c '[.[]|[.key,.modmask,.keycode,.release]]|sort')
python3 -B "$src/instalar.py" "${args[@]}"
receipt="$HOME/.local/state/xiuhcoatl/bienvenida"
for _ in {1..65}; do
    [[ -s "$receipt" && "$(cat "$receipt")" == vista ]] && break
    sleep .1
done
[[ "$(cat "$receipt")" == vista ]]
xiuhcoatl estado | grep -F '· welcome ·'
hyprctl layers -j | jq -e '[..|objects|select(.namespace=="xiuhcoatl-panel")]|length==1' >/dev/null
xiuhcoatl panel welcome
xiuhcoatl estado | grep -F '· escritorio ·'
cmp "$HOME/.local/share/dvg-os/fondos/dvg-castillo.png" "$src/fondos/castillo.png"
hyprctl -j binds | jq -e 'length==91' >/dev/null
hyprctl getoption -j input:kb_layout | jq -e '.str=="latam"' >/dev/null
# El perfil optativo se activa dentro del HOME de prueba sin tocar el bus del sistema.
theme="$HOME/.config/xiuhcoatl/autenticacion"
unit="$HOME/.config/systemd/user/hyprpolkitagent.service.d/50-xiuhcoatl.conf"
[[ ! -e "$unit" ]]
python3 -B "$src/instalar.py" --autenticacion dvg
cmp "$unit" "$src/autenticacion/50-xiuhcoatl.conf"
cmp "$theme/hypr/hyprtoolkit.conf" "$src/autenticacion/hyprtoolkit.conf"
cmp "$theme/hyprpolkitagent/hyprpolkitagent.conf" "$src/autenticacion/hyprpolkitagent.conf"
xiuhcoatl stop
sleep .84
end_session
# The real start event, no launcher shortcut and no explicit start command.
begin
python3 -B "$src/instalar.py" --estado
# A second login must stay on the desktop even after the first-run delay.
sleep 1.55
xiuhcoatl estado | grep -F '· escritorio ·'
[[ "$(cat "$receipt")" == vista ]]
echo "Bienvenida de primer inicio y segundo arranque sin interrumpir comprobados."
python3 -B "$src/instalar.py" --autenticacion original
[[ ! -e "$unit" && ! -e "$theme/hypr/hyprtoolkit.conf" && ! -e "$theme/hyprpolkitagent/hyprpolkitagent.conf" ]]
python3 -B "$src/instalar.py" --autenticacion dvg
echo "Tema de autenticación, reinicio y vuelta al aspecto original comprobados."
if [[ -f "$src/tests/redes.qml" ]]; then
    mkdir -p "$XDG_RUNTIME_DIR/red"
    cp "$src/shell/NetworkModel.qml" "$XDG_RUNTIME_DIR/red/"
    cp "$src/tests/redes.qml" "$XDG_RUNTIME_DIR/red/shell.qml"
    printf 'pragma Singleton\nimport QtQuick\nQtObject { readonly property bool lab: true }\n' >"$XDG_RUNTIME_DIR/red/Hub.qml"
    timeout 10 "${motor:-qs}" -p "$XDG_RUNTIME_DIR/red/shell.qml" -n >red.log 2>&1
    grep -q XIUH_RED_OK red.log || { tail -15 red.log; exit 1; }
    echo "Wi-Fi, red guardada, clave, pérdida de señal, radio y Ethernet comprobados en aislamiento."
fi
if [[ -f "$src/tests/bluetooth.qml" ]]; then
    dir="$XDG_RUNTIME_DIR/bluetooth"
    mkdir -p "$dir"
    cp "$src/shell/RadioModel.qml" "$src/tests/RadioFixture.qml" "$dir/"
    cp "$src/tests/bluetooth.qml" "$dir/shell.qml"
    printf 'pragma Singleton\nimport QtQuick\nQtObject { readonly property bool lab: true }\n' >"$dir/Hub.qml"
    timeout 10 "${motor:-qs}" -p "$dir/shell.qml" -n >bluetooth.log 2>&1
    grep -q XIUH_BLUETOOTH_OK bluetooth.log || { tail -20 bluetooth.log; exit 1; }
    echo "Bluetooth, batería, búsqueda, confirmación, PIN y cancelación comprobados en aislamiento."
fi
for page in system settings welcome clocks calendar wallpaper volume network bluetooth music clipboard windows shortcuts notifications energy updates appearance displays phone history recorder power;do
    xiuhcoatl panel "$page"
    sleep .20
    xiuhcoatl estado | grep -F "· $page ·" >/dev/null
    hyprctl layers -j | jq -e '[..|objects|select(.namespace=="xiuhcoatl-panel")]|length==1' >/dev/null
done
xiuhcoatl panel power
if [[ -f "$src/tests/music-session.py" ]] && python3 -B -c 'import dbus, gi' 2>/dev/null; then
    python3 -B "$src/tests/music-session.py"
fi
# Exercise the actual overlay on this session's private display, including a
# second invocation to close it without publishing anything to the clipboard.
xiuhcoatl screenshot >selector.log 2>&1 &
shot=$!
selector_visible() {
    hyprctl -j layers | jq -e '[..|objects|select(.namespace=="dvg-captura")]|length==1' >/dev/null
}
for _ in {1..45};do selector_visible && break; sleep .1; done
selector_visible || { cat selector.log; exit 1; }
xiuhcoatl screenshot
wait "$shot"
if selector_visible;then echo "El selector no se cerró."; exit 1; fi
# Hovering must not resize the dock's Wayland surface, even after a caption appears.
dock_bounds(){
    hyprctl -j layers | jq -ce 'first(..|objects|select(.namespace=="xiuhcoatl-dock")|[.x,.y,.w,.h])'
}
initial=$(dock_bounds)
for x in 814 960 1106;do
    hyprctl dispatch "hl.dsp.cursor.move({x=$x,y=1145})" >/dev/null
    sleep .49
    [[ "$(dock_bounds)" == "$initial" ]]
done
hyprctl dispatch 'hl.dsp.cursor.move({x=550,y=600})' >/dev/null
# The bare Print binding runs "screenshot". While recording it must finalize
# the video and return without opening the overlay or writing an extra PNG.
state="$XDG_RUNTIME_DIR/xiuhcoatl/$HYPRLAND_INSTANCE_SIGNATURE/grabar.json"
xiuhcoatl record pantalla
for _ in {1..65}; do [[ -f "$state" ]] && break; sleep .1; done
movie=$(jq -er .dest "$state")
[[ "$movie" == "$HOME/"*.mp4 ]]
phase(){
    for _ in {1..65};do
        if [[ -s "$state" && "$(jq -r .phase "$state" 2>/dev/null || true)" = "$1" ]];then return 0;fi
        sleep .10
    done
    return 1
}
phase recording
sleep .52
xiuhcoatl record pause
phase paused
frozen=$(xiuhcoatl record-status |jq .elapsed)
sleep .46
[[ "$(xiuhcoatl record-status|jq .elapsed)" == "$frozen" ]]
[[ "$(xiuhcoatl recording)" == true ]]
xiuhcoatl record resume
phase recording
sleep .55
xiuhcoatl record pause
phase paused
timeout 5 xiuhcoatl screenshot
for _ in {1..65}; do [[ ! -f "$state" ]] && break; sleep .1; done
[[ ! -f "$state" && -s "$movie" ]]
if selector_visible;then echo "El selector se abrió al detener la grabación."; exit 1; fi
ffmpeg -v error -xerror -i "$movie" -fps_mode passthrough -enc_time_base demux -f null -
# Both the player and the thumbnail producer see only finalized recordings.
token=$(xiuhcoatl history list |jq -er '.items[0].token')
xiuhcoatl history thumb "$token" | jq -e '.duration>0 and (.image|startswith("file:"))' >/dev/null
echo "Dock fijo, pausa, reanudación e Impr Pant para guardar el video comprobados."
hyprctl dispatch 'hl.dsp.exec_cmd([[kitty -c NONE --title Laboratorio /usr/bin/sleep 60]])' >/dev/null
for _ in {1..35}; do xiuhcoatl estado|grep -q 'Inicio cubierto' && break; sleep .1; done
xiuhcoatl estado|grep 'Inicio cubierto'
origin=$(hyprctl -j activeworkspace|jq .id)
xiuhcoatl inicio
sleep .58
xiuhcoatl estado|grep 'Inicio visible'
xiuhcoatl inicio
sleep .58
[[ "$(hyprctl -j activeworkspace|jq .id)" == "$origin" ]]
notify-send -a "Xiuhcóatl" -t 2500 "Prueba local de avisos"
sleep .42
hyprctl -j layers|jq -e '[..|objects|select(.namespace=="xiuhcoatl-aviso")]|length==1' >/dev/null
if grep -E 'Binding loop|ReferenceError|TypeError|Invalid property|Type .* unavailable|Cannot assign|Failed to load component|is not a type|Cannot override FINAL|@(Welcome|Xiuh|FireSerpent).*: (Unable to assign|Cannot open|Error)' "$HOME"/.local/state/xiuhcoatl/panel.log;then exit 1;fi
python3 -B "$src/instalar.py" --quitar
[[ ! -e "$unit" && ! -e "$theme/hypr/hyprtoolkit.conf" && ! -e "$theme/hyprpolkitagent/hyprpolkitagent.conf" ]]
cmp "$cfg" original.lua
[[ "$(hyprctl -j binds | jq -c '[.[]|[.key,.modmask,.keycode,.release]]|sort')" == "$old_bindings" ]]
if [[ -n "$stock" ]]; then diff -qr "$stock/config" "$HOME/.config/hypr/config"; fi
cmp "$HOME/.local/share/dvg-os/fondos/dvg-taberna.png" "$src/fondos/taberna.png"
[[ ! -e "$HOME/.local/share/dvg-os/fondos/dvg-castillo.png" ]]
[[ ! -e "$HOME/.local/bin/xiuhcoatl" ]]
echo "Inicio automático, 22 paneles, selector, 91 atajos, regreso, avisos y reversión correctos."
