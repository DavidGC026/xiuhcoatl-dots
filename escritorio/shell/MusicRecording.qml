// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

LineItem {
    visible:Hub.options.orbMusic
    title:"Mostrar música al grabar"
    glyph:"music";toggle:true;active:Hub.options.musicInRecordings
    detail:small?"":active?"Se verán la portada, el título y el artista":"Ocultar la pista y el disco durante el video"
    onClicked:Hub.options.musicInRecordings=!active
}
