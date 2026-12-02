#include "kite/python.h"
#include <SDL3/SDL.h>
#include <setjmp.h>
#include <stdlib.h>

/* ---------------- tokenizer ---------------- */
typedef enum { T_NAME, T_NUM, T_STR, T_OP, T_NEWLINE, T_INDENT, T_DEDENT, T_EOF } ttype;
typedef struct { ttype t; char s[64]; char *str; int len; double num; int is_float, line; } tok;

typedef struct {
    tok *v;
    int n, cap;
    char err[200];
    int errline;
} toks;

static void tpush(toks *ts, tok t) {
    if (ts->n == ts->cap) {
        ts->cap = ts->cap ? ts->cap * 2 : 256;
        ts->v = SDL_realloc(ts->v, sizeof(tok) * (size_t)ts->cap);
    }
    ts->v[ts->n++] = t;
}

static tok mk(ttype t, const char *s, int line) {
    tok k;
    SDL_zero(k);
    k.t = t;
    k.line = line;
    if (s) SDL_strlcpy(k.s, s, sizeof k.s);
    return k;
}

static void tfree(toks *ts) {
    for (int i = 0; i < ts->n; i++) SDL_free(ts->v[i].str);
    SDL_free(ts->v);
}

static int tok_error(toks *ts, int line, const char *msg) {
    if (!ts->err[0]) {
        SDL_strlcpy(ts->err, msg, sizeof ts->err);
        ts->errline = line;
    }
    return -1;
}

static const char *ops3[] = {"//=", "**=", NULL};
static const char *ops2[] = {"==", "!=", "<=", ">=", "//", "**", "+=", "-=", "*=", "/=", "%=", "->", NULL};

static int tokenize_line(toks *ts, const char *p, const char *end, int line, int *depth);
static int g_open_line; /* line of the outermost unclosed bracket */

/* Read a string literal starting at p (quote char at p). Returns pointer after it, or NULL. */
static const char *read_string(toks *ts, const char *p, const char *end, int *line, char **out, int *len) {
    char q = *p;
    int triple = p + 2 < end && p[1] == q && p[2] == q;
    p += triple ? 3 : 1;
    char *buf = SDL_malloc((size_t)(end - p) + 1);
    int n = 0;
    while (p < end) {
        if (triple ? (p + 2 < end && p[0] == q && p[1] == q && p[2] == q) : *p == q) {
            buf[n] = 0;
            *out = buf;
            *len = n;
            return p + (triple ? 3 : 1);
        }
        if (*p == '\n') {
            if (!triple) break;
            (*line)++;
        }
        if (*p == '\\' && p + 1 < end) {
            p++;
            char c = *p == 'n' ? '\n' : *p == 't' ? '\t' : *p == '0' ? '\0' : *p;
            if (*p == '\n') { (*line)++; p++; continue; }
            buf[n++] = c;
            p++;
            continue;
        }
        buf[n++] = *p++;
    }
    SDL_free(buf);
    tok_error(ts, *line, "A text is missing its closing quote");
    return NULL;
}

/* f"a{x}b" becomes ( "a" + str(x) + "b" ) at token level. */
static int emit_fstring(toks *ts, const char *s, int len, int line) {
    tpush(ts, mk(T_OP, "(", line));
    tok lit = mk(T_STR, NULL, line);
    lit.str = SDL_malloc((size_t)len + 1);
    lit.len = 0;
    for (int i = 0; i < len; i++) {
        if (s[i] == '{' && i + 1 < len && s[i + 1] == '{') { lit.str[lit.len++] = '{'; i++; continue; }
        if (s[i] == '}' && i + 1 < len && s[i + 1] == '}') { lit.str[lit.len++] = '}'; i++; continue; }
        if (s[i] == '{') {
            int j = i + 1, d = 1;
            while (j < len && d) { if (s[j] == '{') d++; if (s[j] == '}') d--; j++; }
            if (d) { SDL_free(lit.str); return tok_error(ts, line, "A { in an f-string has no matching }"); }
            for (int k = i + 1; k < j - 1; k++)
                if (s[k] == ':' || s[k] == '!') { SDL_free(lit.str); return tok_error(ts, line, "Formats like {x:.2f} are not supported yet"); }
            lit.str[lit.len] = 0;
            tpush(ts, lit);
            tpush(ts, mk(T_OP, "+", line));
            tpush(ts, mk(T_NAME, "str", line));
            tpush(ts, mk(T_OP, "(", line));
            int depth = 1;
            if (tokenize_line(ts, s + i + 1, s + j - 1, line, &depth) < 0) return -1;
            tpush(ts, mk(T_OP, ")", line));
            tpush(ts, mk(T_OP, "+", line));
            lit = mk(T_STR, NULL, line);
            lit.str = SDL_malloc((size_t)len + 1);
            lit.len = 0;
            i = j - 1;
            continue;
        }
        lit.str[lit.len++] = s[i];
    }
    lit.str[lit.len] = 0;
    tpush(ts, lit);
    tpush(ts, mk(T_OP, ")", line));
    return 0;
}

