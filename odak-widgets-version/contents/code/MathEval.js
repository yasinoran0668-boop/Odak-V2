.pragma library

// Safe recursive-descent arithmetic expression evaluator.
// Supports +, -, *, /, %, ^, parentheses, decimals, and unary +/-.
// Does NOT use eval() or Function().

function evaluate(input) {
    var src = String(input || "")
        .replace(/,/g, ".")
        .replace(/×/g, "*")
        .replace(/÷/g, "/")
        .replace(/−/g, "-")
        .replace(/\s+/g, "");

    if (src.length === 0) return { ok: true, value: "0" };
    if (src.length > 120) return { ok: false, error: "ERR" };
    if (!/^[0-9+\-*/%^().]+$/.test(src)) return { ok: false, error: "ERR" };

    var pos = 0;

    function peek() {
        return pos < src.length ? src.charAt(pos) : "";
    }

    function consume() {
        return src.charAt(pos++);
    }

    function parseExpression() {
        var left = parseTerm();
        while (peek() === "+" || peek() === "-") {
            var op = consume();
            var right = parseTerm();
            left = (op === "+") ? (left + right) : (left - right);
        }
        return left;
    }

    function parseTerm() {
        var left = parsePower();
        while (peek() === "*" || peek() === "/" || peek() === "%") {
            var op = consume();
            var right = parsePower();
            if (op === "*") left = left * right;
            else if (op === "/") {
                if (right === 0) throw new Error("DIV0");
                left = left / right;
            } else {
                if (right === 0) throw new Error("DIV0");
                left = left % right;
            }
        }
        return left;
    }

    function parsePower() {
        var base = parseUnary();
        if (peek() === "^") {
            consume();
            var exp = parsePower();
            base = Math.pow(base, exp);
        }
        return base;
    }

    function parseUnary() {
        if (peek() === "+") {
            consume();
            return parseUnary();
        }
        if (peek() === "-") {
            consume();
            return -parseUnary();
        }
        return parsePrimary();
    }

    function parsePrimary() {
        if (peek() === "(") {
            consume();
            var inner = parseExpression();
            if (peek() !== ")") throw new Error("PAREN");
            consume();
            return inner;
        }
        var start = pos;
        var seenDot = false;
        while (pos < src.length) {
            var ch = src.charAt(pos);
            if (ch >= "0" && ch <= "9") {
                pos++;
            } else if (ch === "." && !seenDot) {
                seenDot = true;
                pos++;
            } else {
                break;
            }
        }
        if (pos === start) throw new Error("SYN");
        var num = parseFloat(src.slice(start, pos));
        if (!isFinite(num)) throw new Error("NUM");
        return num;
    }

    try {
        var result = parseExpression();
        if (pos !== src.length || !isFinite(result)) {
            return { ok: false, error: "ERR" };
        }
        var rounded = Math.round(result * 1e10) / 1e10;
        var out = String(rounded);
        if (Math.abs(rounded) >= 1e12 || (rounded !== 0 && Math.abs(rounded) < 1e-6)) {
            out = rounded.toExponential(4);
        }
        return { ok: true, value: out };
    } catch (e) {
        return { ok: false, error: "ERR" };
    }
}
