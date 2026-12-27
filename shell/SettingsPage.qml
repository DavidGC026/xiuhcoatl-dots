import QtQuick

Column {
    spacing:9
    LineItem {
        glyph:"sliders";title:"Apariencia";detail:"Color, transparencia, dock y widgets"
        onClicked:Hub.sub("appearance")
    }
    LineItem {
        glyph:"orb"; title:"Personalizar Órbita"
        detail:"Esfera, luz, movimiento y aplicaciones"
        onClicked:Hub.act(["personalizar"])
    }
    LineItem {
        glyph:"play";title:"Bienvenida a Xiuhcóatl"
        detail:"Repetir el recorrido de DVG OS"
        onClicked:Hub.toggle("welcome",Hub.sheetScreen)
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
    LineItem {glyph:"record";title:"Grabación";detail:"Audio, privacidad e historial";onClicked:Hub.sub("recorder")}
    LineItem {glyph:"monitor";title:"Pantallas";onClicked:Hub.sub("displays")}
    LineItem {glyph:"phone";title:"Teléfono";onClicked:Hub.sub("phone")}
    LineItem {glyph:"bolt";title:"Centro de energía";onClicked:Hub.sub("energy")}
    LineItem {glyph:"updates";title:"Actualizaciones";detail:Hub.checking?"Consultando…":Hub.updateCount?Hub.updateCount+" pendientes":"Versiones y novedades de DVG OS";onClicked:Hub.sub("updates")}
    LineItem {glyph:"keyboard";title:"Atajos de teclado";onClicked:Hub.sub("shortcuts")}
    LineItem {glyph:"sliders";title:"Centro de control";onClicked:Hub.toggle("system",Hub.sheetScreen)}
    Caption {
        text:"DVG OS   ·   Xiuhcóatl 2.1.0"; color:Hub.muted; font.pixelSize:13; font.letterSpacing:1
        anchors.horizontalCenter:parent.horizontalCenter;height:28
    }
}