/* Tokens of one logical piece of text (no indentation handling). */
static int tokenize_line(toks *ts, const char *p, const char *end, int line, int *depth) {
    while (p < end) {
        char c = *p;
        if (c == ' ' || c == '\t' || c == '\r') { p++; continue; }
        if (c == '#') { while (p < end && *p != '\n') p++; continue; }
        if (c == '\\' && p + 1 < end && p[1] == '\n') { p += 2; line++; continue; }
        if (c == '\n') {
            if (*depth == 0) tpush(ts, mk(T_NEWLINE, NULL, line));
            line++;
            p++;
            return (int)(end - p) < 0 ? 0 : 1;
        }
        if (SDL_isalpha(c) || c == '_') {
            const char *s = p;
            while (p < end && (SDL_isalnum(*p) || *p == '_')) p++;
            int n = (int)(p - s);
            if ((n == 1 && (*s == 'f' || *s == 'F')) && p < end && (*p == '"' || *p == '\'')) {
                char *str;
                int len;
                p = read_string(ts, p, end, &line, &str, &len);
                if (!p) return -1;
                int rc = emit_fstring(ts, str, len, line);
                SDL_free(str);
                if (rc < 0) return -1;
                continue;
            }
            if (n >= 63) return tok_error(ts, line, "That name is too long");
            tok t = mk(T_NAME, NULL, line);
            SDL_memcpy(t.s, s, (size_t)n);
            t.s[n] = 0;
            tpush(ts, t);
            continue;
        }
        if (SDL_isdigit(c) || (c == '.' && p + 1 < end && SDL_isdigit(p[1]))) {
            tok t = mk(T_NUM, NULL, line);
            char *e;
            if (c == '0' && p + 1 < end && (p[1] == 'x' || p[1] == 'X')) {
                t.num = (double)strtoll(p + 2, &e, 16);
            } else {
                t.num = SDL_strtod(p, &e);
                for (const char *q = p; q < e; q++) if (*q == '.' || *q == 'e' || *q == 'E') t.is_float = 1;
            }
            p = e;
            tpush(ts, t);
            continue;
        }
        if (c == '"' || c == '\'') {
            tok t = mk(T_STR, NULL, line);
            p = read_string(ts, p, end, &line, &t.str, &t.len);
            if (!p) return -1;
            tpush(ts, t);
            continue;
        }
        const char **tables[2] = {ops3, ops2};
        int matched = 0;
        for (int k = 0; k < 2 && !matched; k++)
            for (int i = 0; tables[k][i]; i++) {
                size_t n = SDL_strlen(tables[k][i]);
                if ((size_t)(end - p) >= n && SDL_strncmp(p, tables[k][i], n) == 0) {
                    tpush(ts, mk(T_OP, tables[k][i], line));
                    p += n;
                    matched = 1;
                    break;
                }
            }
        if (matched) continue;
        if (SDL_strchr("()[]{}:,.+-*/%<>=;", c)) {
            char s[2] = {c, 0};
            if (c == '(' || c == '[' || c == '{') { if ((*depth)++ == 0) g_open_line = line; }
            if (c == ')' || c == ']' || c == '}') (*depth)--;
            tpush(ts, mk(T_OP, s, line));
            p++;
            continue;
        }
        char msg[64];
        SDL_snprintf(msg, sizeof msg, "I don't understand the character '%c'", c);
        return tok_error(ts, line, msg);
    }
    return 0;
}

static int tokenize(toks *ts, const char *src) {
    int indents[64] = {0}, ni = 1, line = 1, depth = 0;
    const char *p = src;
    while (*p) {
        /* measure indentation at the start of a physical line */
        int col = 0;
        const char *s = p;
        while (*s == ' ' || *s == '\t') { col += *s == '\t' ? 4 : 1; s++; }
        if (*s == '\n' || *s == '#' || *s == '\r' || !*s) { /* blank or comment line */
            while (*s && *s != '\n') s++;
            if (*s) s++;
            p = s;
            line++;
            continue;
        }
        if (depth == 0) {
            if (col > indents[ni - 1]) {
                if (ni == 64) return tok_error(ts, line, "Too deeply indented");
                indents[ni++] = col;
                tpush(ts, mk(T_INDENT, NULL, line));
            }
            while (col < indents[ni - 1]) {
                ni--;
                tpush(ts, mk(T_DEDENT, NULL, line));
            }
            if (col != indents[ni - 1]) return tok_error(ts, line, "The indentation doesn't match any earlier line");
        }
        /* find the end of this logical line (strings may span lines) */
        const char *e = s;
        int inq = 0, triple = 0;
        char q = 0;
        while (*e) {
            if (inq) {
                if (*e == '\\' && e[1]) { e += 2; continue; }
                if (triple ? (e[0] == q && e[1] == q && e[2] == q) : *e == q) { e += triple ? 3 : 1; inq = 0; continue; }
                if (*e == '\n' && !triple) break;
                e++;
                continue;
            }
            if (*e == '"' || *e == '\'') { q = *e; triple = e[1] == q && e[2] == q; inq = 1; e += triple ? 3 : 1; continue; }
            if (*e == '#') { while (*e && *e != '\n') e++; continue; }
            if (*e == '\n') { e++; break; }
            e++;
        }
        int before = depth;
        (void)before;
        if (tokenize_line(ts, s, e, line, &depth) < 0) return -1;
        for (const char *c = s; c < e; c++) if (*c == '\n') line++;
        if (e == s || e[-1] != '\n') { if (depth == 0) tpush(ts, mk(T_NEWLINE, NULL, line)); }
        if (depth < 0) return tok_error(ts, line, "There is a ) ] or } without its opening partner");
        p = e;
    }
    if (depth > 0) return tok_error(ts, g_open_line, "A ( [ or { is never closed");
    while (ni > 1) { ni--; tpush(ts, mk(T_DEDENT, NULL, line)); }
    tpush(ts, mk(T_EOF, NULL, line));
    return 0;
}

