import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: calc

    property string themeId: "sumi-ink"
    property color accentColor: "#dc2626"
    property color fgOnAccent: "#ffffff"
    property color surfaceBg: "#050507"
    property color tonalBg: "#0c0c10"
    property color fgPrimary: "#f4f1ea"
    property color fgMuted: "#7d7973"

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: isSumi ? 4 : 10
    readonly property int keyRadius: isSumi ? 3 : 6
    readonly property color pitchBg: "#F4040406"
    readonly property color keyBg: "#FF070709"
    readonly property color keyHover: "#FF111116"
    readonly property color dangerColor: "#e56b64"

    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrainsMono Nerd Font"

    property bool open: false
    property string mode: "basic" // "basic" | "prog"
    property bool copiedFlash: false
    property bool winFocused: false
    property bool pendingOpenWarp: false
    property string lastAppAddr: ""

    // ── BASIC MODE STATE ──
    property string basicExpr: ""
    property string basicAns: "0"
    property bool basicJustEvaluated: false
    property var basicHistory: []
    property int basicHistIdx: -1
    property var basicHistDraft: null

    // ── PROG MODE STATE (Exact 64-bit unsigned, zero BigInt dependency for Qt6 V4) ──
    property int progBase: 16     // 16 | 10 | 8 | 2
    property int progBits: 64     // 8 | 16 | 32 | 64
    property var progVal: ({ hi: 0, lo: 0 })
    property var progAcc: null    // pending left operand { hi, lo }
    property string progOp: ""    // "&" | "|" | "^" | "<<" | ">>" | "+" | "-" | "*" | "/" | "%"
    property bool progFresh: true
    property string progExprLine: ""
    property var progHistory: []
    property int progHistIdx: -1
    property var progHistDraft: null

    // =====================================================================
    // EXACT 64-BIT UNSIGNED ARITHMETIC (Qt6 V4 SAFE)
    // =====================================================================
    function u64(hi, lo) {
        return { hi: (hi >>> 0), lo: (lo >>> 0) };
    }

    function u64Mask(v, bits) {
        if (!v) return u64(0, 0);
        if (bits === 8)  return u64(0, v.lo & 0xFF);
        if (bits === 16) return u64(0, v.lo & 0xFFFF);
        if (bits === 32) return u64(0, v.lo >>> 0);
        return u64(v.hi >>> 0, v.lo >>> 0);
    }

    function u64IsZero(v) {
        return !v || ((v.hi >>> 0) === 0 && (v.lo >>> 0) === 0);
    }

    function u64Cmp(a, b) {
        var ahi = a.hi >>> 0, bhi = b.hi >>> 0;
        if (ahi !== bhi) return ahi < bhi ? -1 : 1;
        var alo = a.lo >>> 0, blo = b.lo >>> 0;
        if (alo !== blo) return alo < blo ? -1 : 1;
        return 0;
    }

    function u64Add(a, b) {
        var loSum = (a.lo >>> 0) + (b.lo >>> 0);
        var carry = loSum >= 0x100000000 ? 1 : 0;
        return u64((a.hi >>> 0) + (b.hi >>> 0) + carry, loSum);
    }

    function u64Sub(a, b) {
        var alo = a.lo >>> 0, blo = b.lo >>> 0;
        var borrow = alo < blo ? 1 : 0;
        return u64((a.hi >>> 0) - (b.hi >>> 0) - borrow, alo - blo);
    }

    function u64Mul(a, b) {
        var a0 = a.lo & 0xFFFF, a1 = (a.lo >>> 16) & 0xFFFF;
        var a2 = a.hi & 0xFFFF, a3 = (a.hi >>> 16) & 0xFFFF;
        var b0 = b.lo & 0xFFFF, b1 = (b.lo >>> 16) & 0xFFFF;
        var b2 = b.hi & 0xFFFF, b3 = (b.hi >>> 16) & 0xFFFF;

        var c0 = a0 * b0;
        var c1 = (c0 >>> 16) + a1 * b0 + a0 * b1;
        var c2 = (c1 >>> 16) + a2 * b0 + a1 * b1 + a0 * b2;
        var c3 = (c2 >>> 16) + a3 * b0 + a2 * b1 + a1 * b2 + a0 * b3;

        var lo = ((c1 & 0xFFFF) << 16) | (c0 & 0xFFFF);
        var hi = ((c3 & 0xFFFF) << 16) | (c2 & 0xFFFF);
        return u64(hi, lo);
    }

    function u64Shl(a, n) {
        if (n <= 0) return u64(a.hi, a.lo);
        if (n >= 64) return u64(0, 0);
        if (n >= 32) return u64((a.lo << (n - 32)) >>> 0, 0);
        return u64(((a.hi << n) | (a.lo >>> (32 - n))) >>> 0, (a.lo << n) >>> 0);
    }

    function u64Shr(a, n) {
        if (n <= 0) return u64(a.hi, a.lo);
        if (n >= 64) return u64(0, 0);
        if (n >= 32) return u64(0, (a.hi >>> (n - 32)) >>> 0);
        return u64((a.hi >>> n) >>> 0, ((a.lo >>> n) | (a.hi << (32 - n))) >>> 0);
    }

    function u64DivMod(a, b) {
        if (u64IsZero(b)) return { q: u64(0, 0), r: u64(0, 0), err: true };
        var qHi = 0, qLo = 0;
        var r = u64(0, 0);
        for (var i = 63; i >= 0; i--) {
            r = u64Shl(r, 1);
            var bit = i >= 32 ? ((a.hi >>> (i - 32)) & 1) : ((a.lo >>> i) & 1);
            r.lo = (r.lo | bit) >>> 0;
            if (u64Cmp(r, b) >= 0) {
                r = u64Sub(r, b);
                if (i >= 32) qHi = (qHi | (1 << (i - 32))) >>> 0;
                else qLo = (qLo | (1 << i)) >>> 0;
            }
        }
        return { q: u64(qHi, qLo), r: r, err: false };
    }

    function u64ToRawString(v, radix) {
        var m = u64Mask(v, calc.progBits);
        if (u64IsZero(m)) return "0";
        if (radix === 16) {
            if (m.hi === 0) return m.lo.toString(16).toUpperCase();
            return m.hi.toString(16).toUpperCase() + ("00000000" + m.lo.toString(16).toUpperCase()).slice(-8);
        }
        if (radix === 2) {
            if (m.hi === 0) return m.lo.toString(2);
            return m.hi.toString(2) + ("00000000000000000000000000000000" + m.lo.toString(2)).slice(-32);
        }
        var cur = m;
        var baseU = u64(0, radix);
        var out = "";
        var guard = 0;
        while (!u64IsZero(cur) && guard++ < 70) {
            var dm = u64DivMod(cur, baseU);
            out = dm.r.lo.toString(radix).toUpperCase() + out;
            cur = dm.q;
        }
        return out === "" ? "0" : out;
    }

    function groupChars(str, step) {
        if (!str || str.length <= step) return str;
        var res = "";
        var rem = str.length % step;
        if (rem > 0) res = str.slice(0, rem);
        for (var i = rem; i < str.length; i += step) {
            if (res !== "") res += " ";
            res += str.slice(i, i + step);
        }
        return res;
    }

    function u64Display(v, radix) {
        var raw = u64ToRawString(v, radix);
        if (radix === 16) return groupChars(raw, 4);
        if (radix === 2)  return groupChars(raw, 4);
        if (radix === 8)  return groupChars(raw, 3);
        return raw;
    }

    function progCopyString(v, radix) {
        var raw = u64ToRawString(v, radix);
        if (radix === 16) return "0x" + raw;
        if (radix === 2)  return "0b" + raw;
        if (radix === 8)  return "0o" + raw;
        return raw;
    }

    function progApplyBinary(a, op, b) {
        var bits = calc.progBits;
        var res = u64(0, 0);
        if (op === "&")       res = u64(a.hi & b.hi, a.lo & b.lo);
        else if (op === "|")  res = u64(a.hi | b.hi, a.lo | b.lo);
        else if (op === "^")  res = u64(a.hi ^ b.hi, a.lo ^ b.lo);
        else if (op === "<<") res = u64Shl(a, b.hi > 0 ? 64 : Math.min(64, b.lo));
        else if (op === ">>") res = u64Shr(a, b.hi > 0 ? 64 : Math.min(64, b.lo));
        else if (op === "+")  res = u64Add(a, b);
        else if (op === "-")  res = u64Sub(a, b);
        else if (op === "*")  res = u64Mul(a, b);
        else if (op === "/")  res = u64DivMod(a, b).q;
        else if (op === "%")  res = u64DivMod(a, b).r;
        else return u64Mask(b, bits);
        return u64Mask(res, bits);
    }

    function progDigitAllowed(ch) {
        var d = parseInt(ch, 16);
        return !isNaN(d) && d >= 0 && d < calc.progBase;
    }

    function progPushDigit(ch) {
        var up = ch.toUpperCase();
        if (!progDigitAllowed(up)) return;
        calc.progHistIdx = -1;
        calc.progHistDraft = null;
        var digit = parseInt(up, 16);
        var cur = calc.progFresh ? u64(0, 0) : u64Mask(calc.progVal, calc.progBits);
        var next = u64Add(u64Mul(cur, u64(0, calc.progBase)), u64(0, digit));
        calc.progVal = u64Mask(next, calc.progBits);
        calc.progFresh = false;
    }

    function progBackspace() {
        calc.progHistIdx = -1;
        calc.progHistDraft = null;
        if (calc.progFresh) return;
        var dm = u64DivMod(u64Mask(calc.progVal, calc.progBits), u64(0, calc.progBase));
        calc.progVal = dm.q;
        if (u64IsZero(dm.q)) calc.progFresh = true;
    }

    function progClear() {
        calc.progVal = u64(0, 0);
        calc.progAcc = null;
        calc.progOp = "";
        calc.progExprLine = "";
        calc.progFresh = true;
        calc.progHistIdx = -1;
        calc.progHistDraft = null;
    }

    function progClearAll() {
        calc.progClear();
        calc.progHistory = [];
    }

    function progNot() {
        calc.progHistIdx = -1;
        calc.progHistDraft = null;
        var cur = u64Mask(calc.progVal, calc.progBits);
        var inv = u64Mask(u64(~cur.hi, ~cur.lo), calc.progBits);
        var prevTxt = u64ToRawString(cur, calc.progBase);
        calc.progVal = inv;
        calc.progFresh = false;
        calc.progExprLine = "~" + prevTxt;
    }

    function progPushOp(op) {
        calc.progHistIdx = -1;
        calc.progHistDraft = null;
        var cur = u64Mask(calc.progVal, calc.progBits);
        if (calc.progAcc !== null && calc.progOp !== "" && !calc.progFresh) {
            cur = progApplyBinary(calc.progAcc, calc.progOp, cur);
            calc.progVal = cur;
        }
        calc.progAcc = cur;
        calc.progOp = op;
        calc.progExprLine = u64ToRawString(cur, calc.progBase) + " " + op;
        calc.progFresh = true;
    }

    function progCommit() {
        if (calc.progAcc === null || calc.progOp === "") return;
        var lhs = calc.progAcc;
        var rhs = u64Mask(calc.progVal, calc.progBits);
        var op = calc.progOp;
        var out = progApplyBinary(lhs, op, rhs);
        var exprStr = u64ToRawString(lhs, calc.progBase) + " " + op + " " + u64ToRawString(rhs, calc.progBase);
        var resStr = u64ToRawString(out, calc.progBase);

        var nextH = [{ expr: exprStr, result: resStr, val: out, base: calc.progBase }];
        for (var i = 0; i < calc.progHistory.length && nextH.length < 50; i++)
            nextH.push(calc.progHistory[i]);
        calc.progHistory = nextH;

        calc.progExprLine = exprStr + " =";
        calc.progVal = out;
        calc.progAcc = null;
        calc.progOp = "";
        calc.progFresh = true;
        calc.progHistIdx = -1;
        calc.progHistDraft = null;
    }

    function setProgBits(bits) {
        calc.progBits = bits;
        calc.progVal = u64Mask(calc.progVal, bits);
        if (calc.progAcc !== null) calc.progAcc = u64Mask(calc.progAcc, bits);
    }

    // =====================================================================
    // BASIC MODE RECURSIVE-DESCENT EVALUATOR (+ - * / % ^ unary- parens)
    // =====================================================================
    function formatNum(val) {
        if (typeof val !== "number" || !isFinite(val)) return "";
        if (Math.abs(val) < 1e-12) return "0";
        if (Math.abs(val - Math.round(val)) < 1e-10 && Math.abs(val) < 1e15)
            return String(Math.round(val));
        return String(Number(val.toPrecision(12)));
    }

    function evalBasicExpr(raw) {
        if (!raw) return "";
        var s = String(raw).replace(/×/g, "*").replace(/÷/g, "/").replace(/−/g, "-").replace(/\s+/g, "");
        if (s === "") return "";

        // Tokenize
        var tokens = [];
        var i = 0;
        while (i < s.length) {
            var ch = s[i];
            if ((ch >= "0" && ch <= "9") || ch === ".") {
                var num = "";
                var dots = 0;
                while (i < s.length && ((s[i] >= "0" && s[i] <= "9") || s[i] === ".")) {
                    if (s[i] === ".") dots++;
                    if (dots > 1) return "";
                    num += s[i++];
                }
                if (num === ".") return "";
                if (i < s.length && (s[i] === "e" || s[i] === "E")) {
                    var expStart = i;
                    var expStr = s[i++];
                    if (i < s.length && (s[i] === "+" || s[i] === "-"))
                        expStr += s[i++];
                    var expDigits = 0;
                    while (i < s.length && s[i] >= "0" && s[i] <= "9") {
                        expStr += s[i++];
                        expDigits++;
                    }
                    if (expDigits > 0) num += expStr;
                    else i = expStart;
                }
                tokens.push({ t: "num", v: parseFloat(num) });
            } else if ("+-*/%^()".indexOf(ch) !== -1) {
                tokens.push({ t: "op", v: ch });
                i++;
            } else {
                return "";
            }
        }
        if (tokens.length === 0) return "";

        var pos = 0;
        function peek() { return pos < tokens.length ? tokens[pos] : null; }
        function consume() { return tokens[pos++]; }

        function parseExpr() {
            var left = parseTerm();
            if (isNaN(left)) return NaN;
            while (peek() && peek().t === "op" && (peek().v === "+" || peek().v === "-")) {
                var op = consume().v;
                var right = parseTerm();
                if (isNaN(right)) return NaN;
                left = (op === "+") ? (left + right) : (left - right);
            }
            return left;
        }

        function parseTerm() {
            var left = parsePower();
            if (isNaN(left)) return NaN;
            while (peek() && peek().t === "op" && (peek().v === "*" || peek().v === "/" || peek().v === "%")) {
                var op = consume().v;
                var right = parsePower();
                if (isNaN(right)) return NaN;
                if (op === "*") left = left * right;
                else if (op === "/") left = (right === 0) ? NaN : (left / right);
                else left = (right === 0) ? NaN : (left % right);
            }
            return left;
        }

        function parsePower() {
            var base = parseUnary();
            if (isNaN(base)) return NaN;
            if (peek() && peek().t === "op" && peek().v === "^") {
                consume();
                var exp = parsePower(); // right-associative: 2^3^2 = 512
                if (isNaN(exp)) return NaN;
                return Math.pow(base, exp);
            }
            return base;
        }

        function parseUnary() {
            if (peek() && peek().t === "op" && peek().v === "-") {
                consume();
                return -parseUnary();
            }
            if (peek() && peek().t === "op" && peek().v === "+") {
                consume();
                return parseUnary();
            }
            return parsePrimary();
        }

        function parsePrimary() {
            var tok = peek();
            if (!tok) return NaN;
            if (tok.t === "num") {
                consume();
                return tok.v;
            }
            if (tok.t === "op" && tok.v === "(") {
                consume();
                var inner = parseExpr();
                if (peek() && peek().t === "op" && peek().v === ")")
                    consume();
                return inner;
            }
            return NaN;
        }

        var result = parseExpr();
        if (pos !== tokens.length || isNaN(result) || !isFinite(result)) return "";
        return formatNum(result);
    }

    function evalBasicPartial(raw) {
        if (!raw) return "";
        var s = String(raw).trim();
        while (s.length > 0 && "+-*/%^(".indexOf(s[s.length - 1]) !== -1)
            s = s.slice(0, -1);
        if (s === "") return "";
        return calc.evalBasicExpr(s);
    }

    readonly property string basicLiveResult: {
        if (calc.basicExpr.trim() === "") return calc.basicAns;
        var r = calc.evalBasicExpr(calc.basicExpr);
        return r !== "" ? r : "";
    }

    readonly property string basicPartialResult: {
        if (calc.basicExpr.trim() === "") return calc.basicAns;
        if (calc.basicLiveResult !== "") return calc.basicLiveResult;
        return calc.evalBasicPartial(calc.basicExpr);
    }

    readonly property bool basicHasOp: {
        if (calc.basicExpr === "") return false;
        return !/^[+-]?\d*\.?\d*(?:[eE][+-]?\d+)?$/.test(calc.basicExpr);
    }

    function basicAppend(tok) {
        calc.basicHistIdx = -1;
        calc.basicHistDraft = null;
        var isOp = ("+-*/%^".indexOf(tok) !== -1);
        if (calc.basicJustEvaluated) {
            if (isOp) {
                calc.basicExpr = calc.basicAns + tok;
            } else {
                calc.basicExpr = tok;
            }
            calc.basicJustEvaluated = false;
            return;
        }
        if (isOp && calc.basicExpr === "") {
            if (tok === "-") {
                calc.basicExpr = "-";
            } else {
                calc.basicExpr = calc.basicAns + tok;
            }
            return;
        }
        // Replace consecutive binary operator (except unary minus after op)
        if (isOp && calc.basicExpr.length > 0) {
            var last = calc.basicExpr[calc.basicExpr.length - 1];
            if ("+-*/%^".indexOf(last) !== -1 && !(tok === "-" && last !== "-")) {
                calc.basicExpr = calc.basicExpr.slice(0, -1) + tok;
                return;
            }
        }
        calc.basicExpr += tok;
    }

    function basicToggleSign() {
        calc.basicHistIdx = -1;
        calc.basicHistDraft = null;
        var target = calc.basicExpr !== "" ? calc.basicExpr : calc.basicAns;
        if (target === "" || target === "0") return;
        var r = calc.evalBasicExpr(target);
        if (r !== "") {
            var flipped = r.startsWith("-") ? r.substring(1) : ("-" + r);
            calc.basicExpr = flipped;
            calc.basicJustEvaluated = false;
            return;
        }
        if (calc.basicExpr.startsWith("-")) calc.basicExpr = calc.basicExpr.substring(1);
        else calc.basicExpr = "-" + calc.basicExpr;
    }

    function basicBackspace() {
        calc.basicHistIdx = -1;
        calc.basicHistDraft = null;
        if (calc.basicJustEvaluated) {
            calc.basicExpr = "";
            calc.basicJustEvaluated = false;
            return;
        }
        if (calc.basicExpr.length > 0)
            calc.basicExpr = calc.basicExpr.slice(0, -1);
    }

    function basicClear() {
        calc.basicExpr = "";
        calc.basicAns = "0";
        calc.basicJustEvaluated = false;
        calc.basicHistIdx = -1;
        calc.basicHistDraft = null;
    }

    function basicClearAll() {
        calc.basicClear();
        calc.basicHistory = [];
    }

    function basicCommit() {
        if (calc.basicExpr.trim() === "") return;
        var res = calc.evalBasicExpr(calc.basicExpr);
        if (res === "") return;
        if (calc.basicJustEvaluated && calc.basicExpr === res) return;
        var pretty = calc.prettyBasicExpr(calc.basicExpr).trim();
        var nextH = [{ expr: pretty, rawExpr: calc.basicExpr, result: res }];
        for (var i = 0; i < calc.basicHistory.length && nextH.length < 50; i++)
            nextH.push(calc.basicHistory[i]);
        calc.basicHistory = nextH;
        calc.basicAns = res;
        calc.basicExpr = res;
        calc.basicJustEvaluated = true;
        calc.basicHistIdx = -1;
        calc.basicHistDraft = null;
    }

    function prettyBasicExpr(e) {
        var s = String(e || "");
        var out = "";
        for (var i = 0; i < s.length; i++) {
            var ch = s[i];
            var prev = i > 0 ? s[i - 1] : "";
            if (ch === "*") out += " × ";
            else if (ch === "/") out += " ÷ ";
            else if (ch === "%") out += " % ";
            else if (ch === "^") out += "^";
            else if (ch === "+") {
                if (prev === "e" || prev === "E" || prev === "" || "(+-*/%^".indexOf(prev) !== -1)
                    out += "+";
                else
                    out += " + ";
            } else if (ch === "-") {
                if (prev === "e" || prev === "E")
                    out += "-";
                else if (prev === "" || "(+-*/%^".indexOf(prev) !== -1)
                    out += "−";
                else
                    out += " − ";
            } else {
                out += ch;
            }
        }
        return out;
    }

    // delta: +1 = older, -1 = newer; resultOnly: load result instead of expression (Basic mode)
    function historyStep(delta, resultOnly) {
        if (calc.mode === "prog") {
            var ph = calc.progHistory;
            if (!ph || ph.length === 0) return;
            if (delta > 0) {
                if (calc.progHistIdx === -1) {
                    calc.progHistDraft = {
                        val: u64(calc.progVal.hi, calc.progVal.lo),
                        acc: calc.progAcc ? u64(calc.progAcc.hi, calc.progAcc.lo) : null,
                        op: calc.progOp,
                        exprLine: calc.progExprLine,
                        fresh: calc.progFresh
                    };
                    calc.progHistIdx = 0;
                } else if (calc.progHistIdx < ph.length - 1) {
                    calc.progHistIdx += 1;
                } else {
                    return;
                }
                var pe = ph[calc.progHistIdx];
                if (pe && pe.val) {
                    calc.progVal = calc.u64Mask(pe.val, calc.progBits);
                    calc.progAcc = null;
                    calc.progOp = "";
                    calc.progExprLine = pe.expr + " =";
                    calc.progFresh = false;
                }
            } else if (delta < 0) {
                if (calc.progHistIdx === -1) return;
                if (calc.progHistIdx > 0) {
                    calc.progHistIdx -= 1;
                    var pNext = ph[calc.progHistIdx];
                    if (pNext && pNext.val) {
                        calc.progVal = calc.u64Mask(pNext.val, calc.progBits);
                        calc.progAcc = null;
                        calc.progOp = "";
                        calc.progExprLine = pNext.expr + " =";
                        calc.progFresh = false;
                    }
                } else {
                    calc.progHistIdx = -1;
                    if (calc.progHistDraft !== null) {
                        calc.progVal = calc.u64Mask(calc.progHistDraft.val, calc.progBits);
                        calc.progAcc = calc.progHistDraft.acc;
                        calc.progOp = calc.progHistDraft.op;
                        calc.progExprLine = calc.progHistDraft.exprLine;
                        calc.progFresh = calc.progHistDraft.fresh;
                        calc.progHistDraft = null;
                    }
                }
            }
            return;
        }

        var bh = calc.basicHistory;
        if (!bh || bh.length === 0) return;
        if (delta > 0) {
            if (calc.basicHistIdx === -1) {
                calc.basicHistDraft = { expr: calc.basicExpr, justEvaluated: calc.basicJustEvaluated };
                calc.basicHistIdx = 0;
            } else if (calc.basicHistIdx < bh.length - 1) {
                calc.basicHistIdx += 1;
            } else {
                return;
            }
            var be = bh[calc.basicHistIdx];
            calc.basicExpr = resultOnly ? be.result : (be.rawExpr !== undefined ? be.rawExpr : be.result);
            calc.basicJustEvaluated = false;
        } else if (delta < 0) {
            if (calc.basicHistIdx === -1) return;
            if (calc.basicHistIdx > 0) {
                calc.basicHistIdx -= 1;
                var bNext = bh[calc.basicHistIdx];
                calc.basicExpr = resultOnly ? bNext.result : (bNext.rawExpr !== undefined ? bNext.rawExpr : bNext.result);
                calc.basicJustEvaluated = false;
            } else {
                calc.basicHistIdx = -1;
                if (calc.basicHistDraft !== null) {
                    calc.basicExpr = calc.basicHistDraft.expr;
                    calc.basicJustEvaluated = calc.basicHistDraft.justEvaluated;
                    calc.basicHistDraft = null;
                } else {
                    calc.basicExpr = "";
                    calc.basicJustEvaluated = false;
                }
            }
        }
    }

    function visibleHistory(arr, sel) {
        if (!arr || arr.length === 0) return [];
        var start = 0;
        if (arr.length > 3 && sel >= 0) {
            start = Math.max(0, Math.min(sel - 1, arr.length - 3));
        }
        var end = Math.min(arr.length - 1, start + 2);
        var out = [];
        for (var i = end; i >= start; i--) {
            out.push({ histIdx: i, item: arr[i] });
        }
        return out;
    }

    // =====================================================================
    // CLIPBOARD & LIFECYCLE
    // =====================================================================
    Process { id: copyProc; running: false }

    Process {
        id: pasteProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: calc.handlePasteText(this.text)
        }
    }

    Timer {
        id: copyFlashTimer
        interval: 950
        repeat: false
        onTriggered: calc.copiedFlash = false
    }

    function copyText(str) {
        if (!str || str === "") return;
        copyProc.running = false;
        copyProc.command = ["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", String(str)];
        copyProc.running = true;
        calc.copiedFlash = true;
        copyFlashTimer.restart();
    }

    function copyActiveResult() {
        if (calc.mode === "prog") {
            calc.copyText(calc.progCopyString(calc.progVal, calc.progBase));
        } else {
            var val = calc.basicLiveResult !== "" ? calc.basicLiveResult : calc.basicAns;
            calc.copyText(val);
        }
    }

    function pasteFromClipboard(usePrimary) {
        pasteProc.running = false;
        var cmd = usePrimary
            ? "(wl-paste -p -n -t text 2>/dev/null || wl-paste -n -t text 2>/dev/null) | head -c 512"
            : "wl-paste -n -t text 2>/dev/null | head -c 512";
        pasteProc.command = ["sh", "-c", cmd];
        pasteProc.running = true;
    }

    function handlePasteText(raw) {
        if (!raw) return;
        var lines = String(raw).replace(/\r\n/g, "\n").replace(/\r/g, "\n").split("\n");
        var line = "";
        for (var i = 0; i < lines.length; i++) {
            var trimmed = lines[i].trim();
            if (trimmed !== "") { line = trimmed; break; }
        }
        if (line === "") return;

        if (calc.mode === "prog") {
            calc.pasteProg(line);
        } else {
            calc.pasteBasic(line);
        }
    }

    function pasteBasic(line) {
        var s = line.replace(/^=+/, "").replace(/=+$/, "").trim();
        if (s === "") return;

        // Convert single prefixed hex/bin/oct literal (e.g. 0xFF, 0b1010, 0o755)
        var prefClean = s.replace(/[_\s]/g, "");
        var mHex = prefClean.match(/^(-?)0[xX]([0-9a-fA-F]+)$/);
        var mBin = prefClean.match(/^(-?)0[bB]([01]+)$/);
        var mOct = prefClean.match(/^(-?)0[oO]([0-7]+)$/);
        if (mHex) s = mHex[1] + String(parseInt(mHex[2], 16));
        else if (mBin) s = mBin[1] + String(parseInt(mBin[2], 2));
        else if (mOct) s = mOct[1] + String(parseInt(mOct[2], 8));
        else {
            s = s.replace(/[$€£¥₹]/g, "");
            while (/(\d)_(\d)/.test(s)) s = s.replace(/(\d)_(\d)/g, "$1$2");
            while (/(\d),(\d{3})(?!\d)/.test(s)) s = s.replace(/(\d),(\d{3})(?!\d)/g, "$1$2");
            s = s.replace(/[×·⋅✕]/g, "*")
                 .replace(/[÷⁄]/g, "/")
                 .replace(/[−–—]/g, "-")
                 .replace(/\*\*/g, "^")
                 .replace(/[\[\{]/g, "(")
                 .replace(/[\]\}]/g, ")")
                 .replace(/\s+/g, "");
            s = s.replace(/(\d|\))\(/g, "$1*(").replace(/\)(\d)/g, ")*$1");
        }

        var pasted = "";
        var withoutSci = s.replace(/\d[eE][+-]?\d/g, "0");
        if (/^[0-9.+\-*/%^()]+$/.test(withoutSci) && /[0-9]/.test(s)) {
            pasted = s;
        } else if (!/https?:\/\//i.test(line) && line.length <= 48) {
            var nums = s.match(/[+-]?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?/g);
            if (nums && nums.length === 1) pasted = nums[0];
        }
        if (pasted === "") return;

        calc.basicHistIdx = -1;
        calc.basicHistDraft = null;
        var startsWithBinOp = ("+*/%^".indexOf(pasted[0]) !== -1);
        if (calc.basicJustEvaluated) {
            calc.basicExpr = startsWithBinOp ? (calc.basicAns + pasted) : pasted;
            calc.basicJustEvaluated = false;
            return;
        }
        if (calc.basicExpr === "") {
            calc.basicExpr = startsWithBinOp ? (calc.basicAns + pasted) : pasted;
            return;
        }
        if (startsWithBinOp && "+-*/%^".indexOf(calc.basicExpr[calc.basicExpr.length - 1]) !== -1) {
            calc.basicExpr = calc.basicExpr.slice(0, -1) + pasted;
            return;
        }
        calc.basicExpr += pasted;
    }

    function pasteProg(line) {
        var c = line.replace(/[\s_,]/g, "");
        if (c === "") return;

        var neg = false;
        if (c.startsWith("-")) { neg = true; c = c.substring(1); }
        else if (c.startsWith("+")) { c = c.substring(1); }

        var radix = calc.progBase;
        if (/^0[xX]/.test(c)) { radix = 16; c = c.substring(2); }
        else if (/^0[bB]/.test(c)) { radix = 2; c = c.substring(2); }
        else if (/^0[oO]/.test(c)) { radix = 8; c = c.substring(2); }
        if (c === "") return;

        var val = u64(0, 0);
        var baseU = u64(0, radix);
        for (var i = 0; i < c.length; i++) {
            var d = parseInt(c[i], 16);
            if (isNaN(d) || d < 0 || d >= radix) return;
            val = u64Add(u64Mul(val, baseU), u64(0, d));
        }
        if (neg) val = u64Sub(u64(0, 0), val);

        calc.progVal = u64Mask(val, calc.progBits);
        calc.progFresh = false;
        calc.progHistIdx = -1;
        calc.progHistDraft = null;
    }

    Process { id: focusProc; running: false }
    Process { id: warpProc; running: false }

    Timer {
        id: warpTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (calc.winFocused) calc.pendingOpenWarp = false;
            calc.warpCursorToCalc();
        }
    }

    function warpCursorToCalc() {
        warpProc.running = false;
        warpProc.command = [
            "hyprctl", "eval",
            "for _, w in ipairs(hl.get_windows()) do " +
            "if w.title == 'Calculator' and w.at and w.size then " +
            "local ax = w.at.x or w.at[1]; local ay = w.at.y or w.at[2]; " +
            "local sw = w.size.x or w.size[1]; local sh = w.size.y or w.size[2]; " +
            "if ax and ay and sw and sh and sw > 0 and sh > 0 then " +
            "hl.dispatch(hl.dsp.cursor.move({ x = math.floor(ax + sw / 2), y = math.floor(ay + sh / 2) })); " +
            "break end end end"
        ];
        warpProc.running = true;
    }

    function normAddr(a) {
        if (!a || a === "") return "";
        return a.startsWith("0x") ? a : ("0x" + a);
    }

    function captureActiveApp() {
        Hyprland.refreshToplevels();
        var cur = Hyprland.activeToplevel;
        if (cur && cur.address && cur.title !== "Calculator") {
            calc.lastAppAddr = normAddr(cur.address);
        }
    }

    Connections {
        target: Hyprland
        function onActiveToplevelChanged() {
            var cur = Hyprland.activeToplevel;
            if (cur && cur.address && cur.title === "Calculator") {
                if (calc.pendingOpenWarp) {
                    warpTimer.interval = 35;
                    warpTimer.restart();
                }
            } else if (cur && cur.address && cur.title !== "Calculator") {
                calc.lastAppAddr = calc.normAddr(cur.address);
            }
        }
    }

    function findFallbackAppAddr() {
        Hyprland.refreshToplevels();
        var list = Hyprland.toplevels ? Hyprland.toplevels.values : [];
        var curWs = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1;
        var best = null;
        var bestHist = 999999;
        var bestSameWs = false;

        for (var i = 0; i < list.length; i++) {
            var t = list[i];
            if (!t || !t.address || t.title === "Calculator") continue;
            var addr = normAddr(t.address);
            if (addr === calc.lastAppAddr) return addr;
            var sameWs = (t.workspace && t.workspace.id === curWs);
            var ipc = t.lastIpcObject || {};
            var hist = (ipc.focusHistoryID !== undefined) ? ipc.focusHistoryID : 999;
            if ((sameWs && !bestSameWs) || (sameWs === bestSameWs && hist < bestHist)) {
                best = addr;
                bestHist = hist;
                bestSameWs = sameWs;
            }
        }
        return best || "";
    }

    function findCalcAddr() {
        Hyprland.refreshToplevels();
        var list = Hyprland.toplevels ? Hyprland.toplevels.values : [];
        for (var i = 0; i < list.length; i++) {
            var t = list[i];
            if (t && t.address && t.title === "Calculator")
                return normAddr(t.address);
        }
        return "";
    }

    function focusWindowSelector(selector) {
        if (!selector || selector === "") return;
        focusProc.running = false;
        focusProc.command = [
            "hyprctl", "eval",
            "hl.dispatch(hl.dsp.focus({ window = '" + selector + "' }))"
        ];
        focusProc.running = true;
    }

    function toggle() {
        if (!calc.open) {
            captureActiveApp();
            calc.pendingOpenWarp = true;
            calc.open = true;
            warpTimer.interval = 120;
            warpTimer.restart();
            return;
        }
        // Smart keyboard focus ping-pong:
        // If Calculator currently has focus -> jump straight back to last app (keep Calculator open).
        // Otherwise -> save current app and jump focus + cursor straight into Calculator.
        var cur = Hyprland.activeToplevel;
        var isCalcFocused = calc.winFocused || (cur && cur.title === "Calculator");
        if (isCalcFocused) {
            var backAddr = findFallbackAppAddr();
            if (backAddr !== "")
                focusWindowSelector("address:" + backAddr);
        } else {
            captureActiveApp();
            var cAddr = findCalcAddr();
            focusWindowSelector(cAddr !== "" ? ("address:" + cAddr) : "title:^Calculator$");
            warpCursorToCalc();
        }
    }

    function close() {
        var wasFocused = calc.winFocused;
        calc.pendingOpenWarp = false;
        warpTimer.stop();
        calc.winFocused = false;
        calc.open = false;
        if (wasFocused) {
            var backAddr = findFallbackAppAddr();
            if (backAddr !== "")
                focusWindowSelector("address:" + backAddr);
        }
    }

    // =====================================================================
    // NATIVE FLOATING XDG TOPLEVEL CALCULATOR (0 KB IDLE RAM)
    // =====================================================================
    LazyLoader {
        active: calc.open

        FloatingWindow {
            id: calcWin
            title: "Calculator"
            readonly property int targetW: calc.mode === "prog" ? 376 : 316
            readonly property int targetH: Math.max(360, Math.ceil(cardCol.implicitHeight) + 28)
            implicitWidth: targetW
            implicitHeight: targetH
            minimumSize: Qt.size(targetW, targetH)
            maximumSize: Qt.size(targetW, targetH)
            color: "#FF040406"
            visible: true

            onVisibleChanged: {
                if (!visible && calc.open) {
                    calc.pendingOpenWarp = false;
                    warpTimer.stop();
                    calc.winFocused = false;
                    calc.open = false;
                }
            }

            Item {
                id: calcStage
                anchors.fill: parent
                focus: true

                Component.onCompleted: calcStage.forceActiveFocus()
                onActiveFocusChanged: {
                    calc.winFocused = activeFocus;
                    if (activeFocus && calc.pendingOpenWarp) {
                        warpTimer.interval = 35;
                        warpTimer.restart();
                    }
                }

                Keys.onEscapePressed: calc.close()
                Keys.onTabPressed: function(ev) {
                    calc.mode = (calc.mode === "basic") ? "prog" : "basic";
                    ev.accepted = true;
                }
                Keys.onReturnPressed: {
                    if (calc.mode === "prog") calc.progCommit();
                    else calc.basicCommit();
                }
                Keys.onEnterPressed: {
                    if (calc.mode === "prog") calc.progCommit();
                    else calc.basicCommit();
                }
                Keys.onPressed: function(ev) {
                    var ctrl = !!(ev.modifiers & Qt.ControlModifier);
                    var shift = !!(ev.modifiers & Qt.ShiftModifier);
                    var alt = !!(ev.modifiers & Qt.AltModifier);

                    if (ev.key === Qt.Key_Backspace) {
                        if (ctrl && shift) {
                            if (calc.mode === "prog") calc.progClearAll();
                            else calc.basicClearAll();
                        } else if (ctrl) {
                            if (calc.mode === "prog") calc.progClear();
                            else calc.basicClear();
                        } else {
                            if (calc.mode === "prog") calc.progBackspace();
                            else calc.basicBackspace();
                        }
                        ev.accepted = true;
                        return;
                    }
                    if (ev.key === Qt.Key_Delete) {
                        if (shift || ctrl) {
                            if (calc.mode === "prog") calc.progClearAll();
                            else calc.basicClearAll();
                        } else {
                            if (calc.mode === "prog") calc.progClear();
                            else calc.basicClear();
                        }
                        ev.accepted = true;
                        return;
                    }
                    if (ev.key === Qt.Key_Up) {
                        calc.historyStep(1, shift);
                        ev.accepted = true;
                        return;
                    }
                    if (ev.key === Qt.Key_Down) {
                        calc.historyStep(-1, shift);
                        ev.accepted = true;
                        return;
                    }
                    if (ev.key === Qt.Key_Insert && shift) {
                        calc.pasteFromClipboard(false);
                        ev.accepted = true;
                        return;
                    }
                    if (ctrl) {
                        if (ev.key === Qt.Key_C) {
                            calc.copyActiveResult();
                            ev.accepted = true;
                        } else if (ev.key === Qt.Key_V) {
                            calc.pasteFromClipboard(false);
                            ev.accepted = true;
                        } else if (ev.key === Qt.Key_U) {
                            if (calc.mode === "prog") calc.progClear();
                            else calc.basicClear();
                            ev.accepted = true;
                        } else if (ev.key === Qt.Key_L) {
                            if (calc.mode === "prog") calc.progClearAll();
                            else calc.basicClearAll();
                            ev.accepted = true;
                        } else if (ev.key === Qt.Key_P) {
                            calc.historyStep(1, shift);
                            ev.accepted = true;
                        } else if (ev.key === Qt.Key_N) {
                            calc.historyStep(-1, shift);
                            ev.accepted = true;
                        }
                        return;
                    }
                    if (alt) return;

                    var txt = ev.text || "";
                    if (calc.mode === "basic") {
                        if (txt.length === 1 && "0123456789.+-*/%^()".indexOf(txt) !== -1) {
                            calc.basicAppend(txt);
                            ev.accepted = true;
                        } else if (txt === "=") {
                            calc.basicCommit();
                            ev.accepted = true;
                        } else if (ev.key === Qt.Key_C) {
                            calc.basicClear();
                            ev.accepted = true;
                        }
                    } else {
                        var up = txt.toUpperCase();
                        if (up.length === 1 && "0123456789ABCDEF".indexOf(up) !== -1 && calc.progDigitAllowed(up)) {
                            calc.progPushDigit(up);
                            ev.accepted = true;
                        } else if (txt === "&" || txt === "|" || txt === "^" || txt === "+" || txt === "-" || txt === "*" || txt === "/" || txt === "%") {
                            calc.progPushOp(txt);
                            ev.accepted = true;
                        } else if (txt === "<") {
                            calc.progPushOp("<<");
                            ev.accepted = true;
                        } else if (txt === ">") {
                            calc.progPushOp(">>");
                            ev.accepted = true;
                        } else if (txt === "~") {
                            calc.progNot();
                            ev.accepted = true;
                        } else if (txt === "=") {
                            calc.progCommit();
                            ev.accepted = true;
                        }
                    }
                }

                // Pitch-black floating calculator surface (native Hyprland window)
                Rectangle {
                    id: calcCard
                    anchors.fill: parent
                    color: "#FF040406"
                    border.width: 1
                    border.color: "#1EFFFFFF"

                    // 1px top catchlight
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 1
                        color: "#18FFFFFF"
                        z: 2
                    }

                    // Ensure keyboard focus inside scene when clicking anywhere
                    MouseArea {
                        anchors.fill: parent
                        onPressed: function(ev) {
                            calcStage.forceActiveFocus();
                            ev.accepted = false;
                        }
                    }

                    ColumnLayout {
                        id: cardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 14
                        spacing: 10

                        // ── 1. HEADER: UNDERLINE MODE TABS + COPY ──
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 26
                            spacing: 14

                            Repeater {
                                model: [
                                    { id: "basic", label: "Basic" },
                                    { id: "prog",  label: "Prog" }
                                ]
                                delegate: Item {
                                    required property var modelData
                                    readonly property bool act: calc.mode === modelData.id
                                    implicitWidth: mLbl.implicitWidth + 4
                                    Layout.fillHeight: true

                                    Text {
                                        id: mLbl
                                        anchors.centerIn: parent
                                        anchors.verticalCenterOffset: -2
                                        text: modelData.label
                                        color: act ? calc.fgPrimary : (modeMa.containsMouse ? calc.fgPrimary : calc.fgMuted)
                                        font.family: calc.uiFont
                                        font.pixelSize: 12
                                        font.weight: act ? Font.DemiBold : Font.Normal
                                    }

                                    Rectangle {
                                        visible: act
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        height: 2
                                        color: calc.accentColor
                                    }

                                    MouseArea {
                                        id: modeMa
                                        anchors.fill: parent
                                        anchors.margins: -3
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: calc.mode = modelData.id
                                    }
                                }
                            }

                            // Native compositor drag handle (zero jitter via xdg_toplevel.move)
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.OpenHandCursor
                                    onPressed: {
                                        calcStage.forceActiveFocus();
                                        calcWin.startSystemMove();
                                    }
                                }
                            }

                            // Bit-width selector (only in Prog mode)
                            Row {
                                visible: calc.mode === "prog"
                                spacing: 4

                                Repeater {
                                    model: [64, 32, 16, 8]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool act: calc.progBits === modelData
                                        width: 24
                                        height: 20
                                        radius: calc.keyRadius
                                        color: act ? "#14FFFFFF" : (bwMa.containsMouse ? "#0AFFFFFF" : "transparent")
                                        border.width: act ? 1 : 0
                                        border.color: calc.accentColor

                                        Text {
                                            anchors.centerIn: parent
                                            text: String(modelData)
                                            color: act ? calc.accentColor : calc.fgMuted
                                            font.family: calc.monoFont
                                            font.pixelSize: 10
                                            font.bold: act
                                        }

                                        MouseArea {
                                            id: bwMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: calc.setProgBits(modelData)
                                        }
                                    }
                                }
                            }

                            // Copy hairline button
                            Rectangle {
                                Layout.preferredWidth: copyLbl.implicitWidth + 14
                                Layout.preferredHeight: 22
                                radius: calc.keyRadius
                                color: copyMa.containsMouse ? calc.keyHover : calc.keyBg
                                border.width: 1
                                border.color: calc.copiedFlash ? calc.accentColor : "#1AFFFFFF"

                                Text {
                                    id: copyLbl
                                    anchors.centerIn: parent
                                    text: calc.copiedFlash ? "Copied" : "Copy"
                                    color: calc.copiedFlash ? calc.accentColor : (copyMa.containsMouse ? calc.fgPrimary : calc.fgMuted)
                                    font.family: calc.monoFont
                                    font.pixelSize: 10
                                    font.bold: calc.copiedFlash
                                }

                                MouseArea {
                                    id: copyMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: calc.copyActiveResult()
                                }
                            }

                            // Close button
                            Rectangle {
                                Layout.preferredWidth: 22
                                Layout.preferredHeight: 22
                                radius: calc.keyRadius
                                color: closeMa.containsMouse ? "#18FFFFFF" : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "×"
                                    color: closeMa.containsMouse ? calc.fgPrimary : calc.fgMuted
                                    font.family: calc.monoFont
                                    font.pixelSize: 13
                                }

                                MouseArea {
                                    id: closeMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: calc.close()
                                }
                            }
                        }

                        // Hairline divider
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: "#14FFFFFF"
                        }

                        // ── 2. DISPLAY WELL (HISTORY TAPE + EXPRESSION + RESULT) ──
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: dispCol.implicitHeight + 20
                            radius: calc.keyRadius
                            color: calc.keyBg
                            border.width: 1
                            border.color: "#16FFFFFF"

                            ColumnLayout {
                                id: dispCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 10
                                spacing: 4

                                // Compact recent history (3-row sliding window over up to 50 entries; oldest on top, newest at bottom)
                                Repeater {
                                    model: calc.mode === "prog"
                                        ? calc.visibleHistory(calc.progHistory, calc.progHistIdx)
                                        : calc.visibleHistory(calc.basicHistory, calc.basicHistIdx)
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool isSel: modelData.histIdx === (calc.mode === "prog" ? calc.progHistIdx : calc.basicHistIdx)
                                        Layout.fillWidth: true
                                        implicitHeight: histRow.implicitHeight + 2
                                        radius: 2
                                        color: isSel ? "#12FFFFFF" : "transparent"

                                        Rectangle {
                                            visible: isSel
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            width: 2
                                            color: calc.accentColor
                                        }

                                        RowLayout {
                                            id: histRow
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.leftMargin: isSel ? 6 : 0
                                            spacing: 8

                                            Text {
                                                Layout.fillWidth: true
                                                horizontalAlignment: Text.AlignRight
                                                text: modelData.item.expr + " ="
                                                color: isSel ? calc.fgPrimary : (exprHistMa.containsMouse ? calc.fgMuted : "#68FFFFFF")
                                                font.family: calc.monoFont
                                                font.pixelSize: 11
                                                elide: Text.ElideLeft

                                                MouseArea {
                                                    id: exprHistMa
                                                    anchors.fill: parent
                                                    anchors.margins: -2
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (calc.mode === "prog" && modelData.item.val) {
                                                            calc.progVal = calc.u64Mask(modelData.item.val, calc.progBits);
                                                            calc.progAcc = null;
                                                            calc.progOp = "";
                                                            calc.progExprLine = modelData.item.expr + " =";
                                                            calc.progFresh = false;
                                                            calc.progHistIdx = modelData.histIdx;
                                                        } else if (calc.mode === "basic") {
                                                            calc.basicExpr = modelData.item.rawExpr !== undefined ? modelData.item.rawExpr : modelData.item.result;
                                                            calc.basicJustEvaluated = false;
                                                            calc.basicHistIdx = modelData.histIdx;
                                                        }
                                                    }
                                                }
                                            }

                                            Text {
                                                text: modelData.item.result
                                                color: (isSel || histMa.containsMouse) ? calc.accentColor : calc.fgMuted
                                                font.family: calc.monoFont
                                                font.pixelSize: 11
                                                font.bold: true

                                                MouseArea {
                                                    id: histMa
                                                    anchors.fill: parent
                                                    anchors.margins: -3
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (calc.mode === "prog" && modelData.item.val) {
                                                            calc.progVal = calc.u64Mask(modelData.item.val, calc.progBits);
                                                            calc.progAcc = null;
                                                            calc.progOp = "";
                                                            calc.progExprLine = modelData.item.expr + " =";
                                                            calc.progFresh = false;
                                                            calc.progHistIdx = modelData.histIdx;
                                                        } else if (calc.mode === "basic") {
                                                            calc.basicExpr = modelData.item.result;
                                                            calc.basicJustEvaluated = false;
                                                            calc.basicHistIdx = modelData.histIdx;
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // Expression line (fixed height, high contrast, never shrinks/jumps while typing)
                                Text {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 24
                                    Layout.topMargin: (calc.mode === "prog" ? calc.progHistory.length : calc.basicHistory.length) > 0 ? 4 : 0
                                    verticalAlignment: Text.AlignVCenter
                                    horizontalAlignment: Text.AlignRight
                                    text: calc.mode === "prog"
                                        ? (calc.progExprLine !== "" ? calc.progExprLine : " ")
                                        : ((!calc.basicJustEvaluated && calc.basicExpr !== "") ? calc.prettyBasicExpr(calc.basicExpr) : " ")
                                    color: "#E2F4F1EA"
                                    font.family: calc.monoFont
                                    font.weight: Font.Medium
                                    font.pixelSize: {
                                        var len = text.length;
                                        if (len > 28) return 13;
                                        if (len > 21) return 15;
                                        return 18;
                                    }
                                    elide: Text.ElideLeft

                                    MouseArea {
                                        anchors.fill: parent
                                        acceptedButtons: Qt.MiddleButton
                                        onClicked: calc.pasteFromClipboard(true)
                                    }
                                }

                                // Primary tabular readout (fixed height, left-click copies, middle-click pastes)
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 36
                                    spacing: 8

                                    Text {
                                        visible: calc.mode === "basic" && !calc.basicJustEvaluated && calc.basicExpr !== "" && calc.basicHasOp
                                        Layout.alignment: Qt.AlignVCenter
                                        text: "="
                                        color: calc.basicLiveResult !== "" ? calc.accentColor : "#48F4F1EA"
                                        font.family: calc.monoFont
                                        font.pixelSize: 18
                                        font.bold: true
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                        horizontalAlignment: Text.AlignRight
                                        text: {
                                            if (calc.mode === "prog")
                                                return calc.u64Display(calc.progVal, calc.progBase);
                                            if (calc.basicExpr === "")
                                                return calc.basicAns;
                                            if (calc.basicLiveResult !== "")
                                                return calc.basicLiveResult;
                                            if (calc.basicPartialResult !== "")
                                                return calc.basicPartialResult;
                                            return "—";
                                        }
                                        color: (calc.mode === "basic" && calc.basicExpr !== "" && calc.basicLiveResult === "")
                                            ? "#58F4F1EA"
                                            : calc.fgPrimary
                                        font.family: calc.monoFont
                                        font.pixelSize: {
                                            var len = text.length;
                                            if (len > 20) return 16;
                                            if (len > 14) return 22;
                                            return 28;
                                        }
                                        font.bold: true
                                        elide: Text.ElideLeft

                                        MouseArea {
                                            anchors.fill: parent
                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: function(ev) {
                                                if (ev.button === Qt.MiddleButton) calc.pasteFromClipboard(true);
                                                else calc.copyActiveResult();
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ── 3. PROG MODE: LIVE 4-BASE SYNCHRONIZED READOUT ──
                        ColumnLayout {
                            visible: calc.mode === "prog"
                            Layout.fillWidth: true
                            spacing: 2

                            Repeater {
                                model: [
                                    { radix: 16, tag: "HEX" },
                                    { radix: 10, tag: "DEC" },
                                    { radix: 8,  tag: "OCT" },
                                    { radix: 2,  tag: "BIN" }
                                ]
                                delegate: Rectangle {
                                    id: baseRow
                                    required property var modelData
                                    readonly property bool act: calc.progBase === modelData.radix
                                    readonly property string shown: calc.u64Display(calc.progVal, modelData.radix)

                                    Layout.fillWidth: true
                                    implicitHeight: baseRow.modelData.radix === 2 && baseRow.shown.length > 34 ? 36 : 26
                                    radius: calc.keyRadius
                                    color: act ? "#12FFFFFF" : (bRowMa.containsMouse ? "#08FFFFFF" : "transparent")

                                    // 2px surgical theme accent mark on active base
                                    Rectangle {
                                        visible: baseRow.act
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.topMargin: 5
                                        anchors.bottomMargin: 5
                                        width: 2
                                        radius: 1
                                        color: calc.accentColor
                                    }

                                    MouseArea {
                                        id: bRowMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: calc.progBase = baseRow.modelData.radix
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 8
                                        spacing: 8

                                        Text {
                                            Layout.preferredWidth: 28
                                            text: baseRow.modelData.tag
                                            color: baseRow.act ? calc.accentColor : calc.fgMuted
                                            font.family: calc.monoFont
                                            font.pixelSize: 10
                                            font.bold: true
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignRight
                                            text: baseRow.shown
                                            color: baseRow.act ? calc.fgPrimary : "#B4F4F1EA"
                                            font.family: calc.monoFont
                                            font.pixelSize: baseRow.modelData.radix === 2 ? 10 : 11
                                            wrapMode: baseRow.modelData.radix === 2 ? Text.Wrap : Text.NoWrap
                                            elide: baseRow.modelData.radix === 2 ? Text.ElideNone : Text.ElideLeft
                                        }

                                        Text {
                                            opacity: bRowMa.containsMouse || bCpyMa.containsMouse ? 1.0 : 0.25
                                            text: "󰆏"
                                            color: bCpyMa.containsMouse ? calc.accentColor : calc.fgMuted
                                            font.family: calc.monoFont
                                            font.pixelSize: 11

                                            MouseArea {
                                                id: bCpyMa
                                                anchors.fill: parent
                                                anchors.margins: -5
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: calc.copyText(calc.progCopyString(calc.progVal, baseRow.modelData.radix))
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ── 4A. BASIC MODE KEYPAD (4 × 6) ──
                        GridLayout {
                            visible: calc.mode === "basic"
                            Layout.fillWidth: true
                            columns: 4
                            rowSpacing: 6
                            columnSpacing: 6

                            Repeater {
                                model: [
                                    { label: "C",   act: "clear", kind: "util" },
                                    { label: "(",   act: "(",     kind: "util" },
                                    { label: ")",   act: ")",     kind: "util" },
                                    { label: "⌫",   act: "bksp",  kind: "util" },

                                    { label: "xʸ",  act: "^",     kind: "op"   },
                                    { label: "%",   act: "%",     kind: "op"   },
                                    { label: "±",   act: "sign",  kind: "util" },
                                    { label: "÷",   act: "/",     kind: "op"   },

                                    { label: "7",   act: "7",     kind: "num"  },
                                    { label: "8",   act: "8",     kind: "num"  },
                                    { label: "9",   act: "9",     kind: "num"  },
                                    { label: "×",   act: "*",     kind: "op"   },

                                    { label: "4",   act: "4",     kind: "num"  },
                                    { label: "5",   act: "5",     kind: "num"  },
                                    { label: "6",   act: "6",     kind: "num"  },
                                    { label: "−",   act: "-",     kind: "op"   },

                                    { label: "1",   act: "1",     kind: "num"  },
                                    { label: "2",   act: "2",     kind: "num"  },
                                    { label: "3",   act: "3",     kind: "num"  },
                                    { label: "+",   act: "+",     kind: "op"   },

                                    { label: "Ans", act: "ans",   kind: "util" },
                                    { label: "0",   act: "0",     kind: "num"  },
                                    { label: ".",   act: ".",     kind: "num"  },
                                    { label: "=",   act: "eq",    kind: "eq"   }
                                ]

                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 42
                                    radius: calc.keyRadius
                                    color: {
                                        if (modelData.kind === "eq")
                                            return bkMa.containsMouse ? Qt.lighter(calc.accentColor, 1.12) : calc.accentColor;
                                        return bkMa.containsMouse ? calc.keyHover : calc.keyBg;
                                    }
                                    border.width: 1
                                    border.color: {
                                        if (modelData.kind === "eq") return calc.accentColor;
                                        return bkMa.containsMouse ? "#2CFFFFFF" : "#16FFFFFF";
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: {
                                            if (modelData.kind === "eq") return calc.fgOnAccent;
                                            if (modelData.kind === "op") return calc.accentColor;
                                            if (modelData.kind === "util") return calc.fgMuted;
                                            return calc.fgPrimary;
                                        }
                                        font.family: calc.monoFont
                                        font.pixelSize: modelData.label.length > 2 ? 11 : 15
                                        font.bold: modelData.kind === "eq" || modelData.kind === "op"
                                    }

                                    MouseArea {
                                        id: bkMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            var a = modelData.act;
                                            if (a === "clear") calc.basicClear();
                                            else if (a === "bksp") calc.basicBackspace();
                                            else if (a === "sign") calc.basicToggleSign();
                                            else if (a === "eq") calc.basicCommit();
                                            else if (a === "ans") calc.basicAppend(calc.basicAns);
                                            else calc.basicAppend(a);
                                        }
                                    }
                                }
                            }
                        }

                        // ── 4B. PROG MODE KEYPAD (5 × 6: HEX A–F + BITWISE + ARITHMETIC) ──
                        GridLayout {
                            visible: calc.mode === "prog"
                            Layout.fillWidth: true
                            columns: 5
                            rowSpacing: 5
                            columnSpacing: 5

                            Repeater {
                                model: [
                                    { label: "AND", act: "&",     kind: "bit"  },
                                    { label: "OR",  act: "|",     kind: "bit"  },
                                    { label: "XOR", act: "^",     kind: "bit"  },
                                    { label: "NOT", act: "not",   kind: "bit"  },
                                    { label: "CLR", act: "clear", kind: "util" },

                                    { label: "A",   act: "A",     kind: "dig"  },
                                    { label: "<<",  act: "<<",    kind: "bit"  },
                                    { label: ">>",  act: ">>",    kind: "bit"  },
                                    { label: "⌫",   act: "bksp",  kind: "util" },
                                    { label: "÷",   act: "/",     kind: "op"   },

                                    { label: "B",   act: "B",     kind: "dig"  },
                                    { label: "7",   act: "7",     kind: "dig"  },
                                    { label: "8",   act: "8",     kind: "dig"  },
                                    { label: "9",   act: "9",     kind: "dig"  },
                                    { label: "×",   act: "*",     kind: "op"   },

                                    { label: "C",   act: "C",     kind: "dig"  },
                                    { label: "4",   act: "4",     kind: "dig"  },
                                    { label: "5",   act: "5",     kind: "dig"  },
                                    { label: "6",   act: "6",     kind: "dig"  },
                                    { label: "−",   act: "-",     kind: "op"   },

                                    { label: "D",   act: "D",     kind: "dig"  },
                                    { label: "1",   act: "1",     kind: "dig"  },
                                    { label: "2",   act: "2",     kind: "dig"  },
                                    { label: "3",   act: "3",     kind: "dig"  },
                                    { label: "+",   act: "+",     kind: "op"   },

                                    { label: "E",   act: "E",     kind: "dig"  },
                                    { label: "F",   act: "F",     kind: "dig"  },
                                    { label: "0",   act: "0",     kind: "dig"  },
                                    { label: "%",   act: "%",     kind: "op"   },
                                    { label: "=",   act: "eq",    kind: "eq"   }
                                ]

                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool allowed: modelData.kind !== "dig" || calc.progDigitAllowed(modelData.act)
                                    readonly property bool opActive: (modelData.kind === "bit" || modelData.kind === "op") && calc.progOp === modelData.act

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 36
                                    radius: calc.keyRadius
                                    opacity: allowed ? 1.0 : 0.24
                                    color: {
                                        if (modelData.kind === "eq")
                                            return pkMa.containsMouse ? Qt.lighter(calc.accentColor, 1.12) : calc.accentColor;
                                        if (opActive) return "#14FFFFFF";
                                        return (allowed && pkMa.containsMouse) ? calc.keyHover : calc.keyBg;
                                    }
                                    border.width: 1
                                    border.color: {
                                        if (modelData.kind === "eq" || opActive) return calc.accentColor;
                                        return (allowed && pkMa.containsMouse) ? "#2CFFFFFF" : "#16FFFFFF";
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: {
                                            if (modelData.kind === "eq") return calc.fgOnAccent;
                                            if (modelData.kind === "op" || modelData.kind === "bit") return calc.accentColor;
                                            if (modelData.kind === "util") return calc.fgMuted;
                                            return calc.fgPrimary;
                                        }
                                        font.family: calc.monoFont
                                        font.pixelSize: modelData.label.length > 2 ? 10 : (modelData.label.length === 2 ? 12 : 14)
                                        font.bold: modelData.kind === "eq" || modelData.kind === "op" || modelData.kind === "bit"
                                    }

                                    MouseArea {
                                        id: pkMa
                                        anchors.fill: parent
                                        enabled: parent.allowed
                                        hoverEnabled: true
                                        cursorShape: parent.allowed ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            var a = modelData.act;
                                            if (modelData.kind === "dig") calc.progPushDigit(a);
                                            else if (a === "clear") calc.progClear();
                                            else if (a === "bksp") calc.progBackspace();
                                            else if (a === "not") calc.progNot();
                                            else if (a === "eq") calc.progCommit();
                                            else calc.progPushOp(a);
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
}
