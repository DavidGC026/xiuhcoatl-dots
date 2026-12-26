import QtQuick

Column {
    spacing:9
    LineItem {
        glyph:"orb"; title:"Personalizar Órbita"
        detail:"Esfera, luz, movimiento y aplicaciones"
        onClicked:Hub.act(["personalizar"])
    }
    LineItem {
        glyph:"wallpaper"; title:"Fondo de escritorio"
        detail:(Hub.options.wallpaper || Hub.defaultWall).split("/").pop().replace(/\.[^.]+$/,"")
        onClicked:Hub.sub("wallpaper")
    }
    LineItem {
        glyph:"clock"; title:"Reloj"
        detail:Hub.options.clockStyle==="off"?"Oculto":Hub.options.clockStyle==="heraldico"?"Heráldico":"Digital"
        onClicked:Hub.sub("clocks")
    }
    LineItem {glyph:"grid";title:"Dock de aplicaciones";active:Hub.options.dock;toggle:true;onClicked:Hub.options.dock=!active}
    LineItem {glyph:"house";title:"Números de escritorio";active:Hub.options.workspaces;toggle:true;onClicked:Hub.options.workspaces=!active}
    LineItem {
        glyph:"up";title:"Ocultar la barra";detail:active?"Pasa el puntero por el borde superior":"Inicio siempre a la vista"
        active:Hub.options.autohide;toggle:true;onClicked:Hub.option("autohide")
    }
    LineItem {
        glyph:"sun";title:"Temperatura"
        detail:"Open-Meteo · zona aproximada"
        visible:Hub.hasWeather
        active:Hub.options.weather;toggle:true;onClicked:Hub.options.weather=!active
    }
    LineItem {glyph:"keyboard";title:"Atajos de teclado";onClicked:Hub.sub("shortcuts")}
    LineItem {glyph:"sliders";title:"Centro de control";onClicked:Hub.toggle("system",Hub.sheetScreen)}
    Caption {
        text:"DVG OS   ·   Xiuhcóatl 2.0.0"; color:Hub.muted; font.pixelSize:13; font.letterSpacing:1
        anchors.horizontalCenter:parent.horizontalCenter;height:28
    }
}
