import QtQuick
import QtQuick.Layouts
import "../code/Theme.js" as Theme

RowLayout {
    id: bar
    required property var hud
    required property var menuItemsModel
    required property string activeTabId

    signal tabSelected(string tabId)
    signal customizeRequested()

    spacing: 5
    Layout.preferredHeight: 34

    readonly property int itemCount: menuItemsModel ? menuItemsModel.length : 0
    readonly property bool stretchEvenly: itemCount > 0 && itemCount <= 8 && horizFlick.width >= itemCount * 84

    function scrollBy(dx) {
        var maxX = Math.max(0, horizFlick.contentWidth - horizFlick.width);
        horizFlick.contentX = Math.max(0, Math.min(maxX, horizFlick.contentX + dx));
    }

    // Left overflow scroll button
    Rectangle {
        visible: horizFlick.contentWidth > horizFlick.width + 2
        Layout.preferredWidth: 24
        Layout.preferredHeight: 34
        radius: 7
        color: leftScrollMouse.containsMouse ? hud.palette.buttonHover : hud.palette.buttonBg
        border.width: 1
        border.color: hud.palette.cardBorder
        opacity: horizFlick.contentX > 2 ? 1.0 : 0.40

        Text {
            anchors.centerIn: parent
            text: "‹"
            color: hud.palette.textPrimary
            font.pixelSize: hud.fs(16)
            font.bold: true
        }
        MouseArea {
            id: leftScrollMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: horizFlick.contentX > 2
            cursorShape: Qt.PointingHandCursor
            onClicked: bar.scrollBy(-170)
        }
    }

    Flickable {
        id: horizFlick
        Layout.fillWidth: true
        Layout.preferredHeight: 34
        height: 34
        clip: true
        contentHeight: 34
        contentWidth: horizRow.implicitWidth
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: function(ev) {
                var dx = Math.abs(ev.angleDelta.x) > Math.abs(ev.angleDelta.y)
                    ? ev.angleDelta.x
                    : ev.angleDelta.y;
                bar.scrollBy(-dx * 0.65);
                ev.accepted = true;
            }
        }

        Row {
            id: horizRow
            height: 34
            spacing: 4

            Repeater {
                model: bar.menuItemsModel
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool selected: bar.activeTabId === modelData.id

                    width: bar.stretchEvenly
                        ? Math.max(68, Math.floor((horizFlick.width - 4 * Math.max(0, bar.itemCount - 1)) / Math.max(1, bar.itemCount)))
                        : Math.max(76, Math.round(tabLblH.implicitWidth + 24))
                    height: 34
                    radius: 8
                    color: selected ? Theme.rgba(hud.palette.accent, 0.16)
                         : tabMouseH.containsMouse ? hud.palette.buttonHover : "transparent"
                    border.width: 1
                    border.color: selected ? Theme.rgba(hud.palette.accent, 0.45) : "transparent"

                    Text {
                        id: tabLblH
                        anchors.centerIn: parent
                        width: bar.stretchEvenly ? parent.width - 8 : implicitWidth
                        horizontalAlignment: Text.AlignHCenter
                        text: hud.tr(modelData.key)
                        color: selected ? hud.palette.accent : hud.palette.textSecondary
                        font.pixelSize: hud.fs(12)
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        id: tabMouseH
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: bar.tabSelected(modelData.id)
                    }
                }
            }
        }
    }

    // Right overflow scroll button
    Rectangle {
        visible: horizFlick.contentWidth > horizFlick.width + 2
        Layout.preferredWidth: 24
        Layout.preferredHeight: 34
        radius: 7
        color: rightScrollMouse.containsMouse ? hud.palette.buttonHover : hud.palette.buttonBg
        border.width: 1
        border.color: hud.palette.cardBorder
        opacity: horizFlick.contentX < (horizFlick.contentWidth - horizFlick.width - 2) ? 1.0 : 0.40

        Text {
            anchors.centerIn: parent
            text: "›"
            color: hud.palette.textPrimary
            font.pixelSize: hud.fs(16)
            font.bold: true
        }
        MouseArea {
            id: rightScrollMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: horizFlick.contentX < (horizFlick.contentWidth - horizFlick.width - 2)
            cursorShape: Qt.PointingHandCursor
            onClicked: bar.scrollBy(170)
        }
    }

    // Customize Menu trigger
    Rectangle {
        Layout.preferredWidth: 34
        Layout.preferredHeight: 34
        radius: 8
        color: hud.menuCustomizerOpen || editMenuMouse.containsMouse
            ? Theme.rgba(hud.palette.accent, 0.22)
            : hud.palette.buttonBg
        border.width: 1
        border.color: hud.menuCustomizerOpen || editMenuMouse.containsMouse
            ? hud.palette.accent
            : hud.palette.cardBorder

        Text {
            anchors.centerIn: parent
            text: "☰"
            color: hud.palette.accent
            font.pixelSize: hud.fs(14)
            font.bold: true
        }
        MouseArea {
            id: editMenuMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: bar.customizeRequested()
        }
    }
}
