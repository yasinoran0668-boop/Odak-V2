import QtQuick
import QtQuick.Layouts
import "../code/Theme.js" as Theme

Item {
    id: rowRoot
    required property var hud
    property var parts: []
    property var labels: []
    property int highlightIndex: -1
    property int fastFromIndex: -1
    property bool showColons: true
    property bool useFlip: true
    property int targetCardSize: 52
    property real availableWidth: 0
    property bool accentAll: false
    property color plainColor: hud.palette.textPrimary

    readonly property int effectiveSize: {
        var base = Math.max(18, targetCardSize);
        if (availableWidth <= 0 || !parts || parts.length === 0) return base;
        var units = 0;
        var extraPx = 12;
        for (var i = 0; i < parts.length; i++) {
            var cnt = Math.max(1, String(parts[i]).length);
            units += cnt * 0.72 + Math.max(0, cnt - 1) * 0.06;
            extraPx += Math.max(0, cnt - 1) * 2;
            if (i > 0) {
                units += showColons ? 0.36 : 0.22;
                extraPx += showColons ? 6 : 8;
            }
        }
        var fit = Math.floor((availableWidth - extraPx) / Math.max(1, units));
        return Math.max(18, Math.min(base, fit));
    }

    readonly property int partGap: showColons
        ? Math.max(2, Math.round(effectiveSize * 0.09))
        : Math.max(6, Math.round(effectiveSize * 0.16))
    readonly property int digitGap: Math.max(2, Math.round(effectiveSize * 0.06))
    readonly property bool hasLabels: labels && labels.length > 0

    implicitWidth: mainRow.implicitWidth
    implicitHeight: mainRow.implicitHeight

    RowLayout {
        id: mainRow
        anchors.centerIn: parent
        spacing: rowRoot.partGap

        Repeater {
            model: rowRoot.parts ? rowRoot.parts.length : 0
            delegate: RowLayout {
                id: partBlock
                required property int index
                readonly property string partStr: String(rowRoot.parts[index] || "00")
                readonly property bool isHi: rowRoot.accentAll || (index === rowRoot.highlightIndex)
                readonly property bool isFast: rowRoot.fastFromIndex >= 0 && index >= rowRoot.fastFromIndex
                readonly property string lblStr: (rowRoot.labels && index < rowRoot.labels.length) ? String(rowRoot.labels[index] || "") : ""

                spacing: rowRoot.partGap

                Text {
                    visible: rowRoot.showColons && partBlock.index > 0
                    text: ":"
                    color: rowRoot.useFlip
                        ? (partBlock.isHi ? hud.palette.accent : hud.palette.textMuted)
                        : rowRoot.plainColor
                    font.pixelSize: Math.max(14, Math.round(rowRoot.effectiveSize * (rowRoot.useFlip ? 0.62 : 0.72)))
                    font.bold: true
                    Layout.alignment: Qt.AlignVCenter
                    Layout.bottomMargin: rowRoot.hasLabels ? 16 : 2
                }

                ColumnLayout {
                    spacing: 4
                    Layout.alignment: Qt.AlignVCenter

                    RowLayout {
                        visible: rowRoot.useFlip
                        spacing: rowRoot.digitGap
                        Layout.alignment: Qt.AlignHCenter

                        Repeater {
                            model: partBlock.partStr.length
                            delegate: FlipDigit {
                                required property int index
                                digit: partBlock.partStr[index]
                                cardSize: rowRoot.effectiveSize
                                cardBg: hud.palette.flipBg
                                textColor: partBlock.isHi ? hud.palette.accent : hud.palette.flipText
                                accentBorder: partBlock.isHi ? Theme.rgba(hud.palette.accent, 0.45) : "transparent"
                                fastMode: partBlock.isFast
                            }
                        }
                    }

                    Text {
                        visible: !rowRoot.useFlip
                        text: partBlock.partStr
                        color: partBlock.isHi ? hud.palette.accent : rowRoot.plainColor
                        font.pixelSize: Math.max(16, Math.round(rowRoot.effectiveSize * 0.78))
                        font.bold: true
                        font.family: "monospace"
                        Layout.alignment: Qt.AlignHCenter
                    }

                    Text {
                        visible: partBlock.lblStr.length > 0
                        text: partBlock.lblStr
                        color: partBlock.isHi ? hud.palette.accent : hud.palette.textMuted
                        font.pixelSize: rowRoot.effectiveSize >= 64 ? hud.fs(12) : hud.fs(10)
                        font.bold: true
                        font.letterSpacing: 1.1
                        Layout.alignment: Qt.AlignHCenter
                    }
                }
            }
        }
    }
}
