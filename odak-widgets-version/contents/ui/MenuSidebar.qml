import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import "../code/Theme.js" as Theme

Rectangle {
    id: sidebar
    required property var hud
    required property var menuItemsModel
    required property string activeTabId

    signal tabSelected(string tabId)
    signal customizeRequested()

    implicitWidth: 164
    implicitHeight: 260
    radius: 10
    color: hud.palette.subCardBg
    border.width: 1
    border.color: hud.palette.cardBorder
    clip: true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 6
        spacing: 6

        QQC2.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

            ColumnLayout {
                width: Math.max(100, parent.width)
                spacing: 4

                Repeater {
                    model: sidebar.menuItemsModel
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool selected: sidebar.activeTabId === modelData.id

                        Layout.fillWidth: true
                        height: 34
                        radius: 8
                        color: selected ? Theme.rgba(hud.palette.accent, 0.16)
                             : sideBtnMouse.containsMouse ? hud.palette.buttonHover : "transparent"
                        border.width: 1
                        border.color: selected ? Theme.rgba(hud.palette.accent, 0.45) : "transparent"

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 10
                            anchors.rightMargin: 8
                            text: hud.tr(modelData.key)
                            color: selected ? hud.palette.accent : hud.palette.textSecondary
                            font.pixelSize: hud.fs(12)
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            id: sideBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: sidebar.tabSelected(modelData.id)
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 30
            radius: 7
            color: sideEditMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.18) : hud.palette.buttonBg
            border.width: 1
            border.color: Theme.rgba(hud.palette.accent, 0.35)

            Text {
                anchors.centerIn: parent
                text: hud.uiLang === "en" ? "☰ Edit Menu" : "☰ Menüyü Düzenle"
                color: hud.palette.accent
                font.pixelSize: hud.fs(11)
                font.bold: true
            }

            MouseArea {
                id: sideEditMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: sidebar.customizeRequested()
            }
        }
    }
}
