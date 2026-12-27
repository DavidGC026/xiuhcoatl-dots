#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Instala solo en el árbol de empaquetado. Ninguna ruta del perfil de 1.x.
set -euo pipefail
bin=$(realpath "${1:?Indica el ejecutable compilado}")
tree=$(realpath "${2:?Indica pkgdir}")
[[ -x "$bin" && -d "$tree" && "$tree" != / && "$tree" != "$HOME" ]]
cd "$(dirname "$0")/.."
name=xiuhcoatl-v2
app=com.dvguzman.Xiuhcoatl.Capturas
dest=$tree/usr/lib/$name
install -Dm755 "$bin" "$dest/bin/dvg-orbita"
install -m755 bin/xiuhcoatl bin/xiuhcoatl-v2 "$dest/bin/"
install -Dm644 bin/xiuh/*.py -t "$dest/bin/xiuh"
install -m644 instalar.py migracion.py hyprland.lua hypridle.conf hyprlock.conf "$dest/"
install -Dm644 assets/dvg_orbitron.ttf "$dest/assets/dvg_orbitron.ttf"
install -Dm644 assets/orbita/dvg_orb_1_0.png -t "$dest/assets/orbita"
install -Dm644 qml/{Caption,Glyph,Mark}.qml -t "$dest/qml"
install -Dm644 hypr/*.lua -t "$dest/hypr"
install -Dm644 autenticacion/*.conf -t "$dest/autenticacion"
install -Dm644 fondos/{taberna,castillo}.png -t "$dest/fondos"
install -Dm644 shell/*.qml shell/*.svg -t "$dest/shell"
install -Dm644 shell/dock/*.png -t "$dest/shell/dock"
install -Dm755 tests/sesion.sh "$dest/tests/sesion.sh"
install -d "$tree/usr/bin"
ln -s "../lib/$name/bin/$name" "$tree/usr/bin/$name"
install -Dm644 "packaging/$app.desktop" "$tree/usr/share/applications/$app.desktop"
install -Dm644 marca/logo-oro-256.png "$tree/usr/share/icons/hicolor/256x256/apps/$app.png"
install -Dm644 LEEME.md -t "$tree/usr/share/doc/$name"
install -Dm644 LICENSE.txt assets/orbita/OFL-Orbitron.txt -t "$tree/usr/share/licenses/$name"
install -Dm644 hypr/LICENSE.md "$tree/usr/share/licenses/$name/AGPL-Hyprland.md"
