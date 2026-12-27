import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import GenryBL

ApplicationWindow {
    id: win
    visible: false
    title: "GenryBL   ·   ESCU"
    width: Math.min(Screen.desktopAvailableWidth-44,1024)
    height: Math.min(Screen.desktopAvailableHeight-64,780)
    minimumHeight:560; minimumWidth:810
    color:Theme.bg
    onClosing: event => { if (Engine.uploading) event.accepted=false }
    Rectangle {
        anchors.fill:parent;anchors.margins:14
        color:Theme.panel;border.color:Theme.line;radius:16
        ColumnLayout {
            anchors.fill:parent;anchors.margins:24;spacing:15
            RowLayout {
                Layout.fillWidth:true
                Text { text:qsTr("Мастерская Steam");font.family:Theme.riffic;font.bold:true;font.pixelSize:31;color:Theme.gold }
                Item {Layout.fillWidth:true}
                Text {text:qsTr("GenryBL   /   Проверка связи");font.family:Theme.ui;font.pixelSize:15;color:Theme.dim}
            }
            EscuPanel {
                id: demo
                Layout.fillWidth:true;Layout.fillHeight:true
                onBack: win.close()
                property bool tested:false
                Connections {
                    target: Engine.escu
                    function onChanged(){
                        if(!demo.tested && !!Engine.escu.state.ready && !Engine.escu.state.busy){
                            demo.tested=true
                            Qt.callLater(()=>demo.send(true))
                        }
                    }
                }
                Component.onCompleted: {
                    if (!!Engine.escu.state.ready && !Engine.escu.state.busy && !tested) {
                        tested=true
                        Qt.callLater(()=>demo.send(true))
                    }
                }
            }
        }
    }
}