/* ---------------- compiler ---------------- */
typedef enum { D_NONE, D_REG, D_LOCAL, D_GLOBAL, D_INDEX, D_ATTR } dkind;
typedef struct { dkind k; int a, b; } desc; /* REG/LOCAL: a = reg; GLOBAL: a = const; INDEX: a obj, b key; ATTR: a obj, b const */

typedef struct {
    int breaks[64], nbreaks, cont_target, has_loop;
} loopinfo;

typedef struct {
    kvm *vm;
    toks *ts;
    int pos, proto, in_func;
    char locals[200][32];
    int nlocals;
    char globals[64][32];
    int nglobals;
    int freereg, maxreg;
    loopinfo *loop;
    jmp_buf jb;
    char *err;
    int errsz, *errline;
} C;

static tok *cur(C *c) { return &c->ts->v[c->pos]; }
static tok *peekn(C *c, int n) { int i = c->pos + n; return &c->ts->v[i < c->ts->n ? i : c->ts->n - 1]; }

static void fail(C *c, const char *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    SDL_vsnprintf(c->err, (size_t)c->errsz, fmt, ap);
    va_end(ap);
    *c->errline = cur(c)->line;
    longjmp(c->jb, 1);
}

static int is_op(tok *t, const char *s) { return t->t == T_OP && SDL_strcmp(t->s, s) == 0; }
static int is_kw(tok *t, const char *s) { return t->t == T_NAME && SDL_strcmp(t->s, s) == 0; }
static int accept(C *c, const char *s) { if (is_op(cur(c), s) || is_kw(cur(c), s)) { c->pos++; return 1; } return 0; }
static void expect(C *c, const char *s, const char *what) { if (!accept(c, s)) fail(c, "Expected %s here", what); }

static const char *reserved[] = {"if", "elif", "else", "while", "for", "in", "def", "return", "and", "or", "not",
                                 "True", "False", "None", "break", "continue", "pass", "global", "import", "from",
                                 "is", "class", "lambda", "try", "except", "with", "yield", "del", NULL};
static int is_reserved(const char *s) {
    for (int i = 0; reserved[i]; i++) if (SDL_strcmp(s, reserved[i]) == 0) return 1;
    return 0;
}

static int line(C *c) { return cur(c)->line; }
static int emit(C *c, uint32_t ins) { return kvm_emit(c->vm, c->proto, ins, line(c)); }
static int here(C *c) { return c->vm->protos[c->proto].ncode; }

static int alloc(C *c) {
    if (c->freereg >= 250) fail(c, "This function is too big (too many values at once)");
    int r = c->freereg++;
    if (c->freereg > c->maxreg) c->maxreg = c->freereg;
    return r;
}

static int kconst(C *c, kv v) {
    int k = kvm_const(c->vm, c->proto, v);
    if (k > 0xFFFF) fail(c, "This program has too many constants");
    return k;
}
static int kname(C *c, const char *s) { return kconst(c, kvm_str(c->vm, s)); }

static void patch(C *c, int at, int target) {
    uint32_t *code = c->vm->protos[c->proto].code;
    int off = target - (at + 1);
    code[at] = (code[at] & 0xFFFF) | (uint32_t)(off + 32767) << 16;
}
static int jump(C *c, kop op, int reg) { return emit(c, K_ABX(op, reg, 32767)); }

static int find_local(C *c, const char *name) {
    for (int i = 0; i < c->nlocals; i++) if (SDL_strcmp(c->locals[i], name) == 0) return i;
    return -1;
}

static void discharge(C *c, desc d, int dst) {
    switch (d.k) {
    case D_REG: case D_LOCAL: if (d.a != dst) emit(c, K_ABC(OP_MOVE, dst, d.a, 0)); break;
    case D_GLOBAL: emit(c, K_ABX(OP_GETG, dst, d.a)); break;
    case D_INDEX: emit(c, K_ABC(OP_GETI, dst, d.a, d.b)); break;
    case D_ATTR: emit(c, K_ABC(OP_GETATTR, dst, d.a, d.b)); break;
    default: break;
    }
}

static void store(C *c, desc d, int src) {
    switch (d.k) {
    case D_LOCAL: if (d.a != src) emit(c, K_ABC(OP_MOVE, d.a, src, 0)); break;
    case D_GLOBAL: emit(c, K_ABX(OP_SETG, src, d.a)); break;
    case D_INDEX: emit(c, K_ABC(OP_SETI, d.a, d.b, src)); break;
    case D_ATTR: emit(c, K_ABC(OP_SETATTR, d.a, d.b, src)); break;
    default: fail(c, "You can't assign to this");
    }
}

static desc name_desc(C *c, const char *name) {
    int l = c->in_func ? find_local(c, name) : -1;
    if (l >= 0) return (desc){D_LOCAL, l, 0};
    return (desc){D_GLOBAL, kname(c, name), 0};
}

static void expr(C *c, int dst);

/* Comma-separated expressions into consecutive fresh registers until `close`; returns count. */
static int expr_list(C *c, const char *close) {
    int n = 0;
    while (!is_op(cur(c), close)) {
        int r = alloc(c);
        expr(c, r);
        n++;
        if (!accept(c, ",")) break;
    }
    expect(c, close, close);
    return n;
}

