import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io

Column {
    id:wall
    property string dir:Hub.walls
    spacing:12
    Row {
        width:parent.width;spacing:8
        Chip {text:"DVG";active:wall.dir===Hub.walls;onClicked:wall.dir=Hub.walls}
        Chip {text:"Medievales";active:wall.dir===Hub.walls+"/medievales";onClicked:wall.dir=Hub.walls+"/medievales"}
        Chip {glyph:"plus";tip:"Abrir carpeta de fondos";onClicked:Hub.launch(["xdg-open",wall.dir])}
    }
    FolderListModel {
        id:files
        folder:"file://"+wall.dir
        showDirs:false
        nameFilters:["*.jpg","*.png","*.jpeg","*.webp","*.avif","*.JPG","*.PNG"]
        sortField:FolderListModel.Name
    }
    Grid {
        id:grid;spacing:10;width:parent.width
        columns:width>370?2:1
        Repeater {
            model:files
            delegate:Rectangle {
                id:tile
                required property string filePath
                required property string fileBaseName
                required property url fileUrl
                readonly property bool picked:(Hub.options.wallpaper||Hub.defaultWall)===filePath
                width:Math.floor((grid.width-(grid.columns-1)*10)/grid.columns)
                height:Math.round(width*.54)+43
                radius:16; color:picked?Hub.soft:"#190d12"
                border.color:picked?Hub.gold:hover.containsMouse?"#a17d56":Hub.line
                Image {
                    id:preview
                    anchors.horizontalCenter:parent.horizontalCenter
                    width:tile.width-18; height:tile.height-45; y:9
                    source:tile.fileUrl;sourceSize.width:380
                    fillMode:Image.PreserveAspectCrop;clip:true;asynchronous:true
                }
                Caption {
                    x:12;y:parent.height-36;height:36;width:parent.width-48
                    text:Hub.cap(tile.fileBaseName.replace(/[-_]/g," ").replace(/^dvg /i,""))
                    color:tile.picked?Hub.gold:Hub.pale
                }
                Glyph {visible:tile.picked;name:"check";x:parent.width-32;y:parent.height-30;width:20}
                MouseArea {
                    id:hover; anchors.fill:parent; hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                    onClicked:if(preview.status===Image.Ready) Hub.options.wallpaper=tile.filePath
                }
            }
        }
    }
    Caption {
        visible:!files.count
        text:"Añade una imagen a la carpeta de fondos."
        width:parent.width;wrapMode:Text.WordWrap;color:Hub.muted
    }
}
