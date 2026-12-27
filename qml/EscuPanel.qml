import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import GenryBL

ColumnLayout {
    id: panel
    spacing: 12
    signal back()
    readonly property var bridge: Engine.escu
    readonly property var modelState: bridge.state
    property var tags: []
    property string coverOverride: ""
    property bool tagsReady: false
    readonly property bool update: !!modelState.selected
    readonly property bool busy: !!modelState.busy
    readonly property bool locked: busy || !!modelState.success
    readonly property string preview: coverOverride || modelState.preview || ""
    readonly property var codes: ["", "russian", "english", "german", "french", "spanish", "brazilian", "schinese", "japanese", "koreana", "polish", "turkish", "ukrainian"]
    readonly property bool haveTags: !!modelState.groups && modelState.groups.length > 0
    function setup() {
        titleField.text = modelState.title || ""
        description.text = modelState.description || ""
        tagsReady = false
        tags = []
        coverOverride = ""
        localeBox.currentIndex = 0
        changeText.checked = false
        changeTags.checked = false
        adoptTags()
    }
    function adoptTags() {
        if (tagsReady || !modelState.ready || !modelState.suggested) return
        tags = modelState.suggested.slice()
        tagsReady = true
    }
    function send(test) {
        bridge.execute({ title: titleField.text, description: description.text, tags: tags,
                         language: codes[localeBox.currentIndex] || "", cover: coverOverride,
                         replaceTags: changeTags.checked, replaceText: changeText.checked }, test)
    }
    Component.onCompleted: setup()
    Connections {
        target: panel.bridge
        function onChanged() { panel.adoptTags() }
    }

    FileDialog {
        id: chooseExe
        title: qsTr("Выбери загрузчик игры")
        nameFilters: ["ES_Content_Uploader.exe (ES_Content_Uploader.exe)"]
        onAccepted: { panel.tagsReady=false; panel.bridge.selectTool(selectedFile) }
    }
    FileDialog {
        id: chooseImage
        title: qsTr("Обложка мода до 1 МБ")
        nameFilters: [qsTr("Обложка (*.png *.jpg *.jpeg *.webp *.gif)")]
        onAccepted: panel.coverOverride = panel.bridge.localPath(selectedFile)
    }
    component Caption: Text {
        color: Theme.dim
        font.family: Theme.ui
        font.pixelSize: 14
        textFormat: Text.PlainText
    }
    component SmallButton: Button {
        id: b
        property bool important: false
        implicitHeight: 34
        implicitWidth: label.implicitWidth + 26
        opacity: enabled ? 1 : .45
        contentItem: Text {
            id: label
            text: b.text
            color: b.important ? "#17230d" : Theme.text
            font.family: Theme.ui
            font.pixelSize: 14
            font.bold: true
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
        }
        background: Rectangle {
            radius: 8
            color: b.important ? (b.hovered ? "#c0ee84" : Theme.accent) : (b.hovered ? Theme.panel3 : Theme.panel2)
            border.color: b.activeFocus ? Theme.gold : b.important ? "#8fba57" : Theme.line
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        Rectangle {
            width: 7; height: 7; radius: 4
            color: panel.modelState.ready ? Theme.good : panel.busy ? Theme.gold : Theme.bad
        }
        Caption { text: "ESCU  " + (panel.modelState.version || ""); color: Theme.gold; font.bold: true }
        Caption {
            Layout.fillWidth: true; elide: Text.ElideMiddle
            text: panel.modelState.program || qsTr("Загрузчик игры не выбран")
            ToolTip.visible: exeHover.hovered; ToolTip.text: text
            HoverHandler { id: exeHover }
        }
        SmallButton { text: qsTr("Найти в игре"); enabled: !panel.locked; onClicked: { panel.tagsReady=false;panel.bridge.useInstalled() } }
        SmallButton { text: qsTr("Выбрать EXE"); enabled: !panel.locked; onClicked: chooseExe.open() }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 18
        ColumnLayout {
            Layout.preferredWidth: 235
            Layout.maximumWidth: 235
            Layout.minimumWidth: 196
            Layout.fillHeight: true
            spacing: 10
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(232, Math.max(127, panel.height - 416))
                color: Theme.bg2; border.color: Theme.line; radius: 10
                Image {
                    id: picture; anchors.fill: parent; anchors.margins: 5; fillMode: Image.PreserveAspectFit
                    cache: false; asynchronous: true; sourceSize: Qt.size(512,512)
                    source: panel.bridge.imageUrl(panel.preview)
                }
                Caption {
                    visible: picture.status !== Image.Ready
                    anchors.centerIn: parent; text: qsTr("Обложку подберёт ESCU")
                    font.pixelSize: 13
                }
            }
            RowLayout {
                Layout.fillWidth: true
                SmallButton { text: qsTr("Своя обложка"); enabled: !panel.locked; onClicked: chooseImage.open(); Layout.fillWidth: true }
                SmallButton { visible: !!panel.coverOverride; text: qsTr("Сброс"); enabled: !panel.locked; onClicked: panel.coverOverride="" }
            }
            Caption { text: qsTr("Папка мода"); font.bold: true; color: Theme.text }
            Caption {
                Layout.fillWidth: true; wrapMode: Text.WrapAnywhere;maximumLineCount: 3;elide: Text.ElideMiddle
                text: panel.modelState.folder || ""
                ToolTip.visible: pathHover.hovered; ToolTip.text: text
                HoverHandler { id: pathHover }
            }
            Item { Layout.fillHeight: true }
            Caption {
                Layout.fillWidth: true; wrapMode: Text.WrapAnywhere
                text: panel.update ? qsTr("Обновление №") + panel.modelState.selected
                        : panel.modelState.candidate ? qsTr("Проверь предмет №")+panel.modelState.candidate : qsTr("Новый предмет")
                color: Theme.gold; font.bold: true
            }
            SmallButton {
                text: qsTr("Мои работы в Steam"); Layout.fillWidth: true
                visible: !panel.modelState.demo && !panel.modelState.fixed
                enabled: !panel.busy && !!panel.modelState.ready
                onClicked: panel.bridge.loadItems()
            }
            ComboBox {
                id: choice
                visible: !!panel.modelState.listed && !panel.modelState.fixed
                Layout.fillWidth: true
                enabled: !panel.locked
                model: [qsTr("Выбери действие"),qsTr("Создать новый предмет")].concat((panel.modelState.items || []).map(x => (x.title || "№"+x.itemId)+" · "+x.itemId))
                currentIndex: panel.modelState.uncertain ? 0 : panel.update ? 2+(panel.modelState.items||[]).findIndex(x=>x.itemId===panel.modelState.selected) : 1
                onActivated: index => { if(index>0)panel.bridge.selectItem(index===1?"":panel.modelState.items[index-2].itemId) }
            }
        }
        Rectangle { Layout.fillHeight:true; implicitWidth:1;color:Theme.line }
        ScrollView {
            id: details
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            ColumnLayout {
                width: details.availableWidth - 14
                spacing: 9
                DarkCheck {
                    id: changeText; visible: panel.update; enabled: !panel.locked
                    text: qsTr("Передать название и описание из проекта")
                }
                RowLayout {
                    Layout.fillWidth: true; enabled: !panel.locked && (!panel.update || changeText.checked)
                    opacity: enabled ? 1 : .55
                    TextField {
                        id: titleField
                        Layout.fillWidth: true; Layout.preferredHeight: 37
                        placeholderText: qsTr("Название мода");placeholderTextColor:Theme.dim
                        font.family: Theme.ui; font.pixelSize: 17; font.bold: true
                        color: Theme.text;selectByMouse:true
                        background: Rectangle { radius: 7;color: Theme.bg2;border.color: titleField.activeFocus ? Theme.accent : Theme.line }
                    }
                    DarkCombo {
                        id: localeBox
                        Layout.preferredWidth: 176;Layout.preferredHeight:37
                        model: [qsTr("Язык из ESCU"),"Русский","English","Deutsch","Français","Español","Português (BR)","简体中文","日本語","한국어","Polski","Türkçe","Українська"]
                    }
                }
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 92
                    radius:7;color:Theme.bg2
                    border.color:description.activeFocus ? Theme.accent : Theme.line
                    enabled: !panel.locked && (!panel.update || changeText.checked)
                    opacity:enabled?1:.55
                    ScrollView {
                        anchors.fill:parent;anchors.margins:3
                        TextArea {
                            id: description; wrapMode:TextEdit.Wrap; selectByMouse:true; textFormat: TextEdit.PlainText
                            placeholderText:qsTr("Описание можно дописать в загрузчике. Поддерживается BBCode.")
                            placeholderTextColor:Theme.dim; color:Theme.text; font.family:Theme.ui; font.pixelSize:15
                        }
                    }
                }
                DarkCheck {
                    id: changeTags; visible: panel.update;enabled: !panel.locked
                    text: qsTr("Заменить пользовательские теги в Steam")
                }
                Repeater {
                    model:panel.modelState.groups || []
                    ColumnLayout {
                        id: section
                        required property var modelData
                        Layout.fillWidth: true
                        readonly property int selectedCount: modelData.options.filter(x=>panel.tags.includes(x.value)).length
                        enabled: !panel.locked && (!panel.update || changeTags.checked)
                        opacity:enabled?1:.56
                        spacing:5
                        Caption {
                            color:Theme.text; font.bold:true
                            text:section.modelData.name+(section.modelData.limit<0 ? "" : "    "+section.selectedCount+" / "+section.modelData.limit)
                        }
                        Flow {
                            Layout.fillWidth:true;Layout.preferredHeight: implicitHeight
                            spacing:5
                            Repeater {
                                model:section.modelData.options
                                Button {
                                    id: tag
                                    required property var modelData
                                    readonly property bool chosen:panel.tags.includes(modelData.value)
                                    enabled: chosen || section.modelData.limit<0 || section.selectedCount<section.modelData.limit
                                    opacity:enabled ? 1 : .45
                                    implicitWidth: tagLabel.implicitWidth+21
                                    implicitHeight:28
                                    contentItem: Caption {
                                        id:tagLabel; text:tag.modelData.label
                                        horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
                                        color:tag.chosen?Theme.accent:Theme.text
                                    }
                                    background: Rectangle {
                                        radius:14;color:tag.chosen?"#243c20":tag.hovered?Theme.panel3:Theme.panel2
                                        border.color:tag.activeFocus?Theme.gold:tag.chosen?Theme.accent:Theme.line
                                    }
                                    onClicked: panel.tags=chosen ? panel.tags.filter(x=>x!==modelData.value) : panel.tags.concat([modelData.value])
                                }
                            }
                        }
                    }
                }
                Caption {visible:!panel.haveTags; text:qsTr("Список тегов появится после подключения ESCU.") }
            }
        }
    }
    Rectangle {
        Layout.fillWidth:true; implicitHeight:notice.implicitHeight+20;radius:8;color:Theme.bg2
        Caption {
            id:notice;anchors.verticalCenter:parent.verticalCenter;anchors.left:parent.left;anchors.right:parent.right
            anchors.leftMargin:14;anchors.rightMargin:14
            text:panel.modelState.message||"";wrapMode:Text.Wrap;maximumLineCount:3;elide:Text.ElideRight
            color:panel.modelState.error?Theme.bad:panel.modelState.checked||panel.modelState.success?Theme.good:Theme.text
        }
        Rectangle {
            anchors.bottom:parent.bottom; implicitHeight:3; radius:1;color:Theme.accent
            width:parent.width*(Math.max(0,panel.modelState.progress||0)/100)
        }
    }
    RowLayout {
        Layout.fillWidth:true;spacing:10
        SmallButton {text: panel.modelState.demo ? qsTr("Закрыть") : qsTr("Назад");enabled:!panel.busy;onClicked:panel.back()}
        Caption {
            Layout.fillWidth:true;wrapMode:Text.Wrap;font.pixelSize:13
            text:panel.modelState.demo ? qsTr("Проверка примера без создания предмета.") :
                 panel.modelState.success ? qsTr("Создано с помощью GenryBL") :
                 panel.update ? qsTr("Видимость и переводы остаются в ESCU.") :
                 qsTr("ESCU создаст приватный черновик. Загрузку подтверждаешь в его окне.")
        }
        SmallButton {
            objectName:"escuCheck";text:qsTr("Проверить без Steam");important: !!panel.modelState.demo
            enabled:!!panel.modelState.ready&&!panel.locked;onClicked:panel.send(true)
            visible:!panel.modelState.success
        }
        SmallButton {
            objectName:"escuForm";visible:!panel.modelState.demo
            important:true;enabled:!!panel.modelState.ready&&!panel.busy&&!panel.modelState.uncertain
            text: panel.modelState.success ? qsTr("Страница мода") : panel.update?qsTr("Открыть обновление"):qsTr("Открыть в ESCU")
            onClicked: {
                if(panel.modelState.success) Qt.openUrlExternally("https://steamcommunity.com/sharedfiles/filedetails/?id="+panel.modelState.selected)
                else panel.send(false)
            }
        }
    }
}