static desc atom(C *c) {
    tok *t = cur(c);
    if (t->t == T_NUM) {
        c->pos++;
        int r = alloc(c);
        emit(c, K_ABX(OP_LOADK, r, kconst(c, t->is_float ? kv_float(t->num) : kv_int((int64_t)t->num))));
        return (desc){D_REG, r, 0};
    }
    if (t->t == T_STR) {
        /* adjacent string literals join */
        char *s = SDL_strdup(t->str);
        c->pos++;
        while (cur(c)->t == T_STR) {
            char *j;
            SDL_asprintf(&j, "%s%s", s, cur(c)->str);
            SDL_free(s);
            s = j;
            c->pos++;
        }
        int r = alloc(c);
        emit(c, K_ABX(OP_LOADK, r, kname(c, s)));
        SDL_free(s);
        return (desc){D_REG, r, 0};
    }
    if (t->t == T_NAME) {
        if (is_kw(t, "True") || is_kw(t, "False")) {
            c->pos++;
            int r = alloc(c);
            emit(c, K_ABC(OP_LOADBOOL, r, is_kw(t, "True"), 0));
            return (desc){D_REG, r, 0};
        }
        if (is_kw(t, "None")) {
            c->pos++;
            int r = alloc(c);
            emit(c, K_ABC(OP_LOADNIL, r, 0, 0));
            return (desc){D_REG, r, 0};
        }
        if (is_kw(t, "lambda")) fail(c, "lambda is not supported in KITE Python yet; use def");
        if (is_reserved(t->s)) fail(c, "'%s' can't be used here", t->s);
        c->pos++;
        return name_desc(c, t->s);
    }
    if (accept(c, "(")) {
        int r = alloc(c);
        if (accept(c, ")")) { emit(c, K_ABC(OP_NEWLIST, r, r, 0)); return (desc){D_REG, r, 0}; }
        expr(c, r);
        if (accept(c, ",")) { /* tuple -> list */
            int mark = c->freereg;
            int first = alloc(c);
            emit(c, K_ABC(OP_MOVE, first, r, 0));
            int n = 1 + expr_list(c, ")");
            emit(c, K_ABC(OP_NEWLIST, r, first, n));
            c->freereg = mark;
            return (desc){D_REG, r, 0};
        }
        expect(c, ")", ")");
        return (desc){D_REG, r, 0};
    }
    if (accept(c, "[")) {
        int r = alloc(c), mark = c->freereg;
        int first = c->freereg;
        if (cur(c)->t != T_OP || !is_op(cur(c), "]")) {
            int probe = c->pos;
            int depth = 0;
            for (int i = probe; i < c->ts->n; i++) { /* comprehension? */
                tok *k = &c->ts->v[i];
                if (is_op(k, "[") || is_op(k, "(") || is_op(k, "{")) depth++;
                if (is_op(k, "]") || is_op(k, ")") || is_op(k, "}")) { if (!depth) break; depth--; }
                if (!depth && is_kw(k, "for")) fail(c, "List comprehensions are not supported yet; use a for loop");
            }
        }
        int n = expr_list(c, "]");
        if (n > 255) fail(c, "That list is too long to write at once");
        emit(c, K_ABC(OP_NEWLIST, r, first, n));
        c->freereg = mark;
        return (desc){D_REG, r, 0};
    }
    if (accept(c, "{")) {
        int r = alloc(c), mark = c->freereg, first = c->freereg, n = 0;
        while (!is_op(cur(c), "}")) {
            int k = alloc(c);
            expr(c, k);
            expect(c, ":", "':' between key and value");
            int v = alloc(c);
            expr(c, v);
            n++;
            if (!accept(c, ",")) break;
        }
        expect(c, "}", "}");
        if (n > 120) fail(c, "That dictionary is too long to write at once");
        emit(c, K_ABC(OP_NEWDICT, r, first, n));
        c->freereg = mark;
        return (desc){D_REG, r, 0};
    }
    if (t->t == T_EOF || t->t == T_NEWLINE) fail(c, "The line ends too early");
    fail(c, "I didn't expect '%s' here", t->t == T_OP ? t->s : "this");
    return (desc){D_NONE, 0, 0};
}

/* Make sure a descriptor lives in a register that we may use as an object for the next trailer. */
static int to_reg(C *c, desc d) {
    if (d.k == D_REG || d.k == D_LOCAL) return d.a;
    int r = alloc(c);
    discharge(c, d, r);
    return r;
}

static desc primary(C *c) {
    desc d = atom(c);
    for (;;) {
        if (accept(c, "(")) {
            int base = alloc(c);
            discharge(c, d, base);
            int mark = c->freereg, n = 0;
            while (!is_op(cur(c), ")")) {
                if (cur(c)->t == T_NAME && is_op(peekn(c, 1), "=")) fail(c, "Named arguments like %s=... are not supported yet", cur(c)->s);
                int r = alloc(c);
                expr(c, r);
                n++;
                if (!accept(c, ",")) break;
            }
            expect(c, ")", ")");
            emit(c, K_ABC(OP_CALL, base, n, 0));
            c->freereg = mark;
            d = (desc){D_REG, base, 0};
        } else if (accept(c, "[")) {
            int obj = to_reg(c, d), key = alloc(c);
            expr(c, key);
            if (is_op(cur(c), ":")) fail(c, "Slices like a[1:3] are not supported yet");
            expect(c, "]", "]");
            d = (desc){D_INDEX, obj, key};
        } else if (accept(c, ".")) {
            int obj = to_reg(c, d);
            if (cur(c)->t != T_NAME) fail(c, "Expected a name after '.'");
            int k = kname(c, cur(c)->s);
            if (k > 255) fail(c, "This program uses too many different names");
            c->pos++;
            d = (desc){D_ATTR, obj, k};
        } else {
            return d;
        }
    }
}

static void factor(C *c, int dst);
static void power(C *c, int dst) {
    int mark = c->freereg;
    desc d = primary(c);
    discharge(c, d, dst);
    c->freereg = mark;
    if (accept(c, "**")) {
        int r = alloc(c);
        factor(c, r);
        emit(c, K_ABC(OP_POW, dst, dst, r));
        c->freereg = mark;
    }
}

