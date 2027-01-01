import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: calc

    property string themeId: "sumi-ink"
    property var tokens: null
    property color accentColor: "#dc2626"
    property color fgOnAccent: "#ffffff"
    property color surfaceBg: "#050507"
    property color tonalBg: "#0c0c10"
    property color fgPrimary: "#f4f1ea"
    property color fgMuted: "#7d7973"

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: tokens ? tokens.radiusCard : (isSumi ? 4 : 10)
    readonly property int keyRadius: tokens ? tokens.radiusControl : (isSumi ? 3 : 6)
    readonly property color windowBg: tokens ? tokens.surfaceWindow : "#FF07070A"
    readonly property color keyHover: "#18FFFFFF"
    readonly property color dangerColor: tokens ? tokens.danger : "#dc2626"

    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrainsMono Nerd Font"

    property bool open: false
    property bool hexMode: false
    property string expr: ""
    property string result: "0"
    property bool justEvaluated: false
    property bool copiedFlash: false
    property var history: []
    property int histIdx: -1

    readonly property var sciRow: [
        { lbl: "±",  act: "neg" },
        { lbl: "√",  act: "sqrt(" },
        { lbl: "x²", act: "^2" },
        { lbl: "xʸ", act: "^" },
        { lbl: "π",  act: "pi" }
    ]

    readonly property var hexRow: [
        { lbl: "A", act: "A" },
        { lbl: "B", act: "B" },
        { lbl: "C", act: "C" },
        { lbl: "D", act: "D" },
        { lbl: "E", act: "E" },
        { lbl: "F", act: "F" }
    ]

    readonly property var keypad: [
        { lbl: "C",  act: "clear",  kind: "fn" },
        { lbl: "⌫",  act: "bksp",   kind: "fn" },
        { lbl: "%",  act: "%",      kind: "op" },
        { lbl: "÷",  act: "/",      kind: "op" },
        { lbl: "7",  act: "7",      kind: "num" },
        { lbl: "8",  act: "8",      kind: "num" },
        { lbl: "9",  act: "9",      kind: "num" },
        { lbl: "×",  act: "*",      kind: "op" },
        { lbl: "4",  act: "4",      kind: "num" },
        { lbl: "5",  act: "5",      kind: "num" },
        { lbl: "6",  act: "6",      kind: "num" },
        { lbl: "−",  act: "-",      kind: "op" },
        { lbl: "1",  act: "1",      kind: "num" },
        { lbl: "2",  act: "2",      kind: "num" },
        { lbl: "3",  act: "3",      kind: "num" },
        { lbl: "+",  act: "+",      kind: "op" },
        { lbl: "( )",act: "paren",  kind: "fn" },
        { lbl: "0",  act: "0",      kind: "num" },
        { lbl: ".",  act: ".",      kind: "num" },
        { lbl: "=",  act: "eval",   kind: "eq" }
    ]

    readonly property string intBaseLine: {
        var n = Number(calc.result);
        if (isNaN(n) || !isFinite(n) || Math.floor(n) !== n || Math.abs(n) > 4294967295 || n === 0)
            return "";
        var u = (n < 0) ? (n >>> 0) : n;
        var hex = "0x" + u.toString(16).toUpperCase();
        var bin = u <= 65535 ? ("  ·  0b" + u.toString(2)) : "";
        return hex + bin;
    }

    function toggle() {
        calc.open = !calc.open;
    }

    function close() {
        calc.open = false;
    }

    // Safe recursive-descent math evaluator
    function evalMath(raw) {
        var s = String(raw || "").replace(/×/g, "*").replace(/÷/g, "/").replace(/−/g, "-").replace(/π/g, "pi").trim();
        if (s === "") return { ok: true, value: 0 };
        var pos = 0;

        function skipWs() { while (pos < s.length && s[pos] <= " ") pos++; }

        function parseExpr() {
            var left = parseTerm();
            while (true) {
                skipWs();
                if (pos < s.length && (s[pos] === "+" || s[pos] === "-")) {
                    var op = s[pos++];
                    var right = parseTerm();
                    left = (op === "+") ? (left + right) : (left - right);
                } else break;
            }
            return left;
        }

        function parseTerm() {
            var left = parsePow();
            while (true) {
                skipWs();
                if (pos < s.length && (s[pos] === "*" || s[pos] === "/" || s[pos] === "%")) {
                    var op = s[pos++];
                    var right = parsePow();
                    if (op === "*") left = left * right;
                    else if (op === "/") {
                        if (right === 0) throw new Error("div0");
                        left = left / right;
                    } else {
                        if (right === 0) throw new Error("div0");
                        left = left % right;
                    }
                } else break;
            }
            return left;
        }

        function parsePow() {
            var base = parseUnary();
            skipWs();
            if (pos < s.length && s[pos] === "^") {
                pos++;
                var exp = parsePow();
                return Math.pow(base, exp);
            }
            return base;
        }

        function parseUnary() {
            skipWs();
            if (pos < s.length && s[pos] === "+") { pos++; return parseUnary(); }
            if (pos < s.length && s[pos] === "-") { pos++; return -parseUnary(); }
            return parsePrimary();
        }

        function parsePrimary() {
            skipWs();
            if (pos >= s.length) throw new Error("eof");

            if (s[pos] === "(") {
                pos++;
                var val = parseExpr();
                skipWs();
                if (pos < s.length && s[pos] === ")") pos++;
                return val;
            }

            // Identifier: constants & functions
            if (/[a-zA-Z]/.test(s[pos])) {
                var start = pos;
                while (pos < s.length && /[a-zA-Z0-9]/.test(s[pos])) pos++;
                var id = s.slice(start, pos).toLowerCase();
                if (id === "pi") return Math.PI;
                if (id === "e") return Math.E;
                skipWs();
                if (pos < s.length && s[pos] === "(") {
                    pos++;
                    var arg = parseExpr();
                    skipWs();
                    if (pos < s.length && s[pos] === ")") pos++;
                    if (id === "sqrt") return Math.sqrt(arg);
                    if (id === "abs") return Math.abs(arg);
                    if (id === "sin") return Math.sin(arg);
                    if (id === "cos") return Math.cos(arg);
                    if (id === "tan") return Math.tan(arg);
                    if (id === "ln") return Math.log(arg);
                    if (id === "log") return Math.log(arg) / Math.LN10;
                    if (id === "floor") return Math.floor(arg);
                    if (id === "ceil") return Math.ceil(arg);
                    if (id === "round") return Math.round(arg);
                }
                throw new Error("id");
            }

            // Bitwise / binary literal (0b...)
            if (s.slice(pos, pos + 2).toLowerCase() === "0b") {
                pos += 2;
                var bs = pos;
                while (pos < s.length && (s[pos] === "0" || s[pos] === "1")) pos++;
                if (pos === bs) throw new Error("bin");
                return parseInt(s.slice(bs, pos), 2);
            }

            // Hex literal (0x...)
            if (s.slice(pos, pos + 2).toLowerCase() === "0x") {
                pos += 2;
                var hs = pos;
                while (pos < s.length && /[0-9a-fA-F]/.test(s[pos])) pos++;
                if (pos === hs) throw new Error("hex");
                return parseInt(s.slice(hs, pos), 16);
            }

            // Decimal literal
            var ns = pos;
            var dot = false;
            while (pos < s.length && ((s[pos] >= "0" && s[pos] <= "9") || (!dot && s[pos] === "."))) {
                if (s[pos] === ".") dot = true;
                pos++;
            }
            if (pos === ns) throw new Error("num");
            return parseFloat(s.slice(ns, pos));
        }

        try {
            var v = parseExpr();
            skipWs();
            if (pos < s.length || isNaN(v) || !isFinite(v)) return { ok: false, value: 0 };
            return { ok: true, value: v };
        } catch (e) {
            return { ok: false, value: 0 };
        }
    }

    function formatNum(v) {
        if (Math.abs(v) < 1e-12) return "0";
        if (Math.abs(v) >= 1e12 || (Math.abs(v) > 0 && Math.abs(v) < 1e-6))
            return v.toExponential(6).replace(/\.?0+e/, "e");
        var rounded = Math.round(v * 1e10) / 1e10;
        return String(rounded);
    }

    function livePreview() {
        if (calc.expr.trim() === "") {
            calc.result = "0";
            return;
        }
        var ev = calc.evalMath(calc.expr);
        if (ev.ok) calc.result = calc.formatNum(ev.value);
    }

    function pushToken(tok) {
        var isOp = (tok === "+" || tok === "-" || tok === "*" || tok === "/" || tok === "%" || tok === "^");
        if (calc.justEvaluated) {
            calc.expr = isOp ? (calc.result + tok) : tok;
            calc.justEvaluated = false;
        } else {
            calc.expr = calc.expr + tok;
        }
        calc.histIdx = -1;
        calc.livePreview();
    }

    function toggleSign() {
        if (calc.justEvaluated && calc.result !== "Error" && calc.result !== "0") {
            calc.expr = calc.result.startsWith("-") ? calc.result.slice(1) : ("-" + calc.result);
            calc.justEvaluated = false;
            calc.livePreview();
            return;
        }
        if (calc.expr === "") {
            calc.pushToken("-");
            return;
        }
        if (calc.expr.startsWith("-")) calc.expr = calc.expr.slice(1);
        else calc.expr = "-" + calc.expr;
        calc.livePreview();
    }

    function pushHexDigit(d) {
        if (calc.justEvaluated) {
            calc.expr = "0x" + d;
            calc.justEvaluated = false;
        } else if (/(?:^|[+\-*/%(^])$/.test(calc.expr)) {
            calc.expr = calc.expr + "0x" + d;
        } else if (/0x[0-9a-fA-F]*$/i.test(calc.expr)) {
            calc.expr = calc.expr + d;
        } else {
            calc.expr = calc.expr + "0x" + d;
        }
        calc.histIdx = -1;
        calc.livePreview();
    }

    function smartParen() {
        var openCount = 0;
        for (var i = 0; i < calc.expr.length; i++) {
            if (calc.expr[i] === "(") openCount++;
            else if (calc.expr[i] === ")") openCount--;
        }
        var last = calc.expr.length > 0 ? calc.expr[calc.expr.length - 1] : "";
        if (openCount > 0 && last !== "" && /[0-9)a-zA-Z]/.test(last))
            calc.pushToken(")");
        else
            calc.pushToken("(");
    }

    function backspace() {
        if (calc.justEvaluated) {
            calc.clearAll();
            return;
        }
        if (calc.expr.length > 0) {
            calc.expr = calc.expr.slice(0, -1);
            calc.livePreview();
        }
    }

    function clearAll() {
        calc.expr = "";
        calc.result = "0";
        calc.justEvaluated = false;
        calc.histIdx = -1;
    }

    function commit() {
        if (calc.expr.trim() === "") return;
        var ev = calc.evalMath(calc.expr);
        if (!ev.ok) {
            calc.result = "Error";
            calc.justEvaluated = true;
            return;
        }
        var formatted = calc.formatNum(ev.value);
        var next = calc.history.slice();
        next.unshift({ expr: calc.expr, res: formatted });
        if (next.length > 16) next = next.slice(0, 16);
        calc.history = next;
        calc.result = formatted;
        calc.justEvaluated = true;
        calc.histIdx = -1;
    }

    function recallHistory(delta) {
        if (calc.history.length === 0) return;
        var next = calc.histIdx + delta;
        if (next < 0) {
            calc.histIdx = -1;
            calc.clearAll();
            return;
        }
        if (next >= calc.history.length) next = calc.history.length - 1;
        calc.histIdx = next;
        calc.expr = calc.history[next].expr;
        calc.result = calc.history[next].res;
        calc.justEvaluated = false;
    }

    function copyResult() {
        if (!calc.result || calc.result === "Error") return;
        copyProc.running = false;
        copyProc.command = ["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", calc.result];
        copyProc.running = true;
        calc.copiedFlash = true;
        copyFlashTimer.restart();
    }

    Timer {
        id: copyFlashTimer
        interval: 900
        repeat: false
        onTriggered: calc.copiedFlash = false
    }

    property string _pasteBuf: ""

    function pasteFromClipboard() {
        calc._pasteBuf = "";
        pasteProc.running = false;
        pasteProc.running = true;
    }

    function applyPastedText(raw) {
        var cleaned = String(raw || "")
            .replace(/×/g, "*")
            .replace(/÷/g, "/")
            .replace(/[−–—]/g, "-")
            .replace(/[,\s_$₹€£¥]/g, "")
            .replace(/[^0-9a-zA-Z.+\-*/%^()]/g, "");
        if (cleaned === "") return;
        calc.pushToken(cleaned);
    }

    Process { id: copyProc; running: false }

    Process {
        id: pasteProc
        running: false
        command: ["sh", "-c", "wl-paste --no-newline 2>/dev/null || true"]
        stdout: SplitParser {
            splitMarker: ""
            onRead: function(chunk) { calc._pasteBuf += chunk; }
        }
        onExited: {
            var txt = calc._pasteBuf;
            calc._pasteBuf = "";
            calc.applyPastedText(txt);
        }
    }

    LazyLoader {
        active: calc.open

        FloatingWindow {
            id: calcWin
            title: "Calculator"
            readonly property int targetW: 320
            readonly property int targetH: 484
            implicitWidth: targetW
            implicitHeight: targetH
            minimumSize: Qt.size(targetW, targetH)
            maximumSize: Qt.size(targetW, targetH)
            color: calc.windowBg
            visible: true

            onVisibleChanged: {
                if (!visible && calc.open) calc.open = false;
            }

            Item {
                id: calcStage
                anchors.fill: parent
                focus: true

                Component.onCompleted: calcStage.forceActiveFocus()

                Keys.onEscapePressed: calc.close()
                Keys.onReturnPressed: calc.commit()
                Keys.onEnterPressed: calc.commit()
                Keys.onUpPressed: calc.recallHistory(1)
                Keys.onDownPressed: calc.recallHistory(-1)
                Keys.onPressed: function(ev) {
                    var ctrl = !!(ev.modifiers & Qt.ControlModifier);
                    var shift = !!(ev.modifiers & Qt.ShiftModifier);
                    if (ctrl && ev.key === Qt.Key_C) { calc.copyResult(); ev.accepted = true; return; }
                    if ((ctrl && ev.key === Qt.Key_V) || (shift && ev.key === Qt.Key_Insert)) { calc.pasteFromClipboard(); ev.accepted = true; return; }
                    if (ev.key === Qt.Key_Backspace) { calc.backspace(); ev.accepted = true; return; }
                    if (ev.key === Qt.Key_Delete || (ctrl && ev.key === Qt.Key_L)) { calc.clearAll(); ev.accepted = true; return; }
                    if (ev.key === Qt.Key_Q) { calc.close(); ev.accepted = true; return; }
                    var ch = ev.text || "";
                    if (ch === "=") { calc.commit(); ev.accepted = true; return; }
                    if (ch.length === 1 && /[0-9a-zA-Z.+\-*/%^()]/.test(ch)) {
                        calc.pushToken(ch);
                        ev.accepted = true;
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    // ── DISPLAY AREA ──
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        // Quiet header: Hex toggle + live expression line
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                Layout.preferredWidth: hexTag.implicitWidth + 12
                                Layout.preferredHeight: 20
                                radius: calc.keyRadius
                                color: calc.hexMode
                                    ? Qt.rgba(calc.accentColor.r, calc.accentColor.g, calc.accentColor.b, 0.18)
                                    : (hexMa.containsMouse ? "#14FFFFFF" : "transparent")

                                Text {
                                    id: hexTag
                                    anchors.centerIn: parent
                                    text: "0x"
                                    color: calc.hexMode ? calc.accentColor : calc.fgMuted
                                    font.family: calc.monoFont
                                    font.pixelSize: 12
                                    font.bold: true
                                }

                                MouseArea {
                                    id: hexMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: calc.hexMode = !calc.hexMode
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: calc.expr !== "" ? calc.expr.replace(/\*/g, "×").replace(/\//g, "÷") : " "
                                color: calc.fgMuted
                                font.family: calc.monoFont
                                font.pixelSize: 14
                                horizontalAlignment: Text.AlignRight
                                elide: Text.ElideLeft
                            }
                        }

                        // Large tabular result (click to copy)
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 52

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                text: calc.copiedFlash ? "Copied" : calc.result
                                color: calc.copiedFlash ? calc.accentColor : (calc.result === "Error" ? calc.dangerColor : calc.fgPrimary)
                                font.family: calc.monoFont
                                font.pixelSize: 42
                                fontSizeMode: Text.HorizontalFit
                                minimumPixelSize: 17
                                font.weight: Font.Light
                                horizontalAlignment: Text.AlignRight
                                elide: Text.ElideLeft
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: calc.copyResult()
                            }
                        }

                        // Subtle integer base readout (only shown for non-zero integers)
                        Text {
                            Layout.fillWidth: true
                            visible: calc.intBaseLine !== ""
                            text: calc.intBaseLine
                            color: calc.fgMuted
                            font.family: calc.monoFont
                            font.pixelSize: 12
                            horizontalAlignment: Text.AlignRight
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: "#14FFFFFF"
                    }

                    // ── COMPACT SCIENTIFIC STRIP (± · √ · x² · xʸ · π) ──
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: calc.sciRow
                            delegate: Rectangle {
                                id: sciBtn
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: 28
                                radius: calc.keyRadius
                                color: sciMa.pressed ? "#22FFFFFF" : (sciMa.containsMouse ? calc.keyHover : "transparent")

                                Text {
                                    anchors.centerIn: parent
                                    text: sciBtn.modelData.lbl
                                    color: sciMa.containsMouse ? calc.fgPrimary : calc.fgMuted
                                    font.family: calc.monoFont
                                    font.pixelSize: 12
                                }

                                MouseArea {
                                    id: sciMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (sciBtn.modelData.act === "neg") calc.toggleSign();
                                        else calc.pushToken(sciBtn.modelData.act);
                                    }
                                }
                            }
                        }
                    }

                    // ── OPTIONAL HEX DIGITS STRIP (A–F, toggled via 0x) ──
                    RowLayout {
                        visible: calc.hexMode
                        Layout.fillWidth: true
                        spacing: 5

                        Repeater {
                            model: calc.hexRow
                            delegate: Rectangle {
                                id: hexBtn
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: 28
                                radius: calc.keyRadius
                                color: hMa.pressed ? "#24FFFFFF" : (hMa.containsMouse ? calc.keyHover : "transparent")

                                Text {
                                    anchors.centerIn: parent
                                    text: hexBtn.modelData.lbl
                                    color: calc.accentColor
                                    font.family: calc.monoFont
                                    font.pixelSize: 12
                                    font.bold: true
                                }

                                MouseArea {
                                    id: hMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: calc.pushHexDigit(hexBtn.modelData.act)
                                }
                            }
                        }
                    }

                    // ── TACTILE 4×5 KEYPAD ──
                    GridLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        columns: 4
                        columnSpacing: 6
                        rowSpacing: 6

                        Repeater {
                            model: calc.keypad
                            delegate: Rectangle {
                                id: keyBtn
                                required property var modelData
                                readonly property bool isEq: modelData.kind === "eq"
                                readonly property bool isOp: modelData.kind === "op"
                                readonly property bool isFn: modelData.kind === "fn"

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: calc.keyRadius
                                color: {
                                    if (isEq) return calc.accentColor;
                                    if (kMa.pressed) return "#24FFFFFF";
                                    if (kMa.containsMouse) return calc.keyHover;
                                    return "transparent";
                                }
                                opacity: (isEq && kMa.pressed) ? 0.85 : 1.0
                                Behavior on color { ColorAnimation { duration: Motion.fast } }

                                Text {
                                    anchors.centerIn: parent
                                    text: keyBtn.modelData.lbl
                                    color: keyBtn.isEq ? calc.fgOnAccent : (keyBtn.isOp ? calc.accentColor : (keyBtn.isFn ? calc.fgMuted : calc.fgPrimary))
                                    font.family: calc.monoFont
                                    font.pixelSize: keyBtn.isFn ? 14 : 17
                                    font.weight: (keyBtn.isEq || keyBtn.isOp) ? Font.Bold : Font.Medium
                                }

                                MouseArea {
                                    id: kMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var a = keyBtn.modelData.act;
                                        if (a === "clear") calc.clearAll();
                                        else if (a === "bksp") calc.backspace();
                                        else if (a === "paren") calc.smartParen();
                                        else if (a === "eval") calc.commit();
                                        else calc.pushToken(a);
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
