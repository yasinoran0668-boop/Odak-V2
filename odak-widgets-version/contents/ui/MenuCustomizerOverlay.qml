import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import "../code/Theme.js" as Theme

Rectangle {
    id: overlay
    required property var hud

    anchors.fill: parent
    radius: 16
    color: Qt.rgba(0.015, 0.015, 0.022, 0.88)
    z: 96
    focus: visible

    Keys.onEscapePressed: hud.menuCustomizerOpen = false

    MouseArea {
        anchors.fill: parent
        onClicked: hud.menuCustomizerOpen = false
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(620, parent.width - 36)
        height: Math.min(480, parent.height - 36)
        radius: 14
        color: hud.palette.cardBg
        border.width: 1
        border.color: Theme.rgba(hud.palette.accent, 0.45)
        clip: true

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    text: hud.uiLang === "en"
                        ? "CUSTOMIZE MENU (" + hud.visibleMenuItems.length + "/" + hud.menuItems.length + ")"
                        : "MENÜ ÖZELLEŞTİR (" + hud.visibleMenuItems.length + "/" + hud.menuItems.length + ")"
                    color: hud.palette.accent
                    font.pixelSize: hud.fs(13)
                    font.bold: true
                    font.letterSpacing: 1.2
                    Layout.fillWidth: true
                }
                Rectangle {
                    width: 28; height: 28; radius: 7
                    color: hud.palette.buttonBg
                    border.width: 1; border.color: hud.palette.cardBorder
                    Text { anchors.centerIn: parent; text: "×"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(15) }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.menuCustomizerOpen = false }
                }
            }

            // Quick presets row
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [
                        { id: "all",    tr: "Hepsini Göster (28)", en: "Show All (28)" },
                        { id: "core8",  tr: "Ana 8 Sekme",         en: "Core 8 Tabs" },
                        { id: "study",  tr: "Çalışma Paketi",      en: "Study Pack" },
                        { id: "system", tr: "Sistem Paketi",       en: "System Pack" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        height: 28
                        width: presetLbl.implicitWidth + 16
                        radius: 7
                        color: pMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.20) : hud.palette.buttonBg
                        border.width: 1
                        border.color: pMouse.containsMouse ? hud.palette.accent : hud.palette.cardBorder
                        Text {
                            id: presetLbl
                            anchors.centerIn: parent
                            text: hud.uiLang === "en" ? modelData.en : modelData.tr
                            color: hud.palette.textPrimary
                            font.pixelSize: hud.fs(11)
                            font.bold: true
                        }
                        MouseArea {
                            id: pMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hud.applyMenuPreset(modelData.id)
                        }
                    }
                }
                Item { Layout.fillWidth: true }
            }

            Text {
                text: hud.uiLang === "en"
                    ? "Toggle items on/off, jump directly, or move forward (↑ / ⇤) and backward (↓)."
                    : "İstediğin sekme ve çıkartmayı ekle/kaldır, öne (↑ / ⇤) veya geriye (↓) al."
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(11)
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            // Scrollable menu order & toggle list
            QQC2.ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                ColumnLayout {
                    width: Math.max(200, parent.width)
                    spacing: 5

                    Repeater {
                        model: hud.menuItems
                        delegate: Rectangle {
                            id: rowRect
                            required property int index
                            required property var modelData
                            readonly property string itemId: String(modelData.id || "")
                            readonly property bool itemVis: Boolean(modelData.visible)
                            readonly property var meta: hud.menuMetaFor(itemId)
                            readonly property bool isLastVisible: itemVis && hud.visibleMenuItems.length <= 1

                            Layout.fillWidth: true
                            height: 38
                            radius: 8
                            color: itemVis ? hud.palette.rowAlt : Qt.rgba(0.5, 0.5, 0.5, 0.06)
                            border.width: 1
                            border.color: itemVis ? hud.palette.cardBorder : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 8
                                spacing: 6

                                // Position number
                                Text {
                                    text: "#" + (rowRect.index + 1)
                                    color: hud.palette.textMuted
                                    font.pixelSize: hud.fs(11)
                                    font.family: "monospace"
                                    Layout.preferredWidth: 26
                                }

                                // Visibility toggle button
                                Rectangle {
                                    height: 24
                                    width: visLbl.implicitWidth + 14
                                    radius: 6
                                    color: rowRect.itemVis ? Theme.rgba(hud.palette.accent, 0.18) : hud.palette.buttonBg
                                    border.width: 1
                                    border.color: rowRect.itemVis ? hud.palette.accent : hud.palette.cardBorder
                                    opacity: rowRect.isLastVisible ? 0.55 : 1.0
                                    Text {
                                        id: visLbl
                                        anchors.centerIn: parent
                                        text: rowRect.itemVis
                                            ? (hud.uiLang === "en" ? "✓ Visible" : "✓ Menüde")
                                            : (hud.uiLang === "en" ? "+ Add" : "+ Ekle")
                                        color: rowRect.itemVis ? hud.palette.accent : hud.palette.textMuted
                                        font.pixelSize: hud.fs(11)
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: !rowRect.isLastVisible
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: hud.setMenuItemVisible(rowRect.itemId, !rowRect.itemVis)
                                    }
                                }

                                // Title
                                Text {
                                    text: hud.menuLabelFor(rowRect.itemId)
                                    color: rowRect.itemVis ? hud.palette.textPrimary : hud.palette.textMuted
                                    font.pixelSize: hud.fs(12)
                                    font.bold: rowRect.itemVis
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                // Type badge
                                Rectangle {
                                    height: 20
                                    width: badgeTxt.implicitWidth + 10
                                    radius: 5
                                    color: Theme.rgba(hud.palette.accent, rowRect.meta && rowRect.meta.core ? 0.10 : 0.06)
                                    Text {
                                        id: badgeTxt
                                        anchors.centerIn: parent
                                        text: (rowRect.meta && rowRect.meta.core)
                                            ? (hud.uiLang === "en" ? "Tab" : "Sekme")
                                            : (hud.uiLang === "en" ? "Widget" : "Çıkartma")
                                        color: hud.palette.textMuted
                                        font.pixelSize: hud.fs(10)
                                    }
                                }

                                // Open directly
                                Rectangle {
                                    width: 26; height: 24; radius: 5
                                    color: hud.palette.buttonBg
                                    border.width: 1; border.color: hud.palette.cardBorder
                                    Text { anchors.centerIn: parent; text: "↗"; color: hud.palette.accent; font.pixelSize: hud.fs(12); font.bold: true }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            hud.openTabById(rowRect.itemId);
                                            hud.menuCustomizerOpen = false;
                                        }
                                    }
                                }

                                // Move to front
                                Rectangle {
                                    width: 26; height: 24; radius: 5
                                    color: hud.palette.buttonBg
                                    opacity: rowRect.index > 0 ? 1.0 : 0.35
                                    Text { anchors.centerIn: parent; text: "⇤"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12); font.bold: true }
                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: rowRect.index > 0
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hud.moveMenuItemToFront(rowRect.itemId)
                                    }
                                }

                                // Move forward (up)
                                Rectangle {
                                    width: 26; height: 24; radius: 5
                                    color: hud.palette.buttonBg
                                    opacity: rowRect.index > 0 ? 1.0 : 0.35
                                    Text { anchors.centerIn: parent; text: "↑"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(13); font.bold: true }
                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: rowRect.index > 0
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hud.moveMenuItem(rowRect.itemId, -1)
                                    }
                                }

                                // Move backward (down)
                                Rectangle {
                                    width: 26; height: 24; radius: 5
                                    color: hud.palette.buttonBg
                                    opacity: rowRect.index < hud.menuItems.length - 1 ? 1.0 : 0.35
                                    Text { anchors.centerIn: parent; text: "↓"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(13); font.bold: true }
                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: rowRect.index < hud.menuItems.length - 1
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hud.moveMenuItem(rowRect.itemId, 1)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