static void factor(C *c, int dst) {
    if (accept(c, "-")) { factor(c, dst); emit(c, K_ABC(OP_NEG, dst, dst, 0)); return; }
    if (accept(c, "+")) { factor(c, dst); return; }
    power(c, dst);
}

static void binary(C *c, int dst, int level);
static const struct { const char *op; kop code; int level; } binops[] = {
    {"*", OP_MUL, 1}, {"/", OP_DIV, 1}, {"//", OP_IDIV, 1}, {"%", OP_MOD, 1},
    {"+", OP_ADD, 2}, {"-", OP_SUB, 2}};

static void binary(C *c, int dst, int level) {
    if (level == 0) { factor(c, dst); return; }
    binary(c, dst, level - 1);
    for (;;) {
        int found = -1;
        for (size_t i = 0; i < SDL_arraysize(binops); i++)
            if (binops[i].level == level && is_op(cur(c), binops[i].op)) found = (int)i;
        if (found < 0) return;
        c->pos++;
        int mark = c->freereg, r = alloc(c);
        binary(c, r, level - 1);
        emit(c, K_ABC(binops[found].code, dst, dst, r));
        c->freereg = mark;
    }
}

static int compare_op(C *c, kop *op, int *negate) {
    static const struct { const char *s; kop op; } cmp[] = {{"==", OP_EQ}, {"!=", OP_NE}, {"<", OP_LT},
                                                         {"<=", OP_LE}, {">", OP_GT}, {">=", OP_GE}};
    *negate = 0;
    for (size_t i = 0; i < SDL_arraysize(cmp); i++)
        if (is_op(cur(c), cmp[i].s)) { c->pos++; *op = cmp[i].op; return 1; }
    if (is_kw(cur(c), "in")) { c->pos++; *op = OP_IN; return 1; }
    if (is_kw(cur(c), "not") && is_kw(peekn(c, 1), "in")) { c->pos += 2; *op = OP_IN; *negate = 1; return 1; }
    if (is_kw(cur(c), "is")) {
        c->pos++;
        *op = accept(c, "not") ? OP_NE : OP_EQ;
        return 1;
    }
    return 0;
}

static void comparison(C *c, int dst) {
    binary(c, dst, 2);
    kop op;
    int neg;
    if (!compare_op(c, &op, &neg)) return;
    int mark = c->freereg, rhs = alloc(c), res = alloc(c);
    int jumps[16], nj = 0;
    for (;;) {
        binary(c, rhs, 2);
        if (op == OP_IN) emit(c, K_ABC(OP_IN, res, dst, rhs));
        else emit(c, K_ABC(op, res, dst, rhs));
        if (neg) emit(c, K_ABC(OP_NOT, res, res, 0));
        if (!compare_op(c, &op, &neg)) break;
        if (nj == 16) fail(c, "That comparison chain is too long");
        jumps[nj++] = jump(c, OP_JZ, res);
        emit(c, K_ABC(OP_MOVE, dst, rhs, 0));
    }
    for (int i = 0; i < nj; i++) patch(c, jumps[i], here(c));
    emit(c, K_ABC(OP_MOVE, dst, res, 0));
    c->freereg = mark;
}

static void not_test(C *c, int dst) {
    if (accept(c, "not")) { not_test(c, dst); emit(c, K_ABC(OP_NOT, dst, dst, 0)); return; }
    comparison(c, dst);
}

static void and_test(C *c, int dst) {
    not_test(c, dst);
    while (accept(c, "and")) {
        int j = jump(c, OP_JZ, dst);
        not_test(c, dst);
        patch(c, j, here(c));
    }
}

static void or_test(C *c, int dst) {
    and_test(c, dst);
    while (accept(c, "or")) {
        int j = jump(c, OP_JNZ, dst);
        and_test(c, dst);
        patch(c, j, here(c));
    }
}

/* code[from, to) turns around so that code[mid, to) comes first (jumps are relative, so each part still works) */
static void rotate_code(C *c, int from, int mid, int to) {
    kproto *p = &c->vm->protos[c->proto];
    int n = to - from, k = mid - from;
    uint32_t *code = SDL_malloc(sizeof(uint32_t) * (size_t)n);
    int *lines = SDL_malloc(sizeof(int) * (size_t)n);
    for (int i = 0; i < n; i++) { code[i] = p->code[from + (i + k) % n]; lines[i] = p->lines[from + (i + k) % n]; }
    SDL_memcpy(p->code + from, code, sizeof(uint32_t) * (size_t)n);
    SDL_memcpy(p->lines + from, lines, sizeof(int) * (size_t)n);
    SDL_free(code);
    SDL_free(lines);
}

static void expr(C *c, int dst) {
    int start = here(c);
    or_test(c, dst);
    if (accept(c, "if")) { /* a if cond else b: the test runs first, then only a or only b */
        int mark = c->freereg, t = alloc(c), mid = here(c);
        or_test(c, t);
        int end = here(c);
        jump(c, OP_JZ, t);
        rotate_code(c, start, mid, end + 1); /* a, test, JZ  ->  test, JZ, a */
        int to_b = start + (end - mid), out = jump(c, OP_JMP, 0);
        patch(c, to_b, here(c));
        expect(c, "else", "else");
        expr(c, dst);
        patch(c, out, here(c));
        c->freereg = mark;
    }
}

/* ---------------- statements ---------------- */
static void block(C *c);
static void statement(C *c);

