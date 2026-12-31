import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme

Item {
    id: view
    required property var hud
    readonly property bool useFlip: Plasmoid.configuration.digitStyle !== "plain"

    ColumnLayout {
        anchors.fill: parent
        spacing: 12

        Item { Layout.fillHeight: true }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 12

            Repeater {
                model: [
                    { key: "DAYS", val: hud.countdown.days, hi: false },
                    { key: "HOURS", val: hud.countdown.hours, hi: false },
                    { key: "MINUTES", val: hud.countdown.minutes, hi: false },
                    { key: "SECONDS", val: hud.countdown.seconds, hi: true }
                ]
                delegate: ColumnLayout {
                    required property var modelData
                    spacing: 6
                    Layout.alignment: Qt.AlignHCenter

                    RowLayout {
                        visible: view.useFlip
                        spacing: 4
                        Layout.alignment: Qt.AlignHCenter

                        Repeater {
                            model: String(modelData.val).length
                            delegate: FlipDigit {
                                required property int index
                                digit: String(modelData.val)[index]
                                cardSize: 58
                                cardBg: hud.palette.flipBg
                                textColor: modelData.hi ? hud.palette.accent : hud.palette.flipText
                                accentBorder: modelData.hi ? Theme.rgba(hud.palette.accent, 0.45) : "transparent"
                            }
                        }
                    }

                    Text {
                        visible: !view.useFlip
                        text: modelData.val
                        color: modelData.hi ? hud.palette.accent : hud.palette.textPrimary
                        font.pixelSize: 44
                        font.bold: true
                        font.family: "monospace"
                        Layout.alignment: Qt.AlignHCenter
                    }

                    Text {
                        text: hud.tr(modelData.key)
                        color: modelData.hi ? hud.palette.accent : hud.palette.textMuted
                        font.pixelSize: 9.5
                        font.bold: true
                        font.letterSpacing: 1.2
                        Layout.alignment: Qt.AlignHCenter
                    }
                }
            }
        }

        // Progress bar
        ColumnLayout {
            visible: Boolean(Plasmoid.configuration.showProgress)
            Layout.fillWidth: true
            Layout.maximumWidth: 520
            Layout.alignment: Qt.AlignHCenter
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: hud.countdown.expired
                        ? hud.tr("TARGET_REACHED")
                        : (Plasmoid.configuration.startTimestamp + " → " + Plasmoid.configuration.targetTimestamp)
                    color: hud.palette.textMuted
                    font.pixelSize: 10
                    Layout.fillWidth: true
                }
                Text {
                    text: hud.countdown.percent
                    color: hud.palette.accent
                    font.pixelSize: 10.5
                    font.bold: true
                    font.family: "monospace"
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 6
                radius: 3
                color: hud.palette.rowAlt
                clip: true

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.max(4, parent.width * hud.countdown.ratio)
                    radius: 3
                    color: hud.palette.accent
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
}
