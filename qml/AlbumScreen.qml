import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import GenryBL

// "Мои моды" = the ES save/load album (images/gui/save_load/load_bg.jpg): every mod is
// a photo in the game's own thumbnail frame, the cover is the mod's first real frame.
Item {
    id: album
    width: 1920
    height: 1080
    signal back()
    signal open(string id)
    signal play(string id)
    signal create()
    signal publish(string id)
    signal center()

    Image { anchors.fill: parent; source: "image://gb/file/images/gui/save_load/load_bg.jpg"; asynchronous: true }
    Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.0 }

    Text {
        x: 470; y: 180
        text: qsTr("Мои моды")
        color: "#f1e7c8"
        style: Text.Raised
        styleColor: "#40000000"
        font.family: Theme.riffic; font.pixelSize: 64; font.bold: true
    }
    Text {
        x: 480; y: 262
        text: Engine.projects.length ? qsTr("Альбом лагеря: ") + Engine.projects.length + qsTr(" шт. Клик — открыть, правый клик — меню.") : qsTr("Альбом пока пуст — начни с первого мода.")
        color: "#d9ccaa"; font.family: Theme.ui; font.pixelSize: 24
    }

    GridView {
        id: grid
        x: 450; y: 318
        width: 1130; height: 610
        clip: true
        cellWidth: 376
        cellHeight: 300
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        model: [{ create: true }].concat(Engine.projects)
        delegate: Item {
            width: 376; height: 300
            // a HoverHandler, not the MouseArea's containsMouse: over «Открыть» / «Играть» the MouseArea lost the hover
            // to the button - the buttons vanished and came back on every move of the mouse, the photo jumped,
            // and a click could fall through the gap
            HoverHandler { id: hov }
            readonly property bool hot: hov.hovered
            Item {
                id: photo
                x: 20; y: hot ? 4 : 12
                width: 336; height: 196
                rotation: modelData.create ? 0 : ((index * 37) % 5 - 2) * 0.8
                Behavior on y { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Rectangle { anchors.fill: parent; anchors.margins: 6; color: "#20160e" }
                Image {
                    anchors.fill: parent
                    anchors.margins: 6
                    visible: !modelData.create
                    source: modelData.create ? "" : Engine.coverUrl(modelData.id)
                    sourceSize.width: 520
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 260 } }
                }
                Column {
                    visible: !!modelData.create
                    anchors.centerIn: parent
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "＋"; color: "#9bd35a"; font.pixelSize: 64 }
                    Text { text: qsTr("Новый мод"); color: "#f1e7c8"; font.family: Theme.riffic; font.pixelSize: 28; font.bold: true }
                }
                Image {
                    anchors.fill: parent
                    source: hot ? "image://gb/file/images/gui/save_load/thumbnail_hover.png" : "image://gb/file/images/gui/save_load/thumbnail_idle.png"
                    opacity: hot ? 0.55 : 1
                }
            }
            Text {
                x: 24; y: 218
                width: 330
                visible: !modelData.create
                text: modelData.name || ""
                color: "#f1e7c8"; font.family: Theme.riffic; font.pixelSize: 24; font.bold: true
                elide: Text.ElideRight
            }
            Text {
                x: 24; y: 250
                visible: !modelData.create
                text: modelData.create ? "" : (qsTr("сцен ") + modelData.scenes + qsTr(" · строк ") + modelData.lines + " · " + modelData.modified)
                color: "#cbbd99"; font.family: Theme.ui; font.pixelSize: 17
            }
            Row {
                x: 30; y: 22
                spacing: 6
                visible: hot && !modelData.create
                PillButton { text: qsTr("Открыть"); onClicked: album.open(modelData.id) }
                PillButton { text: qsTr("▶ Играть"); accent: true; onClicked: album.play(modelData.id) }
            }
            PillButton {
                x: 20 + 336 - width - 10; y: 22
                visible: hot && !modelData.create
                text: "⋯"
                onClicked: { menu.project = modelData; menu.popup() }
            }
            // one click opens the mod (the right button - its menu)
            MouseArea {
                id: area
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                z: -1
                cursorShape: Qt.PointingHandCursor
                onClicked: (m) => {
                    if (modelData.create) { Sfx.click(); album.create(); return }
                    if (m.button === Qt.RightButton) { menu.project = modelData; menu.popup(); return }
                    Sfx.click()
                    album.open(modelData.id)
                }
                // an old habit's double click: with this handler the second click is not a second «open»
                onDoubleClicked: {}
            }
        }
    }

    Menu {
        id: menu
        property var project
        MenuItem { text: qsTr("Открыть"); onTriggered: album.open(menu.project.id) }
        MenuItem { text: qsTr("Переименовать"); onTriggered: { renameField.text = menu.project.name; renameDialog.open() } }
        MenuItem { text: qsTr("Сделать копию"); onTriggered: Engine.duplicateProject(menu.project.id) }
        MenuItem { text: qsTr("Открыть папку"); onTriggered: Engine.openFolder(Engine.projectDir(menu.project.id)) }
        MenuItem { text: qsTr("⇪ В Мастерскую Steam"); enabled: !Engine.busy && !Engine.uploading; onTriggered: album.publish(menu.project.id) }
        MenuSeparator {}
        MenuItem { text: qsTr("В корзину"); onTriggered: trashDialog.open() }
    }
    Dialog {
        id: renameDialog
        anchors.centerIn: parent
        modal: true
        title: qsTr("Новое название")
        standardButtons: Dialog.Ok | Dialog.Cancel
        TextField { id: renameField; width: 420; selectByMouse: true; onAccepted: renameDialog.accept() }
        onAccepted: Engine.renameProject(menu.project.id, renameField.text)
    }
    Dialog {
        id: trashDialog
        anchors.centerIn: parent
        modal: true
        title: qsTr("Убрать мод в корзину?")
        standardButtons: Dialog.Yes | Dialog.No
        Label { text: menu.project ? "«" + menu.project.name + qsTr("» переедет в projects/_trash — вернуть можно руками.") : "" }
        onAccepted: Engine.trashProject(menu.project.id)
    }

    // «Бесконечное лето»: the game and every mod in it, the Workshops - a note pinned on the album
    Rectangle {
        x: 1190; y: 176; width: centerRow.implicitWidth + 40; height: 64
        rotation: 2
        radius: 6
        color: centerArea.containsMouse ? "#f6ecd2" : Theme.paper
        border.color: "#c9b58a"; border.width: 2
        Rectangle { x: parent.width / 2 - 40; y: -10; width: 80; height: 20; rotation: -3; color: "#99d8332f" }
        Row {
            id: centerRow
            anchors.centerIn: parent
            spacing: 10
            Text { text: "▶"; color: Theme.pioneer; font.pixelSize: 26; anchors.verticalCenter: parent.verticalCenter }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text { text: qsTr("Бесконечное лето"); color: Theme.ink; font.family: Theme.riffic; font.pixelSize: 26; font.bold: true }
                Text { text: qsTr("игра, все моды, Мастерские"); color: "#7d6a4c"; font.family: Theme.ui; font.pixelSize: 15 }
            }
        }
        MouseArea { id: centerArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.click(); album.center() } }
    }

    FileDialog {
        id: rpyPicker
        title: qsTr("Открыть сценарий Ren’Py")
        nameFilters: [qsTr("Сценарии Ren’Py (*.rpy)"), qsTr("Все файлы (*)")]
        onAccepted: album.importScript(selectedFile)
    }
    function importScript(url) {
        const id = Engine.importRpy(url)
        if (id) album.open(id)
    }
    Rectangle {
        id: importButton
        x: 788; y: 950
        width: Math.min(364, Math.max(252, importLabel.implicitWidth + 58)); height: 62
        radius: 8
        color: importHover.containsMouse ? "#e5f1ae" : "#f1e7c8"
        border.width: 2; border.color: "#b69560"
        Text {
            id: importLabel
            anchors.centerIn: parent
            width: parent.width - 22
            text: qsTr("Открыть .rpy")
            color: Theme.ink; font.family: Theme.riffic; font.pixelSize: 26; font.bold: true
            horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
        }
        MouseArea {
            id: importHover
            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: rpyPicker.open()
        }
        ToolTip.visible: importHover.containsMouse
        ToolTip.text: qsTr("Создать новый мод из сценария Ren’Py. Исходный файл останется на месте.")
    }
    DropArea {
        anchors.fill: parent
        onEntered: (drag) => {
            drag.accepted = drag.hasUrls && drag.urls.length === 1 && /\.rpyc?$/i.test(drag.urls[0].toString())
        }
        onDropped: (drop) => {
            if (drop.hasUrls && drop.urls.length === 1) {
                drop.acceptProposedAction()
                album.importScript(drop.urls[0])
            }
        }
        Rectangle {
            visible: parent.containsDrag
            anchors.fill: parent; color: "#be102219"
            Text {
                anchors.centerIn: parent
                text: qsTr("Отпусти файл, чтобы создать новый мод")
                color: "#f1e7c8"; font.family: Theme.riffic; font.pixelSize: 42
            }
        }
    }

    // ES-style "Назад"
    Text {
        id: backText
        x: 470; y: 960
        text: qsTr("‹ Назад")
        color: backArea.containsMouse ? "#9bd35a" : "#f1e7c8"
        font.family: Theme.riffic; font.pixelSize: 36; font.bold: true
        MouseArea { id: backArea; anchors.fill: parent; anchors.margins: -10; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.click(); album.back() } }
    }
    Text {
        x: 1180; y: 968
        text: qsTr("Папка модов")
        color: folderArea.containsMouse ? "#9bd35a" : "#cbbd99"
        font.family: Theme.ui; font.pixelSize: 24
        MouseArea { id: folderArea; anchors.fill: parent; anchors.margins: -8; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Engine.openFolder(Engine.appRoot + "/projects") }
    }
}