static int stmt_end(C *c) { return cur(c)->t == T_NEWLINE || cur(c)->t == T_EOF || is_op(cur(c), ";"); }

static void end_stmt(C *c) {
    if (cur(c)->t == T_NEWLINE) { c->pos++; return; }
    if (cur(c)->t == T_EOF || cur(c)->t == T_DEDENT) return;
    fail(c, "I didn't expect '%s' at the end of this line", cur(c)->t == T_OP || cur(c)->t == T_NAME ? cur(c)->s : "this");
}

/* Find a top-level '=' or augmented assignment in the current statement; returns its offset or -1. */
static int find_assign(C *c, int *aug) {
    int depth = 0;
    *aug = 0;
    for (int i = c->pos; i < c->ts->n; i++) {
        tok *t = &c->ts->v[i];
        if (t->t == T_NEWLINE || t->t == T_EOF || (is_op(t, ";") && !depth)) return -1;
        if (t->t != T_OP) continue;
        if (SDL_strchr("([{", t->s[0]) && !t->s[1]) depth++;
        if (SDL_strchr(")]}", t->s[0]) && !t->s[1]) depth--;
        if (depth) continue;
        if (!SDL_strcmp(t->s, "=")) return i;
        if (!SDL_strcmp(t->s, "+=") || !SDL_strcmp(t->s, "-=") || !SDL_strcmp(t->s, "*=") || !SDL_strcmp(t->s, "/=") ||
            !SDL_strcmp(t->s, "//=") || !SDL_strcmp(t->s, "%=") || !SDL_strcmp(t->s, "**=")) { *aug = 1; return i; }
    }
    return -1;
}

static desc target(C *c) {
    if (cur(c)->t == T_NAME && !is_reserved(cur(c)->s) && (is_op(peekn(c, 1), "=") || is_op(peekn(c, 1), ",") ||
        (peekn(c, 1)->t == T_OP && SDL_strlen(peekn(c, 1)->s) >= 2 && peekn(c, 1)->s[SDL_strlen(peekn(c, 1)->s) - 1] == '=' &&
         SDL_strcmp(peekn(c, 1)->s, "==") != 0) || is_kw(peekn(c, 1), "in"))) {
        desc d = name_desc(c, cur(c)->s);
        c->pos++;
        return d;
    }
    desc d = primary(c);
    if (d.k == D_REG) fail(c, "You can't assign to this");
    return d;
}

static void assignment(C *c, int aug) {
    int mark = c->freereg;
    desc targets[16];
    int nt = 0;
    do {
        if (nt == 16) fail(c, "Too many names on the left of =");
        targets[nt++] = target(c);
    } while (!aug && accept(c, ","));
    tok *op = cur(c);
    c->pos++;
    if (aug) {
        static const struct { const char *s; kop op; } augs[] = {{"+=", OP_ADD}, {"-=", OP_SUB}, {"*=", OP_MUL},
            {"/=", OP_DIV}, {"//=", OP_IDIV}, {"%=", OP_MOD}, {"**=", OP_POW}};
        kop code = OP_ADD;
        for (size_t i = 0; i < SDL_arraysize(augs); i++) if (!SDL_strcmp(op->s, augs[i].s)) code = augs[i].op;
        int cur_v = alloc(c), rhs = alloc(c);
        discharge(c, targets[0], cur_v);
        expr(c, rhs);
        emit(c, K_ABC(code, cur_v, cur_v, rhs));
        store(c, targets[0], cur_v);
        c->freereg = mark;
        return;
    }
    int first = c->freereg, n = 0;
    do {
        int r = alloc(c);
        expr(c, r);
        n++;
    } while (accept(c, ","));
    if (is_op(cur(c), "=")) fail(c, "Chained assignments like a = b = 1 are not supported yet");
    if (n == nt) {
        for (int i = 0; i < nt; i++) store(c, targets[i], first + i);
    } else if (n == 1 && nt > 1) {
        for (int i = 0; i < nt; i++) {
            int k = alloc(c), v = alloc(c);
            emit(c, K_ABX(OP_LOADK, k, kconst(c, kv_int(i))));
            emit(c, K_ABC(OP_GETI, v, first, k));
            store(c, targets[i], v);
        }
    } else if (nt == 1) {
        int l = alloc(c);
        emit(c, K_ABC(OP_NEWLIST, l, first, n));
        store(c, targets[0], l);
    } else {
        fail(c, "%d names on the left but %d values on the right", nt, n);
    }
    c->freereg = mark;
}

static void suite(C *c) {
    expect(c, ":", "':' at the end of this line");
    if (cur(c)->t == T_NEWLINE) {
        c->pos++;
        if (cur(c)->t != T_INDENT) fail(c, "The next line must be indented (moved to the right)");
        c->pos++;
        block(c);
        if (cur(c)->t == T_DEDENT) c->pos++;
    } else {
        statement(c); /* one-line body:  if x: y = 1 */
    }
}

static void block(C *c) {
    while (cur(c)->t != T_DEDENT && cur(c)->t != T_EOF) statement(c);
}

static void if_stmt(C *c) {
    int ends[64], ne = 0;
    for (;;) {
        int mark = c->freereg, t = alloc(c);
        expr(c, t);
        c->freereg = mark;
        int jf = jump(c, OP_JZ, t);
        suite(c);
        if (is_kw(cur(c), "elif") || is_kw(cur(c), "else")) {
            if (ne == 64) fail(c, "Too many elif branches");
            ends[ne++] = jump(c, OP_JMP, 0);
        }
        patch(c, jf, here(c));
        if (accept(c, "elif")) continue;
        if (accept(c, "else")) suite(c);
        break;
    }
    for (int i = 0; i < ne; i++) patch(c, ends[i], here(c));
}

