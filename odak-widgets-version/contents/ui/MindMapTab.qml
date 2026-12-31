import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme

Item {
    id: mmRoot
    required property var hud

    property string selectedId: ""
    property string statusFilter: "all"
    property bool renaming: false

    readonly property bool isCompact: height < 310 || width < 440
    readonly property bool isEn: hud.uiLang === "en"

    function statusColor(st) {
        if (st === "mastered") return "#10B981";
        if (st === "review") return "#F59E0B";
        if (st === "weak") return "#EF4444";
        return hud.palette.accent;
    }

    function statusLabel(st) {
        if (st === "mastered") return isEn ? "Mastered" : "Öğrenildi";
        if (st === "review") return isEn ? "Review" : "Tekrar";
        if (st === "weak") return isEn ? "Hard" : "Zor";
        return isEn ? "Learning" : "Çalışılıyor";
    }

    readonly property var flatTree: {
        var nodes = hud.mindMapList || [];
        var byParent = {};
        var i;
        for (i = 0; i < nodes.length; i++) {
            var n = nodes[i];
            if (!n) continue;
            var pid = String(n.parentId || "");
            if (!byParent[pid]) byParent[pid] = [];
            byParent[pid].push(n);
        }
        var out = [];
        function walk(pidKey, depth) {
            var children = byParent[pidKey] || [];
            for (var c = 0; c < children.length; c++) {
                var item = children[c];
                var kidList = byParent[String(item.id)] || [];
                var matchesFilter = (statusFilter === "all" || String(item.status || "learning") === statusFilter);
                if (matchesFilter) {
                    out.push({
                        node: item,
                        depth: depth,
                        childCount: kidList.length,
                        collapsed: Boolean(item.collapsed)
                    });
                }
                if (!item.collapsed) {
                    walk(String(item.id), depth + 1);
                }
            }
        }
        walk("", 0);
        // Include any orphans if root deleted/filtered
        if (out.length === 0 && nodes.length > 0 && statusFilter !== "all") {
            for (i = 0; i < nodes.length; i++) {
                if (String(nodes[i].status || "learning") === statusFilter) {
                    out.push({ node: nodes[i], depth: 0, childCount: 0, collapsed: false });
                }
            }
        }
        return out;
    }

    readonly property var selectedNode: {
        var nodes = hud.mindMapList || [];
        for (var i = 0; i < nodes.length; i++) {
            if (String(nodes[i].id) === selectedId) return nodes[i];
        }
        return nodes.length > 0 ? nodes[0] : null;
    }

    function selectFirstIfNeeded() {
        var nodes = hud.mindMapList || [];
        if (!selectedId && nodes.length > 0) selectedId = String(nodes[0].id || "");
    }
    Component.onCompleted: selectFirstIfNeeded()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: mmRoot.isCompact ? 10 : 12
        spacing: 8

        // Header + Status Filter Chips
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: hud.tr("MINDMAP")
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(12)
                font.bold: true
                font.letterSpacing: 1
            }

            Item { Layout.fillWidth: true }

            Repeater {
                model: [
                    { id: "all",      tr: "Tümü",      en: "All" },
                    { id: "learning", tr: "Çalışılıyor", en: "Study" },
                    { id: "mastered", tr: "Öğrenildi", en: "Done" },
                    { id: "review",   tr: "Tekrar",    en: "Review" },
                    { id: "weak",     tr: "Zor",       en: "Hard" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool act: mmRoot.statusFilter === modelData.id
                    height: 22
                    width: fLbl.implicitWidth + 12
                    radius: 5
                    color: act ? Theme.rgba(hud.palette.accent, 0.18) : hud.palette.buttonBg
                    border.width: 1
                    border.color: act ? hud.palette.accent : hud.palette.cardBorder
                    Text {
                        id: fLbl
                        anchors.centerIn: parent
                        text: mmRoot.isEn ? modelData.en : modelData.tr
                        color: act ? hud.palette.accent : hud.palette.textSecondary
                        font.pixelSize: hud.fs(10)
                        font.bold: act
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mmRoot.statusFilter = modelData.id }
                }
            }
        }

        // Quick Add Child / Branch bar
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            QQC2.TextField {
                id: branchInput
                Layout.fillWidth: true
                height: 30
                placeholderText: mmRoot.selectedNode
                    ? ((mmRoot.isEn ? "Add sub-topic under: " : "Alt dal ekle (") + mmRoot.selectedNode.title + ")...")
                    : (mmRoot.isEn ? "New root topic..." : "Yeni ana konu...")
                color: hud.palette.textPrimary
                font.pixelSize: hud.fs(12)
                background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                onAccepted: {
                    var pid = mmRoot.selectedNode ? mmRoot.selectedNode.id : "";
                    var nid = hud.addMindMapNode(pid, text, "learning");
                    if (nid) {
                        text = "";
                        mmRoot.selectedId = nid;
                    }
                }
            }

            Rectangle {
                height: 30
                width: addSubLbl.implicitWidth + 16
                radius: 6
                color: hud.palette.accent
                Text { id: addSubLbl; anchors.centerIn: parent; text: mmRoot.isEn ? "+ Branch" : "+ Dal Ekle"; color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        var pid = mmRoot.selectedNode ? mmRoot.selectedNode.id : "";
                        var nid = hud.addMindMapNode(pid, branchInput.text, "learning");
                        if (nid) {
                            branchInput.text = "";
                            mmRoot.selectedId = nid;
                        }
                    }
                }
            }
        }

        // Visual Freeplane-style Tree View
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 4
            model: mmRoot.flatTree

            delegate: Item {
                id: rowWrap
                required property var modelData
                readonly property var node: modelData.node
                readonly property int depth: modelData.depth
                readonly property int childCount: modelData.childCount
                readonly property bool isSel: mmRoot.selectedNode && String(mmRoot.selectedNode.id) === String(node.id)
                readonly property color stCol: mmRoot.statusColor(node.status)

                width: ListView.view.width
                height: 36

                // Tree connector lines
                Repeater {
                    model: rowWrap.depth
                    delegate: Rectangle {
                        required property int index
                        x: index * 20 + 10
                        width: 1
                        height: parent.height + 4
                        y: -2
                        color: Theme.rgba(hud.palette.textMuted, 0.25)
                    }
                }
                Rectangle {
                    visible: rowWrap.depth > 0
                    x: (rowWrap.depth - 1) * 20 + 10
                    y: parent.height / 2
                    width: 10
                    height: 1
                    color: Theme.rgba(hud.palette.textMuted, 0.35)
                }

                Rectangle {
                    x: rowWrap.depth * 20
                    width: Math.max(120, parent.width - x)
                    height: 34
                    anchors.verticalCenter: parent.verticalCenter
                    radius: 8
                    color: rowWrap.isSel ? Theme.rgba(rowWrap.stCol, 0.20) : hud.palette.rowAlt
                    border.width: rowWrap.isSel ? 1.5 : 1
                    border.color: rowWrap.isSel ? rowWrap.stCol : Theme.rgba(rowWrap.stCol, 0.38)

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            mmRoot.selectedId = String(rowWrap.node.id);
                            mmRoot.renaming = false;
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 6

                        // Collapse / Expand bubble
                        Rectangle {
                            visible: rowWrap.childCount > 0
                            width: 20; height: 20; radius: 5
                            color: Theme.rgba(rowWrap.stCol, 0.16)
                            Text {
                                anchors.centerIn: parent
                                text: rowWrap.node.collapsed ? ("+" + rowWrap.childCount) : "▾"
                                color: rowWrap.stCol
                                font.pixelSize: hud.fs(10)
                                font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(m) {
                                    m.accepted = true;
                                    hud.toggleMindMapCollapse(rowWrap.node.id);
                                }
                            }
                        }

                        // Status dot
                        Rectangle {
                            width: 8; height: 8; radius: 4
                            color: rowWrap.stCol
                        }

                        Text {
                            text: String(rowWrap.node.title || "")
                            color: hud.palette.textPrimary
                            font.pixelSize: hud.fs(rowWrap.depth === 0 ? 13 : 12)
                            font.bold: rowWrap.depth === 0 || rowWrap.isSel
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            height: 18; width: stTagLbl.implicitWidth + 10; radius: 4
                            color: Theme.rgba(rowWrap.stCol, 0.15)
                            Text {
                                id: stTagLbl
                                anchors.centerIn: parent
                                text: mmRoot.statusLabel(rowWrap.node.status)
                                color: rowWrap.stCol
                                font.pixelSize: hud.fs(9)
                                font.bold: true
                            }
                        }
                    }
                }
            }
        }

        // Selected Node Inspector & Integration Bar
        Rectangle {
            visible: mmRoot.selectedNode !== null
            Layout.fillWidth: true
            Layout.preferredHeight: inspFlow.implicitHeight + 12
            radius: 8
            color: hud.palette.rowAlt
            border.width: 1
            border.color: hud.palette.cardBorder

            Flow {
                id: inspFlow
                anchors.fill: parent
                anchors.margins: 6
                spacing: 5

                QQC2.TextField {
                    id: renameInput
                    visible: mmRoot.renaming
                    width: 150; height: 24
                    text: mmRoot.selectedNode ? String(mmRoot.selectedNode.title || "") : ""
                    color: hud.palette.textPrimary; font.pixelSize: hud.fs(11)
                    background: Rectangle { radius: 5; color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.accent }
                    onAccepted: {
                        if (mmRoot.selectedNode && text.trim()) hud.updateMindMapNode(mmRoot.selectedNode.id, { title: text.trim() });
                        mmRoot.renaming = false;
                    }
                }

                Repeater {
                    model: [
                        { id: "learning", tr: "Çalışılıyor", en: "Study",  c: hud.palette.accent },
                        { id: "mastered", tr: "Öğrenildi",   en: "Done",   c: "#10B981" },
                        { id: "review",   tr: "Tekrar",      en: "Review", c: "#F59E0B" },
                        { id: "weak",     tr: "Zor",         en: "Hard",   c: "#EF4444" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool curSt: mmRoot.selectedNode && String(mmRoot.selectedNode.status || "learning") === modelData.id
                        height: 24; width: sbLbl.implicitWidth + 10; radius: 5
                        color: curSt ? Theme.rgba(modelData.c, 0.25) : hud.palette.buttonBg
                        border.width: 1; border.color: curSt ? modelData.c : hud.palette.cardBorder
                        Text { id: sbLbl; anchors.centerIn: parent; text: mmRoot.isEn ? modelData.en : modelData.tr; color: curSt ? modelData.c : hud.palette.textSecondary; font.pixelSize: hud.fs(10); font.bold: curSt }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (mmRoot.selectedNode) hud.updateMindMapNode(mmRoot.selectedNode.id, { status: modelData.id }) }
                    }
                }

                Rectangle {
                    height: 24; width: renLbl.implicitWidth + 10; radius: 5; color: hud.palette.buttonBg
                    border.width: 1; border.color: hud.palette.cardBorder
                    Text { id: renLbl; anchors.centerIn: parent; text: "✎"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11) }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            mmRoot.renaming = !mmRoot.renaming;
                            if (mmRoot.renaming && mmRoot.selectedNode) {
                                renameInput.text = String(mmRoot.selectedNode.title || "");
                                renameInput.forceActiveFocus();
                            }
                        }
                    }
                }

                Rectangle {
                    height: 24; width: noteLnkLbl.implicitWidth + 12; radius: 5
                    color: Theme.rgba(hud.palette.accent, 0.16)
                    border.width: 1; border.color: Theme.rgba(hud.palette.accent, 0.35)
                    Text { id: noteLnkLbl; anchors.centerIn: parent; text: mmRoot.isEn ? "📝 Note" : "📝 Nota Git"; color: hud.palette.accent; font.pixelSize: hud.fs(10); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (mmRoot.selectedNode) hud.linkMindMapNodeToNote(mmRoot.selectedNode) }
                }

                Rectangle {
                    height: 24; width: topLnkLbl.implicitWidth + 12; radius: 5
                    color: Theme.rgba(hud.palette.accent, 0.16)
                    border.width: 1; border.color: Theme.rgba(hud.palette.accent, 0.35)
                    Text { id: topLnkLbl; anchors.centerIn: parent; text: mmRoot.isEn ? "↻ Review" : "↻ Tekrara Ekle"; color: hud.palette.accent; font.pixelSize: hud.fs(10); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (mmRoot.selectedNode) hud.sendMindMapNodeToTopics(mmRoot.selectedNode) }
                }

                Rectangle {
                    visible: mmRoot.selectedNode && String(mmRoot.selectedNode.parentId || "") !== ""
                    height: 24; width: 24; radius: 5; color: Qt.rgba(0.95, 0.3, 0.3, 0.18)
                    Text { anchors.centerIn: parent; text: "×"; color: "#F87171"; font.pixelSize: hud.fs(13); font.bold: true }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (mmRoot.selectedNode) {
                                var delId = mmRoot.selectedNode.id;
                                mmRoot.selectedId = "";
                                hud.deleteMindMapNode(delId);
                                mmRoot.selectFirstIfNeeded();
                            }
                        }
                    }
                }
            }
        }
    }
}
