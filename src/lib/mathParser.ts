/**
 * Safe recursive-descent mathematical expression evaluator (no eval / no Function).
 * Supports +, -, *, /, %, ^, !, parentheses, π, e, sqrt, cbrt, sin, cos, tan, log, ln, abs.
 */

export type AngleUnit = 'DEG' | 'RAD';

type TokenType = 'number' | 'op' | 'lparen' | 'rparen' | 'ident' | 'factorial';

interface Token {
  type: TokenType;
  value: string;
}

const CONSTANTS: Record<string, number> = {
  pi: Math.PI,
  π: Math.PI,
  e: Math.E,
};

function tokenize(expr: string): Token[] {
  const normalized = expr
    .replace(/×/g, '*')
    .replace(/÷/g, '/')
    .replace(/−/g, '-')
    .replace(/√/g, 'sqrt')
    .replace(/∛/g, 'cbrt')
    .replace(/,/g, '.')
    .trim();

  const tokens: Token[] = [];
  let i = 0;

  while (i < normalized.length) {
    const ch = normalized[i];
    if (/\s/.test(ch)) {
      i += 1;
      continue;
    }

    if (/[0-9.]/.test(ch)) {
      let numStr = '';
      let dotCount = 0;
      while (i < normalized.length && /[0-9.]/.test(normalized[i])) {
        if (normalized[i] === '.') {
          dotCount += 1;
          if (dotCount > 1) throw new Error('SYNTAX');
        }
        numStr += normalized[i];
        i += 1;
      }
      if (numStr === '.') throw new Error('SYNTAX');
      // Implicit multiplication: 2π, 2(3), 2sqrt(9)
      tokens.push({ type: 'number', value: numStr });
      if (i < normalized.length && (normalized[i] === '(' || /[a-zA-Zπ]/.test(normalized[i]))) {
        tokens.push({ type: 'op', value: '*' });
      }
      continue;
    }

    if (ch === '(') {
      tokens.push({ type: 'lparen', value: ch });
      i += 1;
      continue;
    }

    if (ch === ')') {
      tokens.push({ type: 'rparen', value: ch });
      i += 1;
      if (i < normalized.length && (/[0-9(a-zA-Zπ]/.test(normalized[i]))) {
        tokens.push({ type: 'op', value: '*' });
      }
      continue;
    }

    if (ch === '!') {
      tokens.push({ type: 'factorial', value: '!' });
      i += 1;
      continue;
    }

    if ('+-*/%^'.includes(ch)) {
      tokens.push({ type: 'op', value: ch });
      i += 1;
      continue;
    }

    if (/[a-zA-Zπ]/.test(ch)) {
      let ident = '';
      if (ch === 'π') {
        ident = 'π';
        i += 1;
      } else {
        while (i < normalized.length && /[a-zA-Z]/.test(normalized[i])) {
          ident += normalized[i];
          i += 1;
        }
      }
      tokens.push({ type: 'ident', value: ident.toLowerCase() });
      const lower = ident.toLowerCase();
      if (
        Object.prototype.hasOwnProperty.call(CONSTANTS, lower) &&
        i < normalized.length &&
        /[0-9(a-zA-Zπ]/.test(normalized[i])
      ) {
        tokens.push({ type: 'op', value: '*' });
      }
      continue;
    }

    throw new Error('SYNTAX');
  }

  return tokens;
}

function factorial(n: number): number {
  if (!Number.isFinite(n) || n < 0 || Math.floor(n) !== n || n > 170) {
    throw new Error('DOMAIN');
  }
  let res = 1;
  for (let i = 2; i <= n; i += 1) res *= i;
  return res;
}

export function evaluateExpression(raw: string, angleUnit: AngleUnit = 'DEG'): number {
  const tokens = tokenize(raw);
  if (tokens.length === 0) return 0;

  let pos = 0;
  const peek = () => tokens[pos];
  const consume = () => tokens[pos++];

  const toRad = (x: number) => (angleUnit === 'DEG' ? (x * Math.PI) / 180 : x);

  const applyFunc = (name: string, arg: number): number => {
    switch (name) {
      case 'sqrt':
        if (arg < 0) throw new Error('DOMAIN');
        return Math.sqrt(arg);
      case 'cbrt':
        return Math.cbrt(arg);
      case 'sin': {
        const v = Math.sin(toRad(arg));
        return Math.abs(v) < 1e-12 ? 0 : v;
      }
      case 'cos': {
        const v = Math.cos(toRad(arg));
        return Math.abs(v) < 1e-12 ? 0 : v;
      }
      case 'tan': {
        const r = toRad(arg);
        if (Math.abs(Math.cos(r)) < 1e-12) throw new Error('DOMAIN');
        const v = Math.tan(r);
        return Math.abs(v) < 1e-12 ? 0 : v;
      }
      case 'log':
        if (arg <= 0) throw new Error('DOMAIN');
        return Math.log10(arg);
      case 'ln':
        if (arg <= 0) throw new Error('DOMAIN');
        return Math.log(arg);
      case 'abs':
        return Math.abs(arg);
      default:
        throw new Error('SYNTAX');
    }
  };

  // expr := term (('+' | '-') term)*
  const parseExpr = (): number => {
    let val = parseTerm();
    while (peek()?.type === 'op' && (peek()!.value === '+' || peek()!.value === '-')) {
      const op = consume()!.value;
      const right = parseTerm();
      val = op === '+' ? val + right : val - right;
    }
    return val;
  };

  // term := unary (('*' | '/' | '%') unary)*
  const parseTerm = (): number => {
    let val = parseUnary();
    while (peek()?.type === 'op' && (peek()!.value === '*' || peek()!.value === '/' || peek()!.value === '%')) {
      const op = consume()!.value;
      const right = parseUnary();
      if (op === '*') val *= right;
      else if (op === '/') {
        if (right === 0) throw new Error('DIV_ZERO');
        val /= right;
      } else {
        if (right === 0) throw new Error('DIV_ZERO');
        val %= right;
      }
    }
    return val;
  };

  // unary := ('+' | '-') unary | power
  const parseUnary = (): number => {
    if (peek()?.type === 'op' && (peek()!.value === '+' || peek()!.value === '-')) {
      const op = consume()!.value;
      const v = parseUnary();
      return op === '-' ? -v : v;
    }
    return parsePower();
  };

  // power := postfix ('^' unary)? (right-associative)
  const parsePower = (): number => {
    const base = parsePostfix();
    if (peek()?.type === 'op' && peek()!.value === '^') {
      consume();
      const exp = parseUnary();
      const res = Math.pow(base, exp);
      if (!Number.isFinite(res)) throw new Error('OVERFLOW');
      return res;
    }
    return base;
  };

  // postfix := primary ('!')*
  const parsePostfix = (): number => {
    let val = parsePrimary();
    while (peek()?.type === 'factorial') {
      consume();
      val = factorial(val);
    }
    return val;
  };

  // primary := number | constant | func '(' expr ')' | '(' expr ')'
  const parsePrimary = (): number => {
    const tok = peek();
    if (!tok) throw new Error('SYNTAX');

    if (tok.type === 'number') {
      consume();
      const n = Number(tok.value);
      if (!Number.isFinite(n)) throw new Error('OVERFLOW');
      return n;
    }

    if (tok.type === 'lparen') {
      consume();
      const val = parseExpr();
      if (peek()?.type !== 'rparen') throw new Error('SYNTAX');
      consume();
      return val;
    }

    if (tok.type === 'ident') {
      consume();
      if (Object.prototype.hasOwnProperty.call(CONSTANTS, tok.value)) {
        return CONSTANTS[tok.value];
      }
      if (peek()?.type === 'lparen') {
        consume();
        const arg = parseExpr();
        if (peek()?.type !== 'rparen') throw new Error('SYNTAX');
        consume();
        return applyFunc(tok.value, arg);
      }
      // Allow unary function without parens, e.g., sqrt9 or sin30
      const arg = parseUnary();
      return applyFunc(tok.value, arg);
    }

    throw new Error('SYNTAX');
  };

  const result = parseExpr();
  if (pos < tokens.length) throw new Error('SYNTAX');
  if (!Number.isFinite(result)) throw new Error('OVERFLOW');

  // Round away floating point noise (e.g. 0.1 + 0.2 = 0.30000000000000004)
  return Number(result.toPrecision(12));
}

export function formatCalcNumber(value: number): string {
  if (!Number.isFinite(value)) return 'Error';
  if (Object.is(value, -0)) return '0';
  const abs = Math.abs(value);
  if (abs !== 0 && (abs >= 1e12 || abs < 1e-8)) {
    return value.toExponential(6).replace(/\.?0+e/, 'e');
  }
  return String(Number(value.toPrecision(12)));
}