static void loop_body(C *c, loopinfo *li, int cont) {
    loopinfo *saved = c->loop;
    li->cont_target = cont;
    c->loop = li;
    suite(c);
    c->loop = saved;
}

static void while_stmt(C *c) {
    loopinfo li = {0};
    int start = here(c), mark = c->freereg, t = alloc(c);
    expr(c, t);
    c->freereg = mark;
    int jexit = jump(c, OP_JZ, t);
    loop_body(c, &li, start);
    int back = jump(c, OP_JMP, 0);
    patch(c, back, start);
    patch(c, jexit, here(c));
    for (int i = 0; i < li.nbreaks; i++) patch(c, li.breaks[i], here(c));
}

static void for_stmt(C *c) {
    loopinfo li = {0};
    desc targets[8];
    int nt = 0;
    do {
        if (nt == 8) fail(c, "Too many loop variables");
        if (cur(c)->t != T_NAME || is_reserved(cur(c)->s)) fail(c, "Expected a variable name after 'for'");
        targets[nt++] = name_desc(c, cur(c)->s);
        c->pos++;
    } while (accept(c, ","));
    expect(c, "in", "'in'");
    int mark = c->freereg, it = alloc(c), flag = alloc(c), val = alloc(c);
    int src = alloc(c);
    expr(c, src);
    emit(c, K_ABC(OP_ITER, it, src, 0));
    c->freereg = src;
    int start = here(c);
    emit(c, K_ABC(OP_NEXT, val, it, flag));
    int jexit = jump(c, OP_JZ, flag);
    if (nt == 1) {
        store(c, targets[0], val);
    } else {
        for (int i = 0; i < nt; i++) {
            int k = alloc(c), v = alloc(c);
            emit(c, K_ABX(OP_LOADK, k, kconst(c, kv_int(i))));
            emit(c, K_ABC(OP_GETI, v, val, k));
            store(c, targets[i], v);
            c->freereg = src;
        }
    }
    loop_body(c, &li, start);
    patch(c, jump(c, OP_JMP, 0), start);
    patch(c, jexit, here(c));
    for (int i = 0; i < li.nbreaks; i++) patch(c, li.breaks[i], here(c));
    c->freereg = mark;
}

/* Names assigned anywhere in a function body (Python's local-variable rule). */
static void scan_locals(C *c, int start) {
    int depth = 0, at_start = 1, brackets = 0;
    for (int i = start; i < c->ts->n; i++) {
        tok *t = &c->ts->v[i];
        if (t->t == T_INDENT) { depth++; at_start = 1; continue; }
        if (t->t == T_DEDENT) { if (--depth <= 0) return; at_start = 1; continue; }
        if (t->t == T_NEWLINE) { at_start = 1; continue; }
        if (t->t == T_EOF) return;
        if (t->t == T_OP && SDL_strchr("([{", t->s[0]) && !t->s[1]) brackets++;
        if (t->t == T_OP && SDL_strchr(")]}", t->s[0]) && !t->s[1]) brackets--;
        if (is_op(t, ":") && !brackets) { at_start = 1; continue; }
        if (is_kw(t, "global")) {
            for (int j = i + 1; j < c->ts->n && c->ts->v[j].t == T_NAME; j += 2) {
                if (c->nglobals < 64) SDL_strlcpy(c->globals[c->nglobals++], c->ts->v[j].s, 32);
                if (!is_op(&c->ts->v[j + 1], ",")) break;
            }
        }
        int names[16], nn = 0, j = i;
        if (is_kw(t, "for")) j = i + 1;
        else if (!at_start) { continue; }
        while (j < c->ts->n && c->ts->v[j].t == T_NAME && !is_reserved(c->ts->v[j].s) && nn < 16) {
            names[nn++] = j;
            if (!is_op(&c->ts->v[j + 1], ",")) { j++; break; }
            j += 2;
        }
        tok *after = &c->ts->v[j < c->ts->n ? j : c->ts->n - 1];
        int assigns = is_kw(t, "for") ? is_kw(after, "in")
                                       : after->t == T_OP && after->s[SDL_strlen(after->s) - 1] == '=' && SDL_strcmp(after->s, "==") &&
                                         SDL_strcmp(after->s, "<=") && SDL_strcmp(after->s, ">=") && SDL_strcmp(after->s, "!=");
        if (assigns)
            for (int k = 0; k < nn; k++) {
                const char *nm = c->ts->v[names[k]].s;
                int global = 0;
                for (int g = 0; g < c->nglobals; g++) global |= !SDL_strcmp(c->globals[g], nm);
                if (!global && find_local(c, nm) < 0) {
                    if (c->nlocals == 200) fail(c, "Too many variables in this function");
                    SDL_strlcpy(c->locals[c->nlocals++], nm, 32);
                }
            }
        at_start = 0;
    }
}

