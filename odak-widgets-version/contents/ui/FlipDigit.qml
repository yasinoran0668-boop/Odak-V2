import QtQuick

Item {
    id: root
    property string digit: "0"
    property int cardSize: 54
    property color cardBg: "#1E1E24"
    property color textColor: "#FFFFFF"
    property color accentBorder: "transparent"

    implicitWidth: Math.round(cardSize * 0.78)
    implicitHeight: cardSize

    Rectangle {
        id: card
        anchors.fill: parent
        radius: Math.max(6, Math.round(cardSize * 0.14))
        color: root.cardBg
        border.width: root.accentBorder === "transparent" ? 1 : 1.5
        border.color: root.accentBorder === "transparent" ? Qt.rgba(1, 1, 1, 0.08) : root.accentBorder
        clip: true

        // Top subtle sheen
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: parent.height / 2
            color: Qt.rgba(1, 1, 1, 0.04)
        }

        Text {
            id: label
            anchors.centerIn: parent
            text: root.digit
            color: root.textColor
            font.pixelSize: Math.round(root.cardSize * 0.64)
            font.bold: true
            font.family: "monospace"
        }

        // Center split seam
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 1.5
            color: Qt.rgba(0, 0, 0, 0.48)
        }

        SequentialAnimation {
            id: pulseAnim
            NumberAnimation {
                target: label
                property: "scale"
                from: 0.90
                to: 1.0
                duration: 180
                easing.type: Easing.OutBack
            }
        }
    }

    onDigitChanged: {
        pulseAnim.restart();
    }
}
