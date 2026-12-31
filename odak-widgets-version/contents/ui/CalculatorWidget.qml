import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme

Item {
    id: calcRoot
    required property var hud

    // 0: Tuşlar (Numpad), 1: Cebir & Kalkülüs, 2: Birim & Döviz, 3: Fizik Sabitleri, 4: Geçmiş
    property int subTab: 0
    property string convFromVal: "1"
    property string convFromUnit: "USD"
    property string convToUnit: "TRY"

    readonly property bool isCompact: height < 235
    readonly property bool wideSplit: width >= 540 && height >= 260
    readonly property bool isEn: hud.uiLang === "en"

    focus: visible
    Component.onCompleted: {
        if (visible) Qt.callLater(function() { calcRoot.forceActiveFocus(); });
    }
    onVisibleChanged: {
        if (visible) {
            Qt.callLater(function() { calcRoot.forceActiveFocus(); });
        }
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
        anchors.margins: calcRoot.isCompact ? 8 : 12
        spacing: calcRoot.isCompact ? 5 : 7

        // Top Title & libqalculate Mode Strip
        RowLayout {
            Layout.fillWidth: true
            spacing: 5

            Rectangle {
                width: 7; height: 7; radius: 4
                color: hud.qalcAvailable && hud.calcUseQalc ? hud.palette.accent : "#F59E0B"
            }

            Text {
                text: hud.tr("CALC")
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(11)
                font.bold: true
                font.letterSpacing: 1
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            // Angle mode pill (DER / RAD / GRAD)
            Rectangle {
                height: 22
                width: angLbl.implicitWidth + 12
                radius: 5
                color: Theme.rgba(hud.palette.accent, 0.14)
                border.width: 1; border.color: Theme.rgba(hud.palette.accent, 0.35)
                Text { id: angLbl; anchors.centerIn: parent; text: calcRoot.angleLabel(); color: hud.palette.accent; font.pixelSize: hud.fs(10); font.bold: true; font.family: "monospace" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: calcRoot.cycleAngle() }
            }

            // Approx mode pill (Oto / Tam / Ondalık / İkili)
            Rectangle {
                height: 22
                width: appLbl.implicitWidth + 12
                radius: 5
                color: hud.calcApproxMode !== "auto" ? Theme.rgba(hud.palette.accent, 0.18) : hud.palette.buttonBg
                border.width: 1; border.color: hud.calcApproxMode !== "auto" ? hud.palette.accent : hud.palette.cardBorder
                Text { id: appLbl; anchors.centerIn: parent; text: calcRoot.approxLabel(); color: hud.calcApproxMode !== "auto" ? hud.palette.accent : hud.palette.textSecondary; font.pixelSize: hud.fs(10); font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: calcRoot.cycleApprox() }
            }

            // Fraction mode pill (Kesir:Oto / a/b / 1+a/b / Kapalı)
            Rectangle {
                height: 22
                width: fracLblItem.implicitWidth + 12
                radius: 5
                color: (hud.calcFractionMode === "exact" || hud.calcFractionMode === "mixed") ? Theme.rgba(hud.palette.accent, 0.18) : hud.palette.buttonBg
                border.width: 1; border.color: (hud.calcFractionMode === "exact" || hud.calcFractionMode === "mixed") ? hud.palette.accent : hud.palette.cardBorder
                Text { id: fracLblItem; anchors.centerIn: parent; text: calcRoot.fracLabel(); color: (hud.calcFractionMode === "exact" || hud.calcFractionMode === "mixed") ? hud.palette.accent : hud.palette.textSecondary; font.pixelSize: hud.fs(10); font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: calcRoot.cycleFraction() }
            }

            // Currency update button
            Rectangle {
                visible: hud.qalcAvailable && width > 0
                height: 22
                width: calcRoot.width > 240 ? (rateBtnLbl.implicitWidth + 10) : 0
                radius: 5
                color: hud.palette.buttonBg
                border.width: 1; border.color: hud.palette.cardBorder
                opacity: hud.qalcRatesUpdating ? 0.55 : 1.0
                Text { id: rateBtnLbl; anchors.centerIn: parent; text: hud.qalcRatesUpdating ? "…" : (calcRoot.isEn ? "↻ FX" : "↻ Kur"); color: hud.palette.textSecondary; font.pixelSize: hud.fs(10); font.bold: true }
                MouseArea { anchors.fill: parent; enabled: !hud.qalcRatesUpdating; cursorShape: Qt.PointingHandCursor; onClicked: hud.updateCalcRates() }
            }
        }

        // Editable Expression + Result Display Box
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: calcRoot.isCompact ? 56 : 70
            radius: 9
            color: hud.palette.rowAlt
            border.width: 1
            border.color: exprField.activeFocus ? hud.palette.accent : hud.palette.cardBorder

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 8
                anchors.topMargin: 4
                anchors.bottomMargin: 4
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    QQC2.TextField {
                        id: exprField
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        text: hud.calcExpr
                        placeholderText: calcRoot.isEn
                            ? "Type with Numpad, diff(x^3;x), solve(x^2-4=0;x), 100 USD to TRY..."
                            : "Numpad ile yaz, türev(x^3;x), çöz(x^2-4=0;x), 100 USD -> TL..."
                        color: hud.palette.textPrimary
                        placeholderTextColor: hud.palette.textMuted
                        font.pixelSize: hud.fs(12)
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
                        width: 24; height: 22; radius: 5
                        color: hud.palette.buttonBg
                        Text { anchors.centerIn: parent; text: "⌫"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(11) }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { hud.appendCalc("⌫"); calcRoot.forceActiveFocus(); } }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: hud.calcError
                            ? hud.calcError
                            : (hud.calcBusy ? "…" : (hud.calcResult || "0"))
                        color: hud.calcError ? "#F87171" : hud.palette.accent
                        font.pixelSize: hud.fs(calcRoot.isCompact ? 15 : (String(hud.calcResult).length > 18 ? 16 : 20))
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

                    Rectangle {
                        visible: !calcRoot.isCompact && hud.calcHistory.length > 0
                        height: 20
                        width: ansLbl.implicitWidth + 10
                        radius: 4
                        color: Theme.rgba(hud.palette.accent, 0.14)
                        Text { id: ansLbl; anchors.centerIn: parent; text: "Ans"; color: hud.palette.accent; font.pixelSize: hud.fs(10); font.bold: true; font.family: "monospace" }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { hud.appendCalc("Ans"); calcRoot.forceActiveFocus(); } }
                    }
                }
            }
        }

        // Sub-tab selector (when compact/narrow, includes Tuşlar tab 0; when wideSplit, Keypad is pinned left and right pane tabs are 1..4)
        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: calcRoot.wideSplit
                    ? [
                        { idx: 1, tr: "Cebir & Türev/İnt", en: "CAS & Calculus" },
                        { idx: 2, tr: "Birim & Döviz",     en: "Units & FX" },
                        { idx: 3, tr: "Sabitler",          en: "Constants" },
                        { idx: 4, tr: "Geçmiş (" + hud.calcHistory.length + ")", en: "History (" + hud.calcHistory.length + ")" }
                    ]
                    : [
                        { idx: 0, tr: "Tuşlar",   en: "Keys" },
                        { idx: 1, tr: "Cebir",    en: "CAS" },
                        { idx: 2, tr: "Birim/Kur",en: "Units" },
                        { idx: 3, tr: "Sabitler", en: "Const" },
                        { idx: 4, tr: "Geçmiş",   en: "Hist" }
                    ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property int effTab: calcRoot.wideSplit && calcRoot.subTab === 0 ? 1 : calcRoot.subTab
                    readonly property bool sel: effTab === modelData.idx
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
                            calcRoot.forceActiveFocus();
                        }
                    }
                }
            }
        }

        // Main Calculator Body (Side-by-side when wideSplit, or single switched pane)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            // LEFT (or active subTab === 0): Classic + Scientific Numpad Keypad
            ColumnLayout {
                visible: calcRoot.wideSplit || calcRoot.subTab === 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: calcRoot.wideSplit ? 46 : 100
                spacing: 4

                // Parentheses & power mini strip
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Repeater {
                        model: ["(", ")", "^", "%", "x", ";"]
                        delegate: Rectangle {
                            required property string modelData
                            Layout.fillWidth: true
                            height: 24
                            radius: 5
                            color: hud.palette.buttonBg
                            border.width: 1; border.color: hud.palette.cardBorder
                            Text { anchors.centerIn: parent; text: modelData; color: hud.palette.textSecondary; font.pixelSize: hud.fs(12); font.bold: true; font.family: "monospace" }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { hud.appendCalc(modelData); calcRoot.forceActiveFocus(); } }
                        }
                    }
                }

                // 4x5 Numpad Grid
                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 4
                    columnSpacing: 4
                    rowSpacing: 4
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
                            radius: 6
                            color: modelData.k === "eq" ? hud.palette.accent
                                 : modelData.k === "clr" ? Qt.rgba(0.9, 0.25, 0.25, 0.22)
                                 : modelData.k === "op" ? Theme.rgba(hud.palette.accent, 0.14)
                                 : hud.palette.buttonBg
                            border.width: modelData.k === "op" ? 1 : 0
                            border.color: Theme.rgba(hud.palette.accent, 0.30)
                            Text {
                                anchors.centerIn: parent
                                text: modelData.t
                                color: modelData.k === "eq" ? hud.palette.onAccent
                                     : modelData.k === "op" ? hud.palette.accent
                                     : hud.palette.textPrimary
                                font.pixelSize: hud.fs(calcRoot.isCompact ? 13 : 16)
                                font.bold: true
                                font.family: "monospace"
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    hud.appendCalc(modelData.t);
                                    calcRoot.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }

            // RIGHT (or active subTab 1..4): CAS / Units / Constants / History Panel
            Item {
                visible: calcRoot.wideSplit || calcRoot.subTab !== 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: calcRoot.wideSplit ? 54 : 100

                readonly property int panelTab: calcRoot.wideSplit && calcRoot.subTab === 0 ? 1 : calcRoot.subTab

                // TAB 1: Symbolic Calculus, Algebra, Trig & Templates
                QQC2.ScrollView {
                    anchors.fill: parent
                    visible: parent.panelTab === 1
                    clip: true
                    contentWidth: availableWidth
                    QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                    ColumnLayout {
                        width: Math.max(120, parent.width)
                        spacing: 6

                        Text {
                            text: calcRoot.isEn ? "SYMBOLIC & CALCULUS" : "SEMBOLİK CEBİR & KALKÜLÜS"
                            color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 5
                            Repeater {
                                model: [
                                    { l: calcRoot.isEn ? "d/dx Diff" : "d/dx Türev",      tpl: "türev(; x)",      back: 3 },
                                    { l: calcRoot.isEn ? "∫ Definite" : "∫ Belirli İnt.",tpl: "integral(; 0; 1)", back: 6 },
                                    { l: calcRoot.isEn ? "∫ Indef."   : "∫ Belirsiz",    tpl: "integral(; x)",    back: 3 },
                                    { l: calcRoot.isEn ? "Solve =0"   : "Denklem Çöz",   tpl: "çöz( = 0; x)",     back: 7 },
                                    { l: calcRoot.isEn ? "Factor"     : "Çarpanlara",    tpl: "çarpan()",         back: 1 },
                                    { l: calcRoot.isEn ? "Simplify"   : "Sadeleştir",    tpl: "sadeleştir()",     back: 1 },
                                    { l: "Limit",                                         tpl: "limit(; x; 0)",    back: 6 },
                                    { l: calcRoot.isEn ? "GCD"        : "EBOB",          tpl: "ebob(; )",         back: 3 },
                                    { l: calcRoot.isEn ? "LCM"        : "EKOK",          tpl: "ekok(; )",         back: 3 }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    height: 28
                                    width: casLbl.implicitWidth + 14
                                    radius: 6
                                    color: Theme.rgba(hud.palette.accent, 0.14)
                                    border.width: 1; border.color: Theme.rgba(hud.palette.accent, 0.35)
                                    Text { id: casLbl; anchors.centerIn: parent; text: modelData.l; color: hud.palette.accent; font.pixelSize: hud.fs(11); font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: calcRoot.insertTemplate(modelData.tpl, modelData.back) }
                                }
                            }
                        }

                        Text {
                            text: calcRoot.isEn ? "FUNCTIONS & SYMBOLS" : "FONKSİYONLAR & SEMBOLLER"
                            color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 4
                            Repeater {
                                model: [
                                    { l: "sin", tpl: "sin()", back: 1 },
                                    { l: "cos", tpl: "cos()", back: 1 },
                                    { l: "tan", tpl: "tan()", back: 1 },
                                    { l: "asin", tpl: "asin()", back: 1 },
                                    { l: "√", tpl: "√()", back: 1 },
                                    { l: "x²", tpl: "^2", back: 0 },
                                    { l: "xʸ", tpl: "^", back: 0 },
                                    { l: "ln", tpl: "ln()", back: 1 },
                                    { l: "log₁₀", tpl: "log10()", back: 1 },
                                    { l: "n!", tpl: "!", back: 0 },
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
                                    height: 26
                                    width: Math.max(32, fnLbl.implicitWidth + 12)
                                    radius: 5
                                    color: hud.palette.buttonBg
                                    border.width: 1; border.color: hud.palette.cardBorder
                                    Text { id: fnLbl; anchors.centerIn: parent; text: modelData.l; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true; font.family: "monospace" }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: calcRoot.insertTemplate(modelData.tpl, modelData.back) }
                                }
                            }
                        }

                        Text {
                            visible: !hud.qalcAvailable
                            text: calcRoot.isEn
                                ? "Tip: Install 'libqalculate' for symbolic calculus & units."
                                : "İpucu: Sembolik türev/integral ve birimler için sistemde 'libqalculate' (qalc) kurulu olmalıdır."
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
                    visible: parent.panelTab === 2
                    clip: true
                    contentWidth: availableWidth
                    QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                    ColumnLayout {
                        width: Math.max(120, parent.width)
                        spacing: 6

                        Text {
                            text: calcRoot.isEn ? "QUICK CONVERTER" : "HIZLI BİRİM & DÖVİZ ÇEVİRİCİ"
                            color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            QQC2.TextField {
                                Layout.preferredWidth: 58
                                height: 28
                                text: calcRoot.convFromVal
                                font.pixelSize: hud.fs(12)
                                font.family: "monospace"
                                color: hud.palette.textPrimary
                                background: Rectangle { radius: 5; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                                onTextEdited: calcRoot.convFromVal = text
                                onAccepted: calcRoot.runConverter()
                            }
                            QQC2.TextField {
                                Layout.fillWidth: true
                                height: 28
                                text: calcRoot.convFromUnit
                                placeholderText: "USD / km / °C"
                                font.pixelSize: hud.fs(11)
                                color: hud.palette.textPrimary
                                background: Rectangle { radius: 5; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                                onTextEdited: calcRoot.convFromUnit = text
                                onAccepted: calcRoot.runConverter()
                            }
                            Text {
                                text: "⇄"
                                color: hud.palette.accent
                                font.pixelSize: hud.fs(14)
                                font.bold: true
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
                                height: 28
                                text: calcRoot.convToUnit
                                placeholderText: "TRY / mil / °F"
                                font.pixelSize: hud.fs(11)
                                color: hud.palette.textPrimary
                                background: Rectangle { radius: 5; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                                onTextEdited: calcRoot.convToUnit = text
                                onAccepted: calcRoot.runConverter()
                            }
                            Rectangle {
                                height: 28; width: convGoLbl.implicitWidth + 12; radius: 5; color: hud.palette.accent
                                Text { id: convGoLbl; anchors.centerIn: parent; text: calcRoot.isEn ? "Go" : "Çevir"; color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: calcRoot.runConverter() }
                            }
                        }

                        Text {
                            text: calcRoot.isEn ? "CURRENCY & UNITS PRESETS" : "HAZIR DÖVİZ & BİRİM ŞABLONLARI"
                            color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 4
                            Repeater {
                                model: [
                                    { l: "100 USD → TL", e: "100 USD -> TL" },
                                    { l: "100 EUR → TL", e: "100 EUR -> TL" },
                                    { l: "100 GBP → TL", e: "100 GBP -> TL" },
                                    { l: "1000 TL → USD", e: "1000 TL -> USD" },
                                    { l: "1 BTC → USD", e: "1 BTC -> USD" },
                                    { l: "10 km → mil", e: "10 km -> mile" },
                                    { l: "120 km/sa → m/sn", e: "120 km/h -> m/s" },
                                    { l: "25 °C → °F", e: "25 °C -> °F" },
                                    { l: "10 kg → lb", e: "10 kg -> lb" },
                                    { l: "100 GB → GiB", e: "100 GB -> GiB" },
                                    { l: "100 Mbps → MB/s", e: "100 Mbps -> MB/s" },
                                    { l: "500 kcal → kJ", e: "500 kcal -> kJ" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    height: 26
                                    width: uChipLbl.implicitWidth + 12
                                    radius: 5
                                    color: hud.palette.buttonBg
                                    border.width: 1; border.color: hud.palette.cardBorder
                                    Text { id: uChipLbl; anchors.centerIn: parent; text: modelData.l; color: hud.palette.textPrimary; font.pixelSize: hud.fs(10); font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: calcRoot.runPresetExpr(modelData.e) }
                                }
                            }
                        }
                    }
                }

                // TAB 3: CODATA Physics & Math Constants
                QQC2.ScrollView {
                    anchors.fill: parent
                    visible: parent.panelTab === 3
                    clip: true
                    contentWidth: availableWidth
                    QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                    ColumnLayout {
                        width: Math.max(120, parent.width)
                        spacing: 4

                        Text {
                            text: calcRoot.isEn ? "PHYSICAL & MATH CONSTANTS (CODATA)" : "FİZİK & MATEMATİK SABİTLERİ (CODATA)"
                            color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true
                        }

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
                                height: 28
                                radius: 6
                                color: cMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.14) : hud.palette.rowAlt
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 6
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

                // TAB 4: Calculation History
                ColumnLayout {
                    anchors.fill: parent
                    visible: parent.panelTab === 4
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: calcRoot.isEn ? "CALCULATION HISTORY" : "İŞLEM GEÇMİŞİ"
                            color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true; Layout.fillWidth: true
                        }
                        Text {
                            visible: hud.calcHistory.length > 0
                            text: calcRoot.isEn ? "Clear" : "Temizle"
                            color: "#F87171"; font.pixelSize: hud.fs(10); font.bold: true
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.calcHistory = [] }
                        }
                    }

                    Text {
                        visible: hud.calcHistory.length === 0
                        text: calcRoot.isEn ? "No saved calculations yet. Press Enter or '=' to save." : "Henüz işlem yok. Kaydetmek için Enter veya '=' tuşuna bas."
                        color: hud.palette.textMuted
                        font.pixelSize: hud.fs(11)
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 4
                        model: hud.calcHistory
                        delegate: Rectangle {
                            required property var modelData
                            width: ListView.view.width
                            height: 36
                            radius: 6
                            color: hMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.14) : hud.palette.rowAlt
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 6
                                Text { text: String(modelData.expr || ""); color: hud.palette.textSecondary; font.pixelSize: hud.fs(11); font.family: "monospace"; elide: Text.ElideRight; Layout.fillWidth: true }
                                Text { text: "= " + String(modelData.result || ""); color: hud.palette.accent; font.pixelSize: hud.fs(11); font.bold: true; font.family: "monospace"; elide: Text.ElideRight; Layout.maximumWidth: parent.width * 0.55 }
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
            }
        }
    }
}