static void def_stmt(C *c) {
    if (c->in_func) fail(c, "Functions inside functions are not supported yet");
    if (cur(c)->t != T_NAME || is_reserved(cur(c)->s)) fail(c, "Expected the function's name after 'def'");
    char name[32];
    SDL_strlcpy(name, cur(c)->s, sizeof name);
    int def_pos = c->pos;
    c->pos++;
    C saved = *c;
    int proto = kvm_add_proto(c->vm, name);
    c->proto = proto;
    c->in_func = 1;
    c->nlocals = c->nglobals = 0;
    c->loop = NULL;
    expect(c, "(", "'(' after the function name");
    while (!is_op(cur(c), ")")) {
        if (cur(c)->t != T_NAME || is_reserved(cur(c)->s)) fail(c, "Expected a parameter name");
        if (is_op(peekn(c, 1), "=")) fail(c, "Default values for parameters are not supported yet");
        if (find_local(c, cur(c)->s) >= 0) fail(c, "The parameter '%s' appears twice", cur(c)->s);
        SDL_strlcpy(c->locals[c->nlocals++], cur(c)->s, 32);
        c->pos++;
        if (!accept(c, ",")) break;
    }
    expect(c, ")", ")");
    c->vm->protos[proto].nparams = c->nlocals;
    if (accept(c, "->")) fail(c, "Type hints are not supported yet");
    scan_locals(c, c->pos);
    c->freereg = c->maxreg = c->nlocals;
    suite(c);
    emit(c, K_ABC(OP_RET, 0, 0, 0));
    kproto *p = &c->vm->protos[proto];
    p->nregs = c->maxreg + 1;
    for (int i = 0; i < c->nlocals; i++) SDL_strlcpy(p->regnames[i], c->locals[i], 16);
    int pos = c->pos;
    *c = saved;
    c->pos = def_pos; /* so the CLOSURE is reported on the 'def' line */
    int r = alloc(c);
    emit(c, K_ABX(OP_CLOSURE, r, proto));
    emit(c, K_ABX(OP_SETG, r, kname(c, name)));
    c->pos = pos;
    c->freereg--;
}

static void simple_statement(C *c) {
    tok *t = cur(c);
    if (accept(c, "pass")) return;
    if (accept(c, "break") || accept(c, "continue")) {
        if (!c->loop) fail(c, "'%s' only works inside a loop", t->s);
        if (is_kw(t, "break")) {
            if (c->loop->nbreaks == 64) fail(c, "Too many breaks in one loop");
            c->loop->breaks[c->loop->nbreaks++] = jump(c, OP_JMP, 0);
        } else {
            patch(c, jump(c, OP_JMP, 0), c->loop->cont_target);
        }
        return;
    }
    if (accept(c, "return")) {
        if (!c->in_func) fail(c, "'return' only works inside a function");
        if (stmt_end(c)) { emit(c, K_ABC(OP_RET, 0, 0, 0)); return; }
        int mark = c->freereg, r = alloc(c);
        expr(c, r);
        emit(c, K_ABC(OP_RET, r, 1, 0));
        c->freereg = mark;
        return;
    }
    if (accept(c, "global")) {
        do {
            if (cur(c)->t != T_NAME) fail(c, "Expected a name after 'global'");
            c->pos++;
        } while (accept(c, ","));
        return;
    }
    if (accept(c, "import")) {
        if (cur(c)->t != T_NAME || (SDL_strcmp(cur(c)->s, "math") && SDL_strcmp(cur(c)->s, "random") && SDL_strcmp(cur(c)->s, "kite")))
            fail(c, "Only math, random and kite can be imported");
        c->pos++;
        return;
    }
    if (accept(c, "from")) {
        if (!is_kw(cur(c), "kite") && !is_kw(cur(c), "math") && !is_kw(cur(c), "random")) fail(c, "Only 'from kite import *' (or math/random) works here");
        c->pos++;
        expect(c, "import", "'import'");
        while (!stmt_end(c)) c->pos++;
        return;
    }
    static const char *unsupported[] = {"class", "try", "with", "yield", "del", "lambda", "async", "assert", "raise", NULL};
    for (int i = 0; unsupported[i]; i++)
        if (is_kw(t, unsupported[i])) fail(c, "'%s' is not supported in KITE Python yet", unsupported[i]);
    int aug, at = find_assign(c, &aug);
    if (at >= 0) { assignment(c, aug); return; }
    if (t->t == T_STR && (peekn(c, 1)->t == T_NEWLINE || peekn(c, 1)->t == T_EOF)) { c->pos++; return; } /* docstring */
    int mark = c->freereg, r = alloc(c);
    expr(c, r);
    c->freereg = mark;
}

static void statement(C *c) {
    if (cur(c)->t == T_INDENT) fail(c, "This line is indented but nothing above it needs a block");
    if (accept(c, "if")) { if_stmt(c); return; }
    if (accept(c, "while")) { while_stmt(c); return; }
    if (accept(c, "for")) { for_stmt(c); return; }
    if (accept(c, "def")) { def_stmt(c); return; }
    if (is_kw(cur(c), "elif") || is_kw(cur(c), "else")) fail(c, "'%s' without a matching 'if'", cur(c)->s);
    simple_statement(c);
    while (accept(c, ";")) { if (!stmt_end(c)) simple_statement(c); }
    end_stmt(c);
}

int kite_compile_python(kvm *vm, const char *src, char *err, int errsz, int *line) {
    toks ts = {0};
    *line = 0;
    if (tokenize(&ts, src) < 0) {
        SDL_strlcpy(err, ts.err, (size_t)errsz);
        *line = ts.errline;
        tfree(&ts);
        return -1;
    }
    C c;
    SDL_zero(c);
    c.vm = vm;
    c.ts = &ts;
    c.err = err;
    c.errsz = errsz;
    c.errline = line;
    c.proto = kvm_add_proto(vm, "main");
    int rc = 0;
    if (setjmp(c.jb) == 0) {
        while (cur(&c)->t != T_EOF) statement(&c);
        emit(&c, K_ABC(OP_RET, 0, 0, 0));
        vm->protos[c.proto].nregs = c.maxreg + 1;
        rc = c.proto;
    } else {
        rc = -1;
    }
    tfree(&ts);
    return rc;
}
