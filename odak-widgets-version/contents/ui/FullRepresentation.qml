import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme

Item {
    id: full
    required property var hud

    Layout.minimumWidth: 520
    Layout.minimumHeight: 400
    Layout.preferredWidth: 800
    Layout.preferredHeight: 520

    focus: true

    property int activeTab: Math.max(0, Math.min(7, Number(Plasmoid.configuration.activeTab) || 0))
    readonly property string menuPos: {
        var p = String(Plasmoid.configuration.menuPosition || "top");
        if (p === "bottom" || p === "left" || p === "right") return p;
        return "top";
    }
    readonly property bool isSideMenu: menuPos === "left" || menuPos === "right"
    readonly property var tabs: [
        { key: "COUNTDOWN", idx: 0 },
        { key: "CLOCK", idx: 1 },
        { key: "STOPWATCH", idx: 2 },
        { key: "FOCUS", idx: 3 },
        { key: "CALENDAR", idx: 4 },
        { key: "NOTES", idx: 5 },
        { key: "DASHBOARD", idx: 6 },
        { key: "PROGRESS", idx: 7 }
    ]

    function selectTab(idx) {
        var clamped = Math.max(0, Math.min(7, Number(idx) || 0));
        activeTab = clamped;
        Plasmoid.configuration.activeTab = clamped;
    }

    Connections {
        target: full.hud
        function onRequestedTab(idx) {
            full.activeTab = Math.max(0, Math.min(7, Number(idx) || 0));
        }
    }

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
            if (hud.shortcutsOpen) {
                hud.shortcutsOpen = false;
                event.accepted = true;
                return;
            }
            if (hud.zenOpen) {
                hud.zenOpen = false;
                event.accepted = true;
                return;
            }
            return;
        }
        // Ignore shortcuts with Ctrl/Alt/Meta modifiers
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return;

        if (event.key >= Qt.Key_1 && event.key <= Qt.Key_8 && !hud.zenOpen && !hud.shortcutsOpen) {
            selectTab(event.key - Qt.Key_1);
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Z && !hud.shortcutsOpen) {
            hud.zenOpen = !hud.zenOpen;
            event.accepted = true;
            return;
        }
        if (event.text === "?") {
            hud.shortcutsOpen = !hud.shortcutsOpen;
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Space && (hud.zenOpen || activeTab === 3) && !hud.shortcutsOpen) {
            hud.toggleFocus();
            event.accepted = true;
            return;
        }
    }

    Component {
        id: horizTabsComp
        RowLayout {
            spacing: 4

            Repeater {
                model: full.tabs
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool selected: full.activeTab === modelData.idx

                    Layout.fillWidth: true
                    height: 34
                    radius: 8
                    color: selected ? Theme.rgba(hud.palette.accent, 0.16)
                         : tabMouseH.containsMouse ? hud.palette.buttonHover : "transparent"
                    border.width: 1
                    border.color: selected ? Theme.rgba(hud.palette.accent, 0.45) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 4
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
                        onClicked: full.selectTab(modelData.idx)
                    }
                }
            }
        }
    }

    Component {
        id: vertTabsComp
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 128
            Layout.minimumWidth: 108
            radius: 10
            color: hud.palette.subCardBg
            border.width: 1
            border.color: hud.palette.cardBorder

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 6
                spacing: 4

                Repeater {
                    model: full.tabs
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool selected: full.activeTab === modelData.idx

                        Layout.fillWidth: true
                        height: 36
                        radius: 8
                        color: selected ? Theme.rgba(hud.palette.accent, 0.16)
                             : tabMouseV.containsMouse ? hud.palette.buttonHover : "transparent"
                        border.width: 1
                        border.color: selected ? Theme.rgba(hud.palette.accent, 0.45) : "transparent"

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 10
                            anchors.rightMargin: 6
                            text: hud.tr(modelData.key)
                            color: selected ? hud.palette.accent : hud.palette.textSecondary
                            font.pixelSize: hud.fs(12)
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            id: tabMouseV
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: full.selectTab(modelData.idx)
                        }
                    }
                }

                Item { Layout.fillHeight: true }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 16
        color: hud.palette.cardBg
        border.width: 1
        border.color: hud.palette.cardBorder
        clip: true

        // Subtle time-of-day atmospheric tint overlay
        Rectangle {
            anchors.fill: parent
            radius: 16
            visible: Boolean(Plasmoid.configuration.atmosphericTint)
            color: Theme.atmosphericTintColor(hud.currentHour, hud.palette.isLight)
        }

        // Top subtle specular accent line
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 1
            color: Theme.rgba(hud.palette.accent, 0.40)
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // Header bar
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                spacing: 7

                Rectangle {
                    width: 9
                    height: 9
                    radius: 5
                    color: hud.wbActive === "work" ? hud.palette.accent
                         : hud.wbActive === "break" ? "#F5A623"
                         : Theme.rgba(hud.palette.accent, 0.55)
                }

                Text {
                    text: (Plasmoid.configuration.customTitle || "ODAK").toUpperCase()
                    color: hud.palette.textPrimary
                    font.pixelSize: hud.fs(15)
                    font.bold: true
                    font.letterSpacing: 1.6
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    text: hud.clockHours + ":" + hud.clockMinutes
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(13)
                    font.family: "monospace"
                    visible: full.activeTab !== 1
                    Layout.rightMargin: 4
                }

                // Zen quick button
                Rectangle {
                    height: 28
                    width: zenLbl.implicitWidth + 16
                    radius: 7
                    color: zenMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                    border.width: 1
                    border.color: zenMouse.containsMouse ? hud.palette.accent : hud.palette.cardBorder

                    Text {
                        id: zenLbl
                        anchors.centerIn: parent
                        text: hud.tr("ZEN")
                        color: hud.palette.accent
                        font.pixelSize: hud.fs(12)
                        font.bold: true
                        font.letterSpacing: 0.8
                    }
                    MouseArea {
                        id: zenMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hud.zenOpen = true
                    }
                }

                // Book external launcher
                Rectangle {
                    height: 28
                    width: bookLbl.implicitWidth + 16
                    radius: 7
                    color: bookMouse.containsMouse ? hud.palette.buttonHover : hud.palette.buttonBg
                    border.width: 1
                    border.color: hud.palette.cardBorder

                    Text {
                        id: bookLbl
                        anchors.centerIn: parent
                        text: hud.tr("BOOK")
                        color: hud.palette.textSecondary
                        font.pixelSize: hud.fs(12)
                        font.bold: true
                    }
                    MouseArea {
                        id: bookMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hud.openExternal(Plasmoid.configuration.bookUrl)
                    }
                }

                // Web app external launcher (for Google Auth sync, YouTube/Spotify embeds)
                Rectangle {
                    height: 28
                    width: webLbl.implicitWidth + 16
                    radius: 7
                    color: webMouse.containsMouse ? hud.palette.buttonHover : hud.palette.buttonBg
                    border.width: 1
                    border.color: hud.palette.cardBorder

                    Text {
                        id: webLbl
                        anchors.centerIn: parent
                        text: hud.tr("WEB")
                        color: hud.palette.textSecondary
                        font.pixelSize: hud.fs(12)
                        font.bold: true
                    }
                    MouseArea {
                        id: webMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hud.openExternal(Plasmoid.configuration.webAppUrl)
                    }
                }

                // Keyboard shortcuts button
                Rectangle {
                    width: 28
                    height: 28
                    radius: 7
                    color: hud.shortcutsOpen || helpMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.20) : hud.palette.buttonBg
                    border.width: 1
                    border.color: hud.shortcutsOpen ? hud.palette.accent : hud.palette.cardBorder

                    Text {
                        anchors.centerIn: parent
                        text: "?"
                        color: hud.shortcutsOpen ? hud.palette.accent : hud.palette.textSecondary
                        font.pixelSize: hud.fs(13)
                        font.bold: true
                    }

                    MouseArea {
                        id: helpMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hud.shortcutsOpen = !hud.shortcutsOpen
                    }
                }

                // Settings button
                Rectangle {
                    width: 28
                    height: 28
                    radius: 7
                    color: settingsMouse.containsMouse ? hud.palette.buttonHover : hud.palette.buttonBg
                    border.width: 1
                    border.color: hud.palette.cardBorder

                    Text {
                        anchors.centerIn: parent
                        text: "⚙"
                        color: hud.palette.textSecondary
                        font.pixelSize: hud.fs(14)
                    }

                    MouseArea {
                        id: settingsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Plasmoid.internalAction("configure").trigger()
                    }
                }
            }

            // Top tab strip
            Loader {
                Layout.fillWidth: true
                active: full.menuPos === "top"
                visible: active
                sourceComponent: horizTabsComp
            }

            // Middle body (optional left/right vertical tab strip + main active view)
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10

                Loader {
                    Layout.fillHeight: true
                    active: full.menuPos === "left"
                    visible: active
                    sourceComponent: vertTabsComp
                }

                StackLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    currentIndex: full.activeTab

                    CountdownTab { hud: full.hud }
                    ClockTab { hud: full.hud }
                    StopwatchTab { hud: full.hud }
                    FocusTab { hud: full.hud }
                    CalendarTab { hud: full.hud }
                    NotesTab { hud: full.hud }
                    DashboardTab { hud: full.hud }
                    ProgressTab { hud: full.hud }
                }

                Loader {
                    Layout.fillHeight: true
                    active: full.menuPos === "right"
                    visible: active
                    sourceComponent: vertTabsComp
                }
            }

            // Bottom tab strip
            Loader {
                Layout.fillWidth: true
                active: full.menuPos === "bottom"
                visible: active
                sourceComponent: horizTabsComp
            }

            // Quote footer bar (adjustable via Settings -> Görünüm -> Motivasyon Sözü Boyutu)
            Rectangle {
                visible: Boolean(Plasmoid.configuration.showQuoteBar)
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(46, quoteRow.implicitHeight + 18)
                radius: 10
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder

                RowLayout {
                    id: quoteRow
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    anchors.topMargin: 8
                    anchors.bottomMargin: 8
                    spacing: 14

                    Text {
                        text: "\"" + hud.currentQuote.text + "\""
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.quoteFontPx
                        font.italic: true
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "— " + hud.currentQuote.author
                        color: hud.palette.accent
                        font.pixelSize: Math.max(12, hud.quoteFontPx - 2)
                        font.bold: true
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: hud.nextQuote()
                }
            }
        }

        // Toast alert banner (Pomodoro completion & 5-minute prayer alert)
        Rectangle {
            id: toastBanner
            visible: hud.toastVisible
            z: 90
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Boolean(Plasmoid.configuration.showQuoteBar) ? 62 : 18
            height: 40
            width: Math.min(parent.width - 40, toastRow.implicitWidth + 30)
            radius: 10
            color: hud.palette.cardBg
            border.width: 1
            border.color: hud.palette.accent

            RowLayout {
                id: toastRow
                anchors.centerIn: parent
                spacing: 8

                Rectangle {
                    width: 8
                    height: 8
                    radius: 4
                    color: hud.palette.accent
                }

                Text {
                    text: hud.toastText
                    color: hud.palette.textPrimary
                    font.pixelSize: hud.fs(13)
                    font.bold: true
                    elide: Text.ElideRight
                    Layout.maximumWidth: toastBanner.parent.width - 96
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: hud.toastVisible = false
            }
        }

        // Distraction-free Zen overlay
        ZenOverlay {
            visible: hud.zenOpen
            hud: full.hud
        }

        // Keyboard shortcuts guide overlay
        ShortcutsOverlay {
            visible: hud.shortcutsOpen
            hud: full.hud
        }
    }
}
