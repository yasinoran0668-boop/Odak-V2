import QtQuick

Item {
    id: root
    property string digit: "0"
    property int cardSize: 54
    property color cardBg: "#1E1E24"
    property color textColor: "#FFFFFF"
    property color accentBorder: "transparent"
    property bool fastMode: false

    property string prevDigit: digit
    property string currDigit: digit
    property bool flipping: false
    property bool _ready: false
    property double _lastChangeMs: 0

    readonly property int cardW: Math.max(18, Math.round(cardSize * 0.72))
    readonly property int cardH: Math.max(26, cardSize)
    readonly property int halfH: Math.floor(cardH / 2)
    readonly property int botH: cardH - halfH
    readonly property int cardRadius: Math.max(5, Math.round(cardSize * 0.14))
    readonly property int fontPx: Math.max(12, Math.round(cardSize * 0.78))
    readonly property color topColor: Qt.lighter(root.cardBg, 1.07)
    readonly property color botColor: Qt.darker(root.cardBg, 1.08)

    implicitWidth: cardW
    implicitHeight: cardH

    FontLoader {
        id: ddinBold
        source: Qt.resolvedUrl("../fonts/D-DINCondensed-Bold.ttf")
    }

    readonly property string fontFam: ddinBold.status === FontLoader.Ready ? ddinBold.name : "monospace"

    // Static TOP half (shows incoming/current digit behind folding top flap)
    Item {
        id: topStaticClip
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: root.halfH
        clip: true
        z: 1

        Rectangle {
            width: parent.width
            height: root.cardH
            anchors.top: parent.top
            radius: root.cardRadius
            color: root.topColor

            Text {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: root.currDigit
                color: root.textColor
                font.pixelSize: root.fontPx
                font.bold: true
                font.family: root.fontFam
            }
        }
    }

    // Static BOTTOM half (keeps previous digit visible until bottom flap lands)
    Item {
        id: bottomStaticClip
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: root.botH
        clip: true
        z: 1

        Rectangle {
            width: parent.width
            height: root.cardH
            anchors.bottom: parent.bottom
            radius: root.cardRadius
            color: root.botColor

            Text {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: root.flipping ? root.prevDigit : root.currDigit
                color: root.textColor
                font.pixelSize: root.fontPx
                font.bold: true
                font.family: root.fontFam
            }
        }
    }

    // Animated TOP flap (folds prevDigit down around center seam: 0 -> 90 deg)
    Item {
        id: topFlap
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: root.halfH
        visible: root.flipping && topRot.angle < 89.5
        z: 4

        transform: Rotation {
            id: topRot
            origin.x: topFlap.width / 2
            origin.y: topFlap.height
            axis { x: 1; y: 0; z: 0 }
            angle: 0
        }

        Item {
            anchors.fill: parent
            clip: true

            Rectangle {
                width: parent.width
                height: root.cardH
                anchors.top: parent.top
                radius: root.cardRadius
                color: root.topColor

                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: root.prevDigit
                    color: root.textColor
                    font.pixelSize: root.fontPx
                    font.bold: true
                    font.family: root.fontFam
                }

                Rectangle {
                    anchors.fill: parent
                    radius: root.cardRadius
                    color: "#000000"
                    opacity: Math.min(0.45, Math.max(0, topRot.angle / 180.0))
                }
            }
        }
    }

    // Animated BOTTOM flap (unfolds currDigit around center seam: -90 -> 0 deg with OutBack rebound)
    Item {
        id: botFlap
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: root.botH
        visible: root.flipping && botRot.angle > -89.5
        z: 5

        transform: Rotation {
            id: botRot
            origin.x: botFlap.width / 2
            origin.y: 0
            axis { x: 1; y: 0; z: 0 }
            angle: -90
        }

        Item {
            anchors.fill: parent
            clip: true

            Rectangle {
                width: parent.width
                height: root.cardH
                anchors.bottom: parent.bottom
                radius: root.cardRadius
                color: root.botColor

                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: root.currDigit
                    color: root.textColor
                    font.pixelSize: root.fontPx
                    font.bold: true
                    font.family: root.fontFam
                }

                Rectangle {
                    anchors.fill: parent
                    radius: root.cardRadius
                    color: "#FFFFFF"
                    opacity: Math.min(0.16, Math.max(0, Math.abs(botRot.angle) / 520.0))
                }
            }
        }
    }

    // Center split hinge seam
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 1
        anchors.rightMargin: 1
        y: root.halfH
        height: 1.5
        color: Qt.rgba(0, 0, 0, 0.55)
        z: 8
    }

    // Smooth rounded outer border (drawn cleanly over clipped halves -> zero corner triangles!)
    Rectangle {
        anchors.fill: parent
        radius: root.cardRadius
        color: "transparent"
        border.width: root.accentBorder.a > 0 ? 1.5 : 1
        border.color: root.accentBorder.a > 0 ? root.accentBorder : Qt.rgba(1, 1, 1, 0.10)
        z: 9
    }

    SequentialAnimation {
        id: flipSeq
        PropertyAction { target: topRot; property: "angle"; value: 0 }
        PropertyAction { target: botRot; property: "angle"; value: -90 }
        NumberAnimation {
            target: topRot
            property: "angle"
            from: 0
            to: 90
            duration: 155
            easing.type: Easing.InQuad
        }
        NumberAnimation {
            target: botRot
            property: "angle"
            from: -90
            to: 0
            duration: 215
            easing.type: Easing.OutBack
            easing.overshoot: 1.25
        }
        ScriptAction {
            script: {
                root.prevDigit = root.currDigit;
                root.flipping = false;
            }
        }
    }

    Component.onCompleted: {
        root.prevDigit = root.digit;
        root.currDigit = root.digit;
        root._ready = true;
    }

    onDigitChanged: {
        if (!root._ready) {
            root.prevDigit = root.digit;
            root.currDigit = root.digit;
            return;
        }
        if (root.digit === root.currDigit) return;

        var now = Date.now();
        var dt = now - root._lastChangeMs;
        root._lastChangeMs = now;

        if (root.fastMode || (dt > 0 && dt < 180)) {
            flipSeq.stop();
            root.prevDigit = root.digit;
            root.currDigit = root.digit;
            root.flipping = false;
            return;
        }

        root.prevDigit = root.currDigit;
        root.currDigit = root.digit;
        root.flipping = true;
        flipSeq.restart();
    }
}
