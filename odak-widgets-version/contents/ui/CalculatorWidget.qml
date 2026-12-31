import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme

Item {
    id: calcRoot
    required property var hud

    // 0: Tuşlar (compact only), 1: Cebir & Kalkülüs, 2: Birim & Döviz, 3: Fizik Sabitleri, 4: Geçmiş, 5: Grafik
    property int subTab: 0
    property string convFromVal: "1"
    property string convFromUnit: "USD"
    property string convToUnit: "TRY"
    property string plotXmin: "-10"
    property string plotXmax: "10"

    readonly property bool isCompact: height < 245 || width < 320
    readonly property bool wideSplit: width >= 580 && height >= 280
    readonly property bool isEn: hud.uiLang === "en"
    readonly property int activeRightTab: wideSplit && subTab === 0 ? 1 : subTab

    focus: visible
    Component.onCompleted: {
        if (visible) Qt.callLater(function() { calcRoot.forceActiveFocus(); });
    }
    onVisibleChanged: {
        if (visible) Qt.callLater(function() { calcRoot.forceActiveFocus(); });
    }

    function insertTemplate(tpl, backChars) {
        var cur = exprField.text || "";
        var pos = exprField.activeFocus ? exprField.cursorPosition : cur.length;
        var next = cur.slice(0, pos) + tpl + cur.slice(pos);
        hud.setCalcExpr(next, false, false);
        exprField.forceActiveFocus();
        var targetPos = pos + tpl.length - (Number(backChars) || 0);
        Qt.callLater(function() {
            exprField.cursorPosition = Math.max(0, Math.min(exprField.text.length, targetPos));
        });
    }

    function runPresetExpr(expr) {
        hud.setCalcExpr(expr, true, true);
        calcRoot.forceActiveFocus();
    }

    function runConverter() {
        var v = String(convFromVal || "1").trim() || "1";
        var f = String(convFromUnit || "").trim();
        var t = String(convToUnit || "").trim();
        if (!f || !t) return;
        runPresetExpr(v + " " + f + " to " + t);
    }

    function handleNumpadOrKey(event) {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return false;

        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            hud.appendCalc("=");
            return true;
        }
        if (event.key === Qt.Key_Backspace) {
            hud.appendCalc("⌫");
            return true;
        }
        if (event.key === Qt.Key_Delete || event.key === Qt.Key_Escape) {
            hud.appendCalc("C");
            return true;
        }
        if (event.key >= Qt.Key_0 && event.key <= Qt.Key_9) {
            hud.appendCalc(String(event.key - Qt.Key_0));
            return true;
        }
        if (event.key === Qt.Key_Plus) { hud.appendCalc("+"); return true; }
        if (event.key === Qt.Key_Minus) { hud.appendCalc("−"); return true; }
        if (event.key === Qt.Key_Asterisk) { hud.appendCalc("×"); return true; }
        if (event.key === Qt.Key_Slash) { hud.appendCalc("÷"); return true; }
        if (event.key === Qt.Key_Period || event.key === Qt.Key_Comma) { hud.appendCalc(","); return true; }
        if (event.key === Qt.Key_ParenLeft) { hud.appendCalc("("); return true; }
        if (event.key === Qt.Key_ParenRight) { hud.appendCalc(")"); return true; }
        if (event.key === Qt.Key_Percent) { hud.appendCalc("%"); return true; }
        if (event.key === Qt.Key_AsciiCircum) { hud.appendCalc("^"); return true; }
        if (event.key === Qt.Key_Equal) {
            if (/[a-zA-ZçğıöşüÇĞİÖŞÜ]/.test(String(hud.calcExpr || ""))) {
                hud.appendCalc(" = ");
            } else {
                hud.appendCalc("=");
            }
            return true;
        }

        if (event.text && /^[a-zA-ZçğıöşüÇĞİÖŞÜ;<>=\s]$/.test(event.text)) {
            hud.appendCalc(event.text);
            exprField.forceActiveFocus();
            Qt.callLater(function() {
                exprField.cursorPosition = exprField.text.length;
            });
            return true;
        }
        return false;
    }

    Keys.onPressed: function(event) {
        if (handleNumpadOrKey(event)) {
            event.accepted = true;
        }
    }

    function angleLabel() {
        if (hud.calcAngleUnit === "radians") return "RAD";
        if (hud.calcAngleUnit === "gradians") return "GRAD";
        return isEn ? "DEG" : "DER";
    }
    function cycleAngle() {
        if (hud.calcAngleUnit === "degrees") hud.setCalcAngle("radians");
        else if (hud.calcAngleUnit === "radians") hud.setCalcAngle("gradians");
        else hud.setCalcAngle("degrees");
    }

    function approxLabel() {
        if (hud.calcApproxMode === "exact") return isEn ? "Exact" : "Tam";
        if (hud.calcApproxMode === "approximate") return isEn ? "Approx" : "Ondalık";
        if (hud.calcApproxMode === "dual") return isEn ? "Dual" : "İkili";
        return isEn ? "Auto" : "Oto";
    }
    function cycleApprox() {
        if (hud.calcApproxMode === "auto") hud.setCalcApprox("exact");
        else if (hud.calcApproxMode === "exact") hud.setCalcApprox("approximate");
        else if (hud.calcApproxMode === "approximate") hud.setCalcApprox("dual");
        else hud.setCalcApprox("auto");
    }

    function fracLabel() {
        if (hud.calcFractionMode === "exact") return "a/b";
        if (hud.calcFractionMode === "mixed") return "1+a/b";
        if (hud.calcFractionMode === "off") return isEn ? "Dec" : "Kesir:Yok";
        return isEn ? "Frac:Auto" : "Kesir:Oto";
    }
    function cycleFraction() {
        if (hud.calcFractionMode === "auto") hud.setCalcFraction("exact");
        else if (hud.calcFractionMode === "exact") hud.setCalcFraction("mixed");
        else if (hud.calcFractionMode === "mixed") hud.setCalcFraction("off");
        else hud.setCalcFraction("auto");
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        onPressed: function(mouse) {
            calcRoot.forceActiveFocus();
            mouse.accepted = false;
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: calcRoot.isCompact ? 8 : 14
        spacing: calcRoot.isCompact ? 5 : 9

        // 1. Top Title & libqalculate Mode Strip
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                width: 8; height: 8; radius: 4
                color: hud.qalcAvailable && hud.calcUseQalc ? hud.palette.accent : "#F59E0B"
            }

            Text {
                text: hud.tr("CALC")
                color: hud.palette.textPrimary
                font.pixelSize: hud.fs(calcRoot.isCompact ? 11 : 12)
                font.bold: true
                font.letterSpacing: 1.1
            }

            Rectangle {
                visible: calcRoot.width >= 430
                height: 20
                width: engTxt.implicitWidth + 12
                radius: 5
                color: Theme.rgba(hud.qalcAvailable && hud.calcUseQalc ? hud.palette.accent : "#F59E0B", 0.12)
                Text {
                    id: engTxt
                    anchors.centerIn: parent
                    text: hud.qalcAvailable && hud.calcUseQalc
                        ? ("libqalculate" + (hud.qalcVersion ? " " + hud.qalcVersion.split(" ").pop() : ""))
                        : (calcRoot.isEn ? "Local Engine" : "Yerel Motor")
                    color: hud.qalcAvailable && hud.calcUseQalc ? hud.palette.accent : "#F59E0B"
                    font.pixelSize: hud.fs(10)
                    font.bold: true
                }
            }

            Item { Layout.fillWidth: true }

            // Angle mode pill (DER / RAD / GRAD)
            Rectangle {
                height: calcRoot.isCompact ? 22 : 25
                width: angLbl.implicitWidth + 14
                radius: 6
                color: Theme.rgba(hud.palette.accent, 0.14)
                border.width: 1; border.color: Theme.rgba(hud.palette.accent, 0.35)
                Text { id: angLbl; anchors.centerIn: parent; text: calcRoot.angleLabel(); color: hud.palette.accent; font.pixelSize: hud.fs(10); font.bold: true; font.family: "monospace" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: calcRoot.cycleAngle() }
            }

            // Approx mode pill (Oto / Tam / Ondalık / İkili)
            Rectangle {
                height: calcRoot.isCompact ? 22 : 25
                width: appLbl.implicitWidth + 14
                radius: 6
                color: hud.calcApproxMode !== "auto" ? Theme.rgba(hud.palette.accent, 0.18) : hud.palette.buttonBg
                border.width: 1; border.color: hud.calcApproxMode !== "auto" ? hud.palette.accent : hud.palette.cardBorder
                Text { id: appLbl; anchors.centerIn: parent; text: calcRoot.approxLabel(); color: hud.calcApproxMode !== "auto" ? hud.palette.accent : hud.palette.textSecondary; font.pixelSize: hud.fs(10); font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: calcRoot.cycleApprox() }
            }

            // Fraction mode pill (Kesir:Oto / a/b / 1+a/b / Kesir:Yok)
            Rectangle {
                height: calcRoot.isCompact ? 22 : 25
                width: fracLblItem.implicitWidth + 14
                radius: 6
                color: (hud.calcFractionMode === "exact" || hud.calcFractionMode === "mixed") ? Theme.rgba(hud.palette.accent, 0.18) : hud.palette.buttonBg
                border.width: 1; border.color: (hud.calcFractionMode === "exact" || hud.calcFractionMode === "mixed") ? hud.palette.accent : hud.palette.cardBorder
                Text { id: fracLblItem; anchors.centerIn: parent; text: calcRoot.fracLabel(); color: (hud.calcFractionMode === "exact" || hud.calcFractionMode === "mixed") ? hud.palette.accent : hud.palette.textSecondary; font.pixelSize: hud.fs(10); font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: calcRoot.cycleFraction() }
            }

            // Currency update button
            Rectangle {
                visible: hud.qalcAvailable && calcRoot.width > 240
                height: calcRoot.isCompact ? 22 : 25
                width: rateBtnLbl.implicitWidth + 12
                radius: 6
                color: hud.palette.buttonBg
                border.width: 1; border.color: hud.palette.cardBorder
                opacity: hud.qalcRatesUpdating ? 0.55 : 1.0
                Text { id: rateBtnLbl; anchors.centerIn: parent; text: hud.qalcRatesUpdating ? "…" : (calcRoot.isEn ? "↻ FX" : "↻ Kur"); color: hud.palette.textSecondary; font.pixelSize: hud.fs(10); font.bold: true }
                MouseArea { anchors.fill: parent; enabled: !hud.qalcRatesUpdating; cursorShape: Qt.PointingHandCursor; onClicked: hud.updateCalcRates() }
            }
        }

        // 2. Display Card (Expression + Live Result + Copy + Bases)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: calcRoot.isCompact ? 58 : (hud.calcBasesData && hud.calcBasesData.ok ? 102 : 80)
            radius: 10
            color: hud.palette.rowAlt
            border.width: 1
            border.color: exprField.activeFocus ? hud.palette.accent : hud.palette.cardBorder

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 10
                anchors.topMargin: 6
                anchors.bottomMargin: 6
                spacing: 3

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    QQC2.TextField {
                        id: exprField
                        Layout.fillWidth: true
                        Layout.preferredHeight: 26
                        text: hud.calcExpr
                        placeholderText: calcRoot.isEn
                            ? "Type with Numpad, diff(x^3;x), solve(x^2-4=0;x), 100 USD to TRY..."
                            : "Numpad ile yaz, türev(x^3;x), çöz(x^2-4=0;x), 100 USD -> TL..."
                        color: hud.palette.textPrimary
                        placeholderTextColor: hud.palette.textMuted
                        font.pixelSize: hud.fs(calcRoot.isCompact ? 12 : 14)
                        font.family: "monospace"
                        leftPadding: 0
                        rightPadding: 0
                        topPadding: 0
                        bottomPadding: 0
                        background: Item {}
                        Connections {
                            target: calcRoot.hud
                            function onCalcExprChanged() {
                                if (exprField.text !== calcRoot.hud.calcExpr) {
                                    exprField.text = calcRoot.hud.calcExpr;
                                }
                            }
                        }
                        onTextEdited: hud.setCalcExpr(text, false, false)
                        Keys.onPressed: function(event) {
                            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                hud.appendCalc("=");
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Escape) {
                                hud.appendCalc("C");
                                event.accepted = true;
                            }
                        }
                    }

                    Rectangle {
                        visible: !calcRoot.isCompact && hud.calcHistory.length > 0
                        height: 24
                        width: ansTopLbl.implicitWidth + 12
                        radius: 6
                        color: Theme.rgba(hud.palette.accent, 0.14)
                        border.width: 1; border.color: Theme.rgba(hud.palette.accent, 0.30)
                        Text { id: ansTopLbl; anchors.centerIn: parent; text: "Ans"; color: hud.palette.accent; font.pixelSize: hud.fs(10); font.bold: true; font.family: "monospace" }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { hud.appendCalc("Ans"); calcRoot.forceActiveFocus(); } }
                    }

                    Rectangle {
                        width: 28; height: 24; radius: 6
                        color: hud.palette.buttonBg
                        border.width: 1; border.color: hud.palette.cardBorder
                        Text { anchors.centerIn: parent; text: "⌫"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(11) }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { hud.appendCalc("⌫"); calcRoot.forceActiveFocus(); } }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: hud.calcError
                            ? hud.calcError
                            : (hud.calcBusy ? "…" : (hud.calcResult || "0"))
                        color: hud.calcError ? "#F87171" : hud.palette.accent
                        font.pixelSize: hud.fs(calcRoot.isCompact ? 16 : (String(hud.calcResult).length > 22 ? 17 : 23))
                        font.bold: true
                        font.family: "monospace"
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (hud.calcResult && hud.calcResult !== "ERR" && hud.calcResult !== "0") {
                                    var cleanAns = String(hud.calcResult).split("≈")[0].trim();
                                    hud.setCalcExpr(cleanAns, false, false);
                                    calcRoot.forceActiveFocus();
                                }
                            }
                        }
                    }

                    Text {
                        visible: !calcRoot.isCompact && Boolean(hud.calcWarning) && !hud.calcError
                        text: String(hud.calcWarning || "")
                        color: "#F59E0B"
                        font.pixelSize: hud.fs(10)
                        elide: Text.ElideRight
                        Layout.maximumWidth: calcRoot.width * 0.28
                    }

                    Rectangle {
                        visible: Boolean(hud.calcResult && hud.calcResult !== "ERR" && hud.calcResult !== "…")
                        height: 24
                        width: copyResLbl.implicitWidth + 12
                        radius: 6
                        color: Theme.rgba(hud.palette.accent, 0.14)
                        border.width: 1
                        border.color: Theme.rgba(hud.palette.accent, 0.35)
                        Text {
                            id: copyResLbl
                            anchors.centerIn: parent
                            text: calcRoot.isEn ? "📋 Copy" : "📋 Kopyala"
                            color: hud.palette.accent
                            font.pixelSize: hud.fs(10)
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                hud.copyToClipboard(hud.calcResult);
                                calcRoot.forceActiveFocus();
                            }
                        }
                    }
                }

                // Programmer Base Conversion Strip (DEC / HEX / BIN / OCT)
                RowLayout {
                    visible: !calcRoot.isCompact && Boolean(hud.calcBasesData && hud.calcBasesData.ok)
                    Layout.fillWidth: true
                    spacing: 5
                    Repeater {
                        model: [
                            { k: "DEC", v: String((hud.calcBasesData && hud.calcBasesData.dec) || "0") },
                            { k: "HEX", v: String((hud.calcBasesData && hud.calcBasesData.hex) || "0x0") },
                            { k: "BIN", v: String((hud.calcBasesData && hud.calcBasesData.bin) || "0b0") },
                            { k: "OCT", v: String((hud.calcBasesData && hud.calcBasesData.oct) || "0o0") }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            height: 20
                            radius: 5
                            color: hud.palette.subCardBg
                            border.width: 1
                            border.color: hud.palette.cardBorder
                            Text {
                                anchors.centerIn: parent
                                width: parent.width - 8
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData.k + ": " + modelData.v
                                color: hud.palette.textSecondary
                                font.pixelSize: hud.fs(9)
                                font.family: "monospace"
                                elide: Text.ElideRight
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: hud.copyToClipboard(modelData.v)
                            }
                        }
                    }
                }
            }
        }

        // 3. Compact-mode Sub-Tab Bar (hidden in wideSplit where tabs sit inside Right Toolkit card)
        RowLayout {
            visible: !calcRoot.wideSplit
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: [
                    { idx: 0, tr: "Tuşlar",   en: "Keys" },
                    { idx: 1, tr: "Cebir",    en: "CAS" },
                    { idx: 2, tr: "Birim/Kur",en: "Units" },
                    { idx: 3, tr: "Sabitler", en: "Const" },
                    { idx: 5, tr: "Grafik",   en: "Plot" },
                    { idx: 4, tr: "Geçmiş",   en: "Hist" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool sel: calcRoot.subTab === modelData.idx
                    Layout.fillWidth: true
                    height: 24
                    radius: 6
                    color: sel ? Theme.rgba(hud.palette.accent, 0.18) : hud.palette.buttonBg
                    border.width: 1
                    border.color: sel ? hud.palette.accent : hud.palette.cardBorder
                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 4
                        horizontalAlignment: Text.AlignHCenter
                        text: calcRoot.isEn ? modelData.en : modelData.tr
                        color: sel ? hud.palette.accent : hud.palette.textSecondary
                        font.pixelSize: hud.fs(10)
                        font.bold: sel
                        elide: Text.ElideRight
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            calcRoot.subTab = modelData.idx;
                            if (modelData.idx === 5) {
                                var e = String(hud.calcExpr || "").trim() || "sin(x)";
                                hud.plotCalcExpr(e, calcRoot.plotXmin, calcRoot.plotXmax);
                            }
                            calcRoot.forceActiveFocus();
                        }
                    }
                }
            }
        }

        // 4. Main Workspace (Proportioned Two-Card Studio on Wide, Single Switched View on Compact)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            // LEFT CARD: Proportioned Keypad + Scientific Quick-Keys
            Rectangle {
                visible: calcRoot.wideSplit || calcRoot.subTab === 0
                Layout.fillWidth: !calcRoot.wideSplit
                Layout.fillHeight: true
                Layout.preferredWidth: calcRoot.wideSplit
                    ? Math.min(390, Math.max(270, Math.round(calcRoot.width * 0.37)))
                    : 100
                Layout.maximumWidth: calcRoot.wideSplit ? 410 : 9999
                radius: calcRoot.wideSplit ? 10 : 0
                color: calcRoot.wideSplit ? hud.palette.rowAlt : "transparent"
                border.width: calcRoot.wideSplit ? 1 : 0
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: calcRoot.wideSplit ? 10 : 0
                    spacing: calcRoot.wideSplit ? 7 : 4

                    // Wide-mode keypad header
                    RowLayout {
                        visible: calcRoot.wideSplit
                        Layout.fillWidth: true
                        Text {
                            text: calcRoot.isEn ? "KEYPAD & QUICK KEYS" : "TUŞ TAKIMI & HIZLI İŞLEVLER"
                            color: hud.palette.textMuted
                            font.pixelSize: hud.fs(10)
                            font.bold: true
                            font.letterSpacing: 0.8
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            height: 18
                            width: numBadgeLbl.implicitWidth + 10
                            radius: 4
                            color: Theme.rgba(hud.palette.accent, 0.12)
                            Text {
                                id: numBadgeLbl
                                anchors.centerIn: parent
                                text: "Numpad"
                                color: hud.palette.accent
                                font.pixelSize: hud.fs(9)
                                font.bold: true
                                font.family: "monospace"
                            }
                        }
                    }

                    // Scientific quick strip (2 rows when wideSplit, 1 compact row when compact)
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 6
                        columnSpacing: 4
                        rowSpacing: 4
                        Repeater {
                            model: calcRoot.wideSplit
                                ? [
                                    { l: "(", t: "(" }, { l: ")", t: ")" }, { l: "^", t: "^" }, { l: "√", t: "√(" }, { l: "π", t: "pi" }, { l: "x", t: "x" },
                                    { l: "%", t: "%" }, { l: ";", t: "; " }, { l: "=", t: " = " }, { l: "e", t: "e" }, { l: "±", t: "±" }, { l: "Ans", t: "Ans" }
                                  ]
                                : [
                                    { l: "(", t: "(" }, { l: ")", t: ")" }, { l: "^", t: "^" }, { l: "%", t: "%" }, { l: "x", t: "x" }, { l: ";", t: "; " }
                                  ]
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                height: calcRoot.wideSplit ? 29 : 23
                                radius: 6
                                color: qkMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.16) : hud.palette.buttonBg
                                border.width: 1; border.color: hud.palette.cardBorder
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.l
                                    color: hud.palette.textSecondary
                                    font.pixelSize: hud.fs(11)
                                    font.bold: true
                                    font.family: "monospace"
                                }
                                MouseArea {
                                    id: qkMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        hud.appendCalc(modelData.t);
                                        calcRoot.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    // 4x5 Tactile Numpad Grid (proportionally capped height so buttons stay crisp)
                    GridLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: !calcRoot.wideSplit
                        Layout.preferredHeight: calcRoot.wideSplit ? Math.min(290, Math.max(195, calcRoot.height * 0.44)) : 180
                        Layout.maximumHeight: calcRoot.wideSplit ? 305 : 9999
                        columns: 4
                        columnSpacing: calcRoot.wideSplit ? 6 : 4
                        rowSpacing: calcRoot.wideSplit ? 6 : 4

                        Repeater {
                            model: [
                                { t: "C",  k: "clr" }, { t: "÷", k: "op" }, { t: "×", k: "op" }, { t: "AC", k: "clr" },
                                { t: "7",  k: "num" }, { t: "8", k: "num" }, { t: "9", k: "num" }, { t: "−",  k: "op" },
                                { t: "4",  k: "num" }, { t: "5", k: "num" }, { t: "6", k: "num" }, { t: "+",  k: "op" },
                                { t: "1",  k: "num" }, { t: "2", k: "num" }, { t: "3", k: "num" }, { t: "=",  k: "eq", rs: 2 },
                                { t: "0",  k: "num", cs: 2 }, { t: ",", k: "num" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.preferredWidth: modelData.cs || 1
                                Layout.preferredHeight: modelData.rs || 1
                                Layout.minimumWidth: 0
                                Layout.minimumHeight: 20
                                Layout.columnSpan: modelData.cs || 1
                                Layout.rowSpan: modelData.rs || 1
                                radius: 8
                                color: modelData.k === "eq"
                                     ? (btnMouse.containsMouse ? Qt.lighter(hud.palette.accent, 1.08) : hud.palette.accent)
                                     : modelData.k === "clr"
                                     ? Qt.rgba(0.9, 0.25, 0.25, btnMouse.containsMouse ? 0.32 : 0.20)
                                     : modelData.k === "op"
                                     ? Theme.rgba(hud.palette.accent, btnMouse.containsMouse ? 0.24 : 0.14)
                                     : (btnMouse.containsMouse ? hud.palette.buttonHover : hud.palette.buttonBg)
                                border.width: modelData.k === "op" ? 1 : 0
                                border.color: Theme.rgba(hud.palette.accent, 0.32)

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.t
                                    color: modelData.k === "eq" ? hud.palette.onAccent
                                         : modelData.k === "op" ? hud.palette.accent
                                         : modelData.k === "clr" ? "#FCA5A5"
                                         : hud.palette.textPrimary
                                    font.pixelSize: hud.fs(calcRoot.isCompact ? 13 : 18)
                                    font.bold: true
                                    font.family: "monospace"
                                }
                                MouseArea {
                                    id: btnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        hud.appendCalc(modelData.t);
                                        calcRoot.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    // Bottom Mini History / Hint inside Left Card (fills spare vertical room cleanly on tall screens)
                    ColumnLayout {
                        visible: calcRoot.wideSplit && calcRoot.height >= 430
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 4

                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: hud.palette.cardBorder
                        }

                        Text {
                            text: calcRoot.isEn ? "RECENT" : "SON İŞLEMLER"
                            color: hud.palette.textMuted
                            font.pixelSize: hud.fs(9)
                            font.bold: true
                            font.letterSpacing: 0.7
                        }

                        Text {
                            visible: hud.calcHistory.length === 0
                            text: calcRoot.isEn
                                ? "Use physical Numpad (0–9, +-*/, Enter) or click templates on the right."
                                : "Fiziksel Numpad (0–9, +-*/, Enter) ile yazabilir veya sağdaki şablonları kullanabilirsin."
                            color: hud.palette.textMuted
                            font.pixelSize: hud.fs(10)
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }

                        Repeater {
                            model: hud.calcHistory.slice(0, 3)
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                height: 26
                                radius: 6
                                color: miniHistMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.14) : hud.palette.subCardBg
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 6
                                    Text { text: String(modelData.expr || ""); color: hud.palette.textSecondary; font.pixelSize: hud.fs(10); font.family: "monospace"; elide: Text.ElideRight; Layout.fillWidth: true }
                                    Text { text: "= " + String(modelData.result || ""); color: hud.palette.accent; font.pixelSize: hud.fs(10); font.bold: true; font.family: "monospace"; elide: Text.ElideRight; Layout.maximumWidth: parent.width * 0.48 }
                                }
                                MouseArea {
                                    id: miniHistMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: calcRoot.runPresetExpr(String(modelData.expr || ""))
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }
                    }
                }
            }

            // RIGHT CARD: Tabbed Mathematical Toolkit (CAS, Birim/Döviz, Sabitler, Geçmiş)
            Rectangle {
                id: rightPaneCard
                visible: calcRoot.wideSplit || calcRoot.subTab !== 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: calcRoot.wideSplit ? 10 : 0
                color: calcRoot.wideSplit ? hud.palette.rowAlt : "transparent"
                border.width: calcRoot.wideSplit ? 1 : 0
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: calcRoot.wideSplit ? 10 : 0
                    spacing: calcRoot.wideSplit ? 8 : 5

                    // Panel-scoped tabs (Wide mode only)
                    RowLayout {
                        visible: calcRoot.wideSplit
                        Layout.fillWidth: true
                        spacing: 5

                        Repeater {
                            model: [
                                { idx: 1, tr: "Cebir & Türev/İnt", en: "CAS & Calculus" },
                                { idx: 2, tr: "Birim & Döviz",     en: "Units & FX" },
                                { idx: 3, tr: "Fizik Sabitleri",   en: "Constants" },
                                { idx: 5, tr: "Grafik",            en: "Graph" },
                                { idx: 4, tr: "Geçmiş (" + hud.calcHistory.length + ")", en: "History (" + hud.calcHistory.length + ")" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool sel: calcRoot.activeRightTab === modelData.idx
                                Layout.fillWidth: true
                                height: 28
                                radius: 7
                                color: sel ? Theme.rgba(hud.palette.accent, 0.20) : hud.palette.buttonBg
                                border.width: 1
                                border.color: sel ? hud.palette.accent : hud.palette.cardBorder
                                Text {
                                    anchors.centerIn: parent
                                    width: parent.width - 8
                                    horizontalAlignment: Text.AlignHCenter
                                    text: calcRoot.isEn ? modelData.en : modelData.tr
                                    color: sel ? hud.palette.accent : hud.palette.textSecondary
                                    font.pixelSize: hud.fs(11)
                                    font.bold: sel
                                    elide: Text.ElideRight
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        calcRoot.subTab = modelData.idx;
                                        if (modelData.idx === 5) {
                                            var e = String(hud.calcExpr || "").trim() || "sin(x)";
                                            hud.plotCalcExpr(e, calcRoot.plotXmin, calcRoot.plotXmax);
                                        }
                                        calcRoot.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        // TAB 1: Symbolic Calculus, Algebra, Functions & Quick Examples
                        QQC2.ScrollView {
                            anchors.fill: parent
                            visible: calcRoot.activeRightTab === 1
                            clip: true
                            contentWidth: availableWidth
                            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                            ColumnLayout {
                                width: Math.max(120, parent.width)
                                spacing: calcRoot.wideSplit ? 10 : 6

                                Text {
                                    text: calcRoot.isEn ? "SYMBOLIC ALGEBRA & CALCULUS" : "SEMBOLİK CEBİR & KALKÜLÜS"
                                    color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true; font.letterSpacing: 0.7
                                }

                                // Structured 3x3 (or 2xN) action cards with syntax hint
                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: calcRoot.wideSplit && rightPaneCard.width >= 470 ? 3 : 2
                                    columnSpacing: 6
                                    rowSpacing: 6

                                    Repeater {
                                        model: [
                                            { l: calcRoot.isEn ? "d/dx Derivative" : "d/dx Türev",      hint: "türev(f; x)",       tpl: "türev(; x)",      back: 3 },
                                            { l: calcRoot.isEn ? "∫ Definite Int." : "∫ Belirli İnt.",  hint: "integral(f; a; b)", tpl: "integral(; 0; 1)", back: 6 },
                                            { l: calcRoot.isEn ? "∫ Indefinite"    : "∫ Belirsiz İnt.", hint: "integral(f; x)",    tpl: "integral(; x)",    back: 3 },
                                            { l: calcRoot.isEn ? "Solve Equation"  : "Denklem Çöz",     hint: "çöz(f = 0; x)",     tpl: "çöz( = 0; x)",     back: 7 },
                                            { l: calcRoot.isEn ? "Factor"          : "Çarpanlara Ayır", hint: "çarpan(ifade)",     tpl: "çarpan()",         back: 1 },
                                            { l: calcRoot.isEn ? "Simplify"        : "Sadeleştir",      hint: "sadeleştir(ifade)", tpl: "sadeleştir()",     back: 1 },
                                            { l: "Limit",                                               hint: "limit(f; x; 0)",    tpl: "limit(; x; 0)",    back: 6 },
                                            { l: calcRoot.isEn ? "Expand"          : "Genişlet",        hint: "genişlet(ifade)",   tpl: "genişlet()",       back: 1 },
                                            { l: calcRoot.isEn ? "GCD / LCM"       : "EBOB / EKOK",     hint: "ebob(a; b)",        tpl: "ebob(; )",         back: 3 }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: calcRoot.wideSplit ? 48 : 38
                                            radius: 8
                                            color: casCardMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.22) : Theme.rgba(hud.palette.accent, 0.11)
                                            border.width: 1
                                            border.color: casCardMouse.containsMouse ? hud.palette.accent : Theme.rgba(hud.palette.accent, 0.30)

                                            ColumnLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 9
                                                anchors.rightMargin: 9
                                                anchors.topMargin: 5
                                                anchors.bottomMargin: 5
                                                spacing: 1
                                                Text {
                                                    text: modelData.l
                                                    color: hud.palette.accent
                                                    font.pixelSize: hud.fs(calcRoot.wideSplit ? 12 : 11)
                                                    font.bold: true
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }
                                                Text {
                                                    visible: calcRoot.wideSplit
                                                    text: modelData.hint
                                                    color: hud.palette.textMuted
                                                    font.pixelSize: hud.fs(10)
                                                    font.family: "monospace"
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }
                                            }
                                            MouseArea {
                                                id: casCardMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: calcRoot.insertTemplate(modelData.tpl, modelData.back)
                                            }
                                        }
                                    }
                                }

                                Text {
                                    text: calcRoot.isEn ? "SCIENTIFIC FUNCTIONS & VARIABLES" : "BİLİMSEL FONKSİYONLAR & DEĞİŞKENLER"
                                    color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true; font.letterSpacing: 0.7
                                }

                                Flow {
                                    Layout.fillWidth: true
                                    spacing: 5
                                    Repeater {
                                        model: [
                                            { l: "sin", tpl: "sin()", back: 1 },
                                            { l: "cos", tpl: "cos()", back: 1 },
                                            { l: "tan", tpl: "tan()", back: 1 },
                                            { l: "cot", tpl: "cot()", back: 1 },
                                            { l: "asin", tpl: "asin()", back: 1 },
                                            { l: "acos", tpl: "acos()", back: 1 },
                                            { l: "atan", tpl: "atan()", back: 1 },
                                            { l: "√", tpl: "√()", back: 1 },
                                            { l: "∛", tpl: "cbrt()", back: 1 },
                                            { l: "x²", tpl: "^2", back: 0 },
                                            { l: "xʸ", tpl: "^", back: 0 },
                                            { l: "ln", tpl: "ln()", back: 1 },
                                            { l: "log₁₀", tpl: "log10()", back: 1 },
                                            { l: "log₂", tpl: "log2()", back: 1 },
                                            { l: "eˣ", tpl: "e^(", back: 0 },
                                            { l: "n!", tpl: "!", back: 0 },
                                            { l: "|x|", tpl: "abs()", back: 1 },
                                            { l: "ekok", tpl: "ekok(; )", back: 3 },
                                            { l: "π", tpl: "pi", back: 0 },
                                            { l: "e", tpl: "e", back: 0 },
                                            { l: "i", tpl: "i", back: 0 },
                                            { l: "x", tpl: "x", back: 0 },
                                            { l: "y", tpl: "y", back: 0 },
                                            { l: "=", tpl: " = ", back: 0 },
                                            { l: ";", tpl: "; ", back: 0 }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            height: calcRoot.wideSplit ? 30 : 26
                                            width: Math.max(40, fnLbl.implicitWidth + 14)
                                            radius: 6
                                            color: fnMouse.containsMouse ? hud.palette.buttonHover : hud.palette.buttonBg
                                            border.width: 1; border.color: hud.palette.cardBorder
                                            Text { id: fnLbl; anchors.centerIn: parent; text: modelData.l; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true; font.family: "monospace" }
                                            MouseArea {
                                                id: fnMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: calcRoot.insertTemplate(modelData.tpl, modelData.back)
                                            }
                                        }
                                    }
                                }

                                // Quick Click-to-Try Examples (makes right pane immediately actionable and eliminates empty space)
                                ColumnLayout {
                                    visible: calcRoot.wideSplit
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Text {
                                        text: calcRoot.isEn ? "ONE-CLICK EXAMPLES" : "TEK TIKLA ÖRNEK HESAPLAMALAR"
                                        color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true; font.letterSpacing: 0.7
                                    }

                                    Flow {
                                        Layout.fillWidth: true
                                        spacing: 5
                                        Repeater {
                                            model: [
                                                "türev(x^3 + sin(x); x)",
                                                "integral(x^2; 0; 3)",
                                                "çöz(x^2 - 5x + 6 = 0; x)",
                                                "çarpan(x^2 - 9)",
                                                "sadeleştir((x^2 - 1)/(x - 1))",
                                                "limit(sin(x)/x; x; 0)",
                                                "ebob(48; 180)",
                                                "1/3 + 1/4"
                                            ]
                                            delegate: Rectangle {
                                                required property string modelData
                                                height: 28
                                                width: exLbl.implicitWidth + 16
                                                radius: 6
                                                color: exMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.16) : hud.palette.subCardBg
                                                border.width: 1
                                                border.color: exMouse.containsMouse ? hud.palette.accent : hud.palette.cardBorder
                                                Text { id: exLbl; anchors.centerIn: parent; text: modelData; color: hud.palette.textSecondary; font.pixelSize: hud.fs(11); font.family: "monospace" }
                                                MouseArea {
                                                    id: exMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: calcRoot.runPresetExpr(modelData)
                                                }
                                            }
                                        }
                                    }
                                }

                                Text {
                                    visible: !hud.qalcAvailable
                                    text: calcRoot.isEn
                                        ? "Tip: Install 'libqalculate' for symbolic calculus, equations, and unit conversion."
                                        : "İpucu: Sembolik türev/integral, denklem çözme ve birimler için sistemde 'libqalculate' (qalc) paketi kurulu olmalıdır."
                                    color: "#F59E0B"
                                    font.pixelSize: hud.fs(10)
                                    wrapMode: Text.WordWrap
                                    Layout.fillWidth: true
                                }
                            }
                        }

                        // TAB 2: Units & Currency Converter
                        QQC2.ScrollView {
                            anchors.fill: parent
                            visible: calcRoot.activeRightTab === 2
                            clip: true
                            contentWidth: availableWidth
                            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                            ColumnLayout {
                                width: Math.max(120, parent.width)
                                spacing: 8

                                Text {
                                    text: calcRoot.isEn ? "QUICK UNIT & CURRENCY CONVERTER" : "HIZLI BİRİM & DÖVİZ ÇEVİRİCİ"
                                    color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true; font.letterSpacing: 0.7
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 5
                                    QQC2.TextField {
                                        Layout.preferredWidth: 66
                                        height: 32
                                        text: calcRoot.convFromVal
                                        font.pixelSize: hud.fs(12)
                                        font.family: "monospace"
                                        color: hud.palette.textPrimary
                                        background: Rectangle { radius: 6; color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.cardBorder }
                                        onTextEdited: calcRoot.convFromVal = text
                                        onAccepted: calcRoot.runConverter()
                                    }
                                    QQC2.TextField {
                                        Layout.fillWidth: true
                                        height: 32
                                        text: calcRoot.convFromUnit
                                        placeholderText: "USD / km / °C"
                                        font.pixelSize: hud.fs(12)
                                        color: hud.palette.textPrimary
                                        background: Rectangle { radius: 6; color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.cardBorder }
                                        onTextEdited: calcRoot.convFromUnit = text
                                        onAccepted: calcRoot.runConverter()
                                    }
                                    Rectangle {
                                        width: 30; height: 32; radius: 6
                                        color: hud.palette.buttonBg
                                        border.width: 1; border.color: hud.palette.cardBorder
                                        Text { anchors.centerIn: parent; text: "⇄"; color: hud.palette.accent; font.pixelSize: hud.fs(14); font.bold: true }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                var tmp = calcRoot.convFromUnit;
                                                calcRoot.convFromUnit = calcRoot.convToUnit;
                                                calcRoot.convToUnit = tmp;
                                                calcRoot.runConverter();
                                            }
                                        }
                                    }
                                    QQC2.TextField {
                                        Layout.fillWidth: true
                                        height: 32
                                        text: calcRoot.convToUnit
                                        placeholderText: "TRY / mil / °F"
                                        font.pixelSize: hud.fs(12)
                                        color: hud.palette.textPrimary
                                        background: Rectangle { radius: 6; color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.cardBorder }
                                        onTextEdited: calcRoot.convToUnit = text
                                        onAccepted: calcRoot.runConverter()
                                    }
                                    Rectangle {
                                        height: 32; width: convGoLbl.implicitWidth + 18; radius: 6; color: hud.palette.accent
                                        Text { id: convGoLbl; anchors.centerIn: parent; text: calcRoot.isEn ? "Convert" : "Çevir"; color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: calcRoot.runConverter() }
                                    }
                                }

                                Text {
                                    text: calcRoot.isEn ? "CURRENCY & CRYPTO" : "DÖVİZ & KRİPTO ŞABLONLARI"
                                    color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true; font.letterSpacing: 0.7
                                }

                                Flow {
                                    Layout.fillWidth: true
                                    spacing: 5
                                    Repeater {
                                        model: [
                                            { l: "100 USD → TL", e: "100 USD -> TL" },
                                            { l: "100 EUR → TL", e: "100 EUR -> TL" },
                                            { l: "100 GBP → TL", e: "100 GBP -> TL" },
                                            { l: "1000 TL → USD", e: "1000 TL -> USD" },
                                            { l: "1000 TL → EUR", e: "1000 TL -> EUR" },
                                            { l: "1 BTC → USD", e: "1 BTC -> USD" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            height: 28
                                            width: fxChipLbl.implicitWidth + 14
                                            radius: 6
                                            color: fxM.containsMouse ? Theme.rgba(hud.palette.accent, 0.16) : hud.palette.buttonBg
                                            border.width: 1; border.color: fxM.containsMouse ? hud.palette.accent : hud.palette.cardBorder
                                            Text { id: fxChipLbl; anchors.centerIn: parent; text: modelData.l; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                            MouseArea { id: fxM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: calcRoot.runPresetExpr(modelData.e) }
                                        }
                                    }
                                }

                                Text {
                                    text: calcRoot.isEn ? "PHYSICAL, SPEED, TEMP & DATA UNITS" : "UZUNLUK, HIZ, SICAKLIK & VERİ BİRİMLERİ"
                                    color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true; font.letterSpacing: 0.7
                                }

                                Flow {
                                    Layout.fillWidth: true
                                    spacing: 5
                                    Repeater {
                                        model: [
                                            { l: "10 km → mil", e: "10 km -> mile" },
                                            { l: "120 km/sa → m/sn", e: "120 km/h -> m/s" },
                                            { l: "25 °C → °F", e: "25 °C -> °F" },
                                            { l: "100 °C → K", e: "100 °C -> K" },
                                            { l: "10 kg → lb", e: "10 kg -> lb" },
                                            { l: "100 GB → GiB", e: "100 GB -> GiB" },
                                            { l: "100 Mbps → MB/s", e: "100 Mbps -> MB/s" },
                                            { l: "500 kcal → kJ", e: "500 kcal -> kJ" },
                                            { l: "2 atm → kPa", e: "2 atm -> kPa" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            height: 28
                                            width: uChipLbl.implicitWidth + 14
                                            radius: 6
                                            color: uM.containsMouse ? Theme.rgba(hud.palette.accent, 0.16) : hud.palette.buttonBg
                                            border.width: 1; border.color: uM.containsMouse ? hud.palette.accent : hud.palette.cardBorder
                                            Text { id: uChipLbl; anchors.centerIn: parent; text: modelData.l; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                            MouseArea { id: uM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: calcRoot.runPresetExpr(modelData.e) }
                                        }
                                    }
                                }
                            }
                        }

                        // TAB 3: CODATA Physics & Math Constants
                        QQC2.ScrollView {
                            anchors.fill: parent
                            visible: calcRoot.activeRightTab === 3
                            clip: true
                            contentWidth: availableWidth
                            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                            ColumnLayout {
                                width: Math.max(120, parent.width)
                                spacing: 6

                                Text {
                                    text: calcRoot.isEn ? "PHYSICAL & MATH CONSTANTS (CODATA)" : "FİZİK & MATEMATİK SABİTLERİ (CODATA)"
                                    color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true; font.letterSpacing: 0.7
                                }

                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: calcRoot.wideSplit && rightPaneCard.width >= 510 ? 2 : 1
                                    columnSpacing: 6
                                    rowSpacing: 5

                                    Repeater {
                                        model: [
                                            { sym: "c",                 tr: "Işık hızı (vakum)",         en: "Speed of light",       val: "299 792 458 m/s" },
                                            { sym: "G",                 tr: "Evrensel kütleçekim",       en: "Gravitation const.",   val: "6.674×10⁻¹¹" },
                                            { sym: "planck",            tr: "Planck sabiti (h)",         en: "Planck constant",      val: "6.626×10⁻³⁴ J·s" },
                                            { sym: "elementary_charge", tr: "Temel yük (e⁻)",            en: "Elementary charge",    val: "1.602×10⁻¹⁹ C" },
                                            { sym: "avogadro",          tr: "Avogadro sayısı (Nₐ)",      en: "Avogadro const.",      val: "6.022×10²³ mol⁻¹" },
                                            { sym: "gas_constant",      tr: "İdeal gaz sabiti (R)",      en: "Molar gas const.",     val: "8.314 J/(mol·K)" },
                                            { sym: "boltzmann",         tr: "Boltzmann sabiti (k_B)",    en: "Boltzmann const.",     val: "1.381×10⁻²³ J/K" },
                                            { sym: "gn",                tr: "Yerçekimi ivmesi (g₀)",     en: "Standard gravity",     val: "9.80665 m/s²" },
                                            { sym: "m_e",               tr: "Elektron kütlesi",          en: "Electron mass",        val: "9.109×10⁻³¹ kg" },
                                            { sym: "m_p",               tr: "Proton kütlesi",            en: "Proton mass",          val: "1.673×10⁻²⁷ kg" },
                                            { sym: "epsilon_0",         tr: "Boşluk geçirgenliği (ε₀)",  en: "Vacuum permittivity",  val: "8.854×10⁻¹² F/m" },
                                            { sym: "mu_0",              tr: "Manyetik geçirgenlik (μ₀)", en: "Vacuum permeability",  val: "1.257×10⁻⁶ N/A²" },
                                            { sym: "atm",               tr: "Standart atmosfer",         en: "Std. atmosphere",      val: "101 325 Pa" },
                                            { sym: "golden",            tr: "Altın oran (φ)",            en: "Golden ratio",         val: "1.6180339887" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 34
                                            radius: 7
                                            color: cMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.16) : hud.palette.subCardBg
                                            border.width: 1; border.color: cMouse.containsMouse ? hud.palette.accent : hud.palette.cardBorder
                                            RowLayout {
                                                anchors.fill: parent; anchors.leftMargin: 9; anchors.rightMargin: 9; spacing: 6
                                                Text { text: modelData.sym; color: hud.palette.accent; font.pixelSize: hud.fs(11); font.bold: true; font.family: "monospace" }
                                                Text { text: calcRoot.isEn ? modelData.en : modelData.tr; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); elide: Text.ElideRight; Layout.fillWidth: true }
                                                Text { text: modelData.val; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.family: "monospace" }
                                            }
                                            MouseArea {
                                                id: cMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: calcRoot.insertTemplate(modelData.sym, 0)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // TAB 4: Calculation History
                        ColumnLayout {
                            anchors.fill: parent
                            visible: calcRoot.activeRightTab === 4
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: calcRoot.isEn ? "CALCULATION HISTORY" : "İŞLEM GEÇMİŞİ"
                                    color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true; font.letterSpacing: 0.7; Layout.fillWidth: true
                                }
                                Rectangle {
                                    visible: hud.calcHistory.length > 0
                                    height: 22; width: clrHistLbl.implicitWidth + 12; radius: 5
                                    color: Qt.rgba(0.95, 0.3, 0.3, 0.14)
                                    Text { id: clrHistLbl; anchors.centerIn: parent; text: calcRoot.isEn ? "Clear" : "Temizle"; color: "#F87171"; font.pixelSize: hud.fs(10); font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.calcHistory = [] }
                                }
                            }

                            Text {
                                visible: hud.calcHistory.length === 0
                                text: calcRoot.isEn ? "No saved calculations yet. Press Enter or '=' to save." : "Henüz kaydedilmiş işlem yok. Kaydetmek için Enter veya '=' tuşuna bas."
                                color: hud.palette.textMuted
                                font.pixelSize: hud.fs(11)
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }

                            ListView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 5
                                model: hud.calcHistory
                                delegate: Rectangle {
                                    required property var modelData
                                    width: ListView.view.width
                                    height: 38
                                    radius: 7
                                    color: hMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.16) : hud.palette.subCardBg
                                    border.width: 1; border.color: hMouse.containsMouse ? hud.palette.accent : hud.palette.cardBorder
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 8
                                        Text { text: String(modelData.expr || ""); color: hud.palette.textSecondary; font.pixelSize: hud.fs(11); font.family: "monospace"; elide: Text.ElideRight; Layout.fillWidth: true }
                                        Text { text: "= " + String(modelData.result || ""); color: hud.palette.accent; font.pixelSize: hud.fs(12); font.bold: true; font.family: "monospace"; elide: Text.ElideRight; Layout.maximumWidth: parent.width * 0.55 }
                                    }
                                    MouseArea {
                                        id: hMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: calcRoot.runPresetExpr(String(modelData.expr || ""))
                                    }
                                }
                            }
                        }

                        // TAB 5: Function Graph Plotter (Canvas + qalc)
                        ColumnLayout {
                            anchors.fill: parent
                            visible: calcRoot.activeRightTab === 5
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5

                                Text {
                                    text: "x:"
                                    color: hud.palette.textMuted
                                    font.pixelSize: hud.fs(11)
                                    font.bold: true
                                }
                                QQC2.TextField {
                                    Layout.preferredWidth: 52
                                    height: 26
                                    text: calcRoot.plotXmin
                                    color: hud.palette.textPrimary
                                    font.pixelSize: hud.fs(11)
                                    font.family: "monospace"
                                    background: Rectangle { radius: 6; color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.cardBorder }
                                    onTextEdited: calcRoot.plotXmin = text
                                    onAccepted: hud.plotCalcExpr(hud.calcExpr || "sin(x)", calcRoot.plotXmin, calcRoot.plotXmax)
                                }
                                Text {
                                    text: ".."
                                    color: hud.palette.textMuted
                                    font.pixelSize: hud.fs(11)
                                }
                                QQC2.TextField {
                                    Layout.preferredWidth: 52
                                    height: 26
                                    text: calcRoot.plotXmax
                                    color: hud.palette.textPrimary
                                    font.pixelSize: hud.fs(11)
                                    font.family: "monospace"
                                    background: Rectangle { radius: 6; color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.cardBorder }
                                    onTextEdited: calcRoot.plotXmax = text
                                    onAccepted: hud.plotCalcExpr(hud.calcExpr || "sin(x)", calcRoot.plotXmin, calcRoot.plotXmax)
                                }

                                Rectangle {
                                    height: 26
                                    width: plotGoLbl.implicitWidth + 16
                                    radius: 6
                                    color: hud.palette.accent
                                    Text {
                                        id: plotGoLbl
                                        anchors.centerIn: parent
                                        text: hud.calcPlotBusy ? "…" : (calcRoot.isEn ? "Plot f(x)" : "📈 Çiz")
                                        color: hud.palette.onAccent
                                        font.pixelSize: hud.fs(11)
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            var e = String(hud.calcExpr || "").trim() || "sin(x)";
                                            if (!String(hud.calcExpr || "").trim()) hud.setCalcExpr(e, false, false);
                                            hud.plotCalcExpr(e, calcRoot.plotXmin, calcRoot.plotXmax);
                                        }
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Repeater {
                                    model: ["sin(x)", "x^2 - 4", "türev(x^3 - 3x; x)"]
                                    delegate: Rectangle {
                                        required property string modelData
                                        height: 24
                                        width: pExLbl.implicitWidth + 10
                                        radius: 5
                                        color: hud.palette.buttonBg
                                        border.width: 1
                                        border.color: hud.palette.cardBorder
                                        Text { id: pExLbl; anchors.centerIn: parent; text: modelData; color: hud.palette.textSecondary; font.pixelSize: hud.fs(10); font.family: "monospace" }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                hud.setCalcExpr(modelData, true, false);
                                                hud.plotCalcExpr(modelData, calcRoot.plotXmin, calcRoot.plotXmax);
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 8
                                color: hud.palette.subCardBg
                                border.width: 1
                                border.color: hud.palette.cardBorder
                                clip: true

                                Canvas {
                                    id: plotCanvas
                                    anchors.fill: parent
                                    anchors.margins: 8

                                    Connections {
                                        target: calcRoot.hud
                                        function onCalcPlotDataChanged() { plotCanvas.requestPaint(); }
                                    }
                                    onVisibleChanged: if (visible) requestPaint()

                                    onPaint: {
                                        var ctx = getContext("2d");
                                        ctx.reset();
                                        var w = width;
                                        var h = height;
                                        if (w < 20 || h < 20) return;

                                        var d = hud.calcPlotData;
                                        var xmin = (d && d.xmin !== undefined) ? Number(d.xmin) : -10;
                                        var xmax = (d && d.xmax !== undefined) ? Number(d.xmax) : 10;
                                        var ymin = (d && d.ymin !== undefined) ? Number(d.ymin) : -5;
                                        var ymax = (d && d.ymax !== undefined) ? Number(d.ymax) : 5;
                                        if (xmax <= xmin) xmax = xmin + 1;
                                        if (ymax <= ymin) { ymin -= 1; ymax += 1; }
                                        var padY = (ymax - ymin) * 0.1;
                                        ymin -= padY;
                                        ymax += padY;

                                        function mapX(vx) { return ((vx - xmin) / (xmax - xmin)) * w; }
                                        function mapY(vy) { return h - ((vy - ymin) / (ymax - ymin)) * h; }

                                        // Grid
                                        ctx.strokeStyle = String(hud.palette.cardBorder);
                                        ctx.lineWidth = 0.6;
                                        for (var g = 1; g < 4; g++) {
                                            var gx = (w * g) / 4;
                                            var gy = (h * g) / 4;
                                            ctx.beginPath(); ctx.moveTo(gx, 0); ctx.lineTo(gx, h); ctx.stroke();
                                            ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(w, gy); ctx.stroke();
                                        }

                                        // Axes (x=0, y=0)
                                        ctx.strokeStyle = String(hud.palette.textMuted);
                                        ctx.lineWidth = 1.1;
                                        if (ymin <= 0 && ymax >= 0) {
                                            var y0 = mapY(0);
                                            ctx.beginPath(); ctx.moveTo(0, y0); ctx.lineTo(w, y0); ctx.stroke();
                                        }
                                        if (xmin <= 0 && xmax >= 0) {
                                            var x0 = mapX(0);
                                            ctx.beginPath(); ctx.moveTo(x0, 0); ctx.lineTo(x0, h); ctx.stroke();
                                        }

                                        // Curve
                                        if (d && d.ok && d.points && d.points.length > 1) {
                                            ctx.strokeStyle = String(hud.palette.accent);
                                            ctx.lineWidth = 2.4;
                                            ctx.beginPath();
                                            var started = false;
                                            for (var i = 0; i < d.points.length; i++) {
                                                var pt = d.points[i];
                                                if (!pt || pt.y === null || pt.y === undefined || isNaN(pt.y)) {
                                                    started = false;
                                                    continue;
                                                }
                                                var px = mapX(Number(pt.x));
                                                var py = mapY(Number(pt.y));
                                                if (!started) {
                                                    ctx.moveTo(px, py);
                                                    started = true;
                                                } else {
                                                    ctx.lineTo(px, py);
                                                }
                                            }
                                            ctx.stroke();
                                        }
                                    }
                                }

                                Text {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.margins: 8
                                    visible: Boolean(hud.calcPlotData && hud.calcPlotData.ok)
                                    text: "f(x) = " + String((hud.calcPlotData && hud.calcPlotData.expr) || "") + "   [" + Number((hud.calcPlotData && hud.calcPlotData.ymin) || 0).toFixed(2) + " .. " + Number((hud.calcPlotData && hud.calcPlotData.ymax) || 0).toFixed(2) + "]"
                                    color: hud.palette.textMuted
                                    font.pixelSize: hud.fs(10)
                                    font.family: "monospace"
                                }

                                Text {
                                    anchors.centerIn: parent
                                    width: parent.width - 24
                                    horizontalAlignment: Text.AlignHCenter
                                    wrapMode: Text.WordWrap
                                    visible: !hud.calcPlotData || !hud.calcPlotData.ok
                                    text: (hud.calcPlotData && hud.calcPlotData.error)
                                        ? String(hud.calcPlotData.error)
                                        : (calcRoot.isEn ? "Enter an expression in x (e.g. sin(x)) and click Plot." : "Grafiği görmek için x içeren bir ifade yazıp Çiz'e basın.")
                                    color: hud.palette.textMuted
                                    font.pixelSize: hud.fs(11)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
