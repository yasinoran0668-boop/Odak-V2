import QtQuick

Item {
    id: root
    property string digit: "0"
    property int cardSize: 54
    property color cardBg: "#1E1E24"
    property color textColor: "#FFFFFF"
    property color accentBorder: "transparent"

    implicitWidth: Math.round(cardSize * 0.72)
    implicitHeight: cardSize

    FontLoader {
        id: ddinBold
        source: Qt.resolvedUrl("../fonts/D-DINCondensed-Bold.ttf")
    }

    Rectangle {
        id: card
        anchors.fill: parent
        radius: Math.max(6, Math.round(cardSize * 0.14))
        color: root.cardBg
        border.width: root.accentBorder.a > 0 ? 1.5 : 1
        border.color: root.accentBorder.a > 0 ? root.accentBorder : Qt.rgba(1, 1, 1, 0.08)
        clip: true

        // Top subtle half-card sheen
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: parent.height / 2
            color: Qt.rgba(1, 1, 1, 0.045)
        }

        Item {
            id: digitHolder
            anchors.fill: parent

            Text {
                id: label
                anchors.centerIn: parent
                text: root.digit
                color: root.textColor
                font.pixelSize: Math.max(12, Math.round(root.cardSize * 0.78))
                font.bold: true
                font.family: ddinBold.status === FontLoader.Ready ? ddinBold.name : "monospace"
            }
        }

        // Center split seam
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 1.5
            color: Qt.rgba(0, 0, 0, 0.52)
        }

        SequentialAnimation {
            id: flipAnim
            NumberAnimation {
                target: digitHolder
                property: "scale"
                from: 0.88
                to: 1.0
                duration: 180
                easing.type: Easing.OutBack
            }
        }
    }

    onDigitChanged: {
        flipAnim.restart();
    }
}
