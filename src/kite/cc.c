#include "kite/cc.h"
#include <SDL3/SDL.h>
#include <setjmp.h>
#include <stdarg.h>
#include <stdlib.h>

/* KITE C: a safe subset of C99 compiled to KITE-16 bytecode.
   - int/char/bool/float/double, const char * strings, structs, enums, arrays (bounds-checked),
     pointers to structs only (p->x), #define constants, #include "kite.h".
   - Values: arrays and structs are KITE lists/objects; a struct pointer is the object itself,
     so `&ball` and `b->x` work like C. Copying a whole struct is not allowed (use a pointer).
   - int / and % truncate like C. */

/* ---------------- tokens ---------------- */
typedef enum { CT_NAME, CT_INT, CT_FLOAT, CT_STR, CT_OP, CT_EOF } ctt;
typedef struct { ctt t; char s[40]; char *str; double num; int line; } ctok;

typedef struct { char name[32]; ctok *v; int n; } cmacro;

/* ---------------- types ---------------- */
typedef enum { TY_VOID, TY_INT, TY_FLOAT, TY_BOOL, TY_STR, TY_STRUCT, TY_PTR, TY_NULL } tykind;
typedef struct { uint8_t k; int8_t nd; int16_t sid; int dim[3]; } cty; /* nd > 0: array of k/sid */

typedef struct { char name[32]; cty t; } cfield;
typedef struct { char name[32]; cfield f[32]; int nf, defined; } cstruct;
typedef struct { char name[32]; cty t; } ctypedef;

typedef enum { S_VAR, S_FUNC, S_CONST } skind;
typedef struct {
    char name[32];
    skind kind;
    cty t;               /* var type, or function return type */
    int64_t cval;        /* S_CONST */
    cty params[8];
    int nparams, defined, variadic; /* variadic: more arguments may follow (kite.h's spr(n, x, y, ...)) */
} csym;

typedef struct { char name[32]; int reg; cty t; } clocal;

typedef struct {
    int breaks[64], nbreaks, conts[64], nconts;
} cloop;

typedef enum { D_REG, D_LOCAL, D_GLOBAL, D_INDEX, D_ATTR } dkind;
typedef struct { dkind k; int a, b; cty t; } cval; /* lvalue or value in a register */

typedef struct {
    kvm *vm;
    const char *header;
    ctok *tk;
    int ntk, cap, pos;
    cmacro mac[128];
    int nmac;
    int included, open_ifs;
    cstruct st[32];
    int nst;
    ctypedef td[64];
    int ntd;
    csym sym[1024];
    int nsym;
    clocal loc[200];
    int nloc;
    int proto, freereg, maxreg, in_func;
    cty ret;
    cloop *loop;          /* innermost loop or switch (for break) */
    cloop *cont_loop;     /* innermost loop (for continue) */
    jmp_buf jb;
    char *err;
    int errsz, *errline;
} Cc;

static const cty T_VOID = {TY_VOID, 0, -1, {0}}, T_INT = {TY_INT, 0, -1, {0}}, T_FLOAT = {TY_FLOAT, 0, -1, {0}},
                 T_BOOL = {TY_BOOL, 0, -1, {0}}, T_STR = {TY_STR, 0, -1, {0}}, T_NULL = {TY_NULL, 0, -1, {0}};

static void fail(Cc *c, const char *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    SDL_vsnprintf(c->err, (size_t)c->errsz, fmt, ap);
    va_end(ap);
    *c->errline = c->pos < c->ntk ? c->tk[c->pos].line : 0;
    longjmp(c->jb, 1);
}

/* ---------------- lexer + tiny preprocessor ---------------- */
static void push(Cc *c, ctok t) {
    if (c->ntk == c->cap) {
        c->cap = c->cap ? c->cap * 2 : 512;
        c->tk = SDL_realloc(c->tk, sizeof(ctok) * (size_t)c->cap);
    }
    c->tk[c->ntk++] = t;
}

static cmacro *find_macro(Cc *c, const char *name) {
    for (int i = 0; i < c->nmac; i++) if (!SDL_strcmp(c->mac[i].name, name)) return &c->mac[i];
    return NULL;
}

static const char *ops3[] = {"<<=", ">>=", "...", NULL};
static const char *ops2[] = {"==", "!=", "<=", ">=", "&&", "||", "++", "--", "+=", "-=", "*=", "/=", "%=", "->", "<<", ">>",
                             "&=", "|=", "^=", NULL};

static void lex_fail(Cc *c, int line, const char *msg) {
    SDL_strlcpy(c->err, msg, (size_t)c->errsz);
    *c->errline = line;
    longjmp(c->jb, 1);
}

/* Lex one token at p; returns the pointer after it (t->t == CT_EOF at the end of the line/text). */
static const char *lex_one(Cc *c, const char *p, int *line, ctok *t, int stop_at_newline) {
    for (;;) {
        while (*p == ' ' || *p == '\t' || *p == '\r' || (*p == '\\' && p[1] == '\n')) p += *p == '\\' ? 2 : 1;
        if (p[0] == '/' && p[1] == '/') { while (*p && *p != '\n') p++; continue; }
        if (p[0] == '/' && p[1] == '*') {
            p += 2;
            while (*p && !(p[0] == '*' && p[1] == '/')) { if (*p == '\n') (*line)++; p++; }
            if (!*p) lex_fail(c, *line, "A /* comment is never closed with */");
            p += 2;
            continue;
        }
        if (*p == '\n' && !stop_at_newline) { (*line)++; p++; continue; }
        break;
    }
    SDL_zerop(t);
    t->line = *line;
    if (!*p || *p == '\n') { t->t = CT_EOF; return p; }
    if (SDL_isalpha(*p) || *p == '_') {
        int n = 0;
        while (SDL_isalnum(*p) || *p == '_') { if (n < 39) t->s[n++] = *p; p++; }
        t->t = CT_NAME;
        return p;
    }
    if (SDL_isdigit(*p) || (*p == '.' && SDL_isdigit(p[1]))) {
        char *end;
        if (p[0] == '0' && (p[1] == 'x' || p[1] == 'X')) {
            t->num = (double)strtoll(p, &end, 16);
            t->t = CT_INT;
        } else {
            t->num = strtod(p, &end);
            int is_float = 0;
            for (const char *q = p; q < end; q++) if (*q == '.' || *q == 'e' || *q == 'E') is_float = 1;
            t->t = is_float ? CT_FLOAT : CT_INT;
        }
        p = end;
        while (*p == 'f' || *p == 'F' || *p == 'u' || *p == 'U' || *p == 'l' || *p == 'L') { if (*p == 'f' || *p == 'F') t->t = CT_FLOAT; p++; }
        if (SDL_isalnum(*p)) lex_fail(c, *line, "This number has strange letters in it");
        return p;
    }
    if (*p == '"' || *p == '\'') {
        char q = *p++;
        char buf[512];
        int n = 0;
        while (*p && *p != q && *p != '\n') {
            char ch = *p++;
            if (ch == '\\' && *p) {
                ch = *p++;
                ch = ch == 'n' ? '\n' : ch == 't' ? '\t' : ch == '0' ? '\0' : ch;
            }
            if (n < 511) buf[n++] = ch;
        }
        if (*p != q) lex_fail(c, *line, q == '"' ? "A text is missing its closing \"" : "A character is missing its closing '");
        p++;
        buf[n] = 0;
        if (q == '\'') {
            if (n != 1) lex_fail(c, *line, "A character like 'a' holds exactly one letter");
            t->t = CT_INT;
            t->num = (unsigned char)buf[0];
        } else {
            t->t = CT_STR;
            t->str = SDL_strdup(buf);
        }
        return p;
    }
    t->t = CT_OP;
    for (int i = 0; ops3[i]; i++) if (!SDL_strncmp(p, ops3[i], 3)) { SDL_strlcpy(t->s, ops3[i], 4); return p + 3; }
    for (int i = 0; ops2[i]; i++) if (!SDL_strncmp(p, ops2[i], 2)) { SDL_strlcpy(t->s, ops2[i], 3); return p + 2; }
    if (!SDL_strchr("+-*/%=<>!&|^~?:;,.()[]{}", *p)) {
        char msg[64];
        SDL_snprintf(msg, sizeof msg, "I don't know the symbol '%c'", *p);
        lex_fail(c, *line, msg);
    }
    t->s[0] = *p;
    return p + 1;
}

static void lex(Cc *c, const char *src, int header);

/* A preprocessor line (p points after '#'). Returns pointer to the end of the line. */
static const char *directive(Cc *c, const char *p, int *line, int header, int *skip) {
    ctok d;
    p = lex_one(c, p, line, &d, 1);
    SDL_free(d.str); /* only the directive's name matters */
    if (*skip) {
        if (!SDL_strcmp(d.s, "ifndef") || !SDL_strcmp(d.s, "ifdef")) (*skip)++;
        else if (!SDL_strcmp(d.s, "endif") && --(*skip) == 0) c->open_ifs--;
        while (*p && *p != '\n') p++;
        return p;
    }
    if (!SDL_strcmp(d.s, "include")) {
        while (*p == ' ' || *p == '\t') p++;
        if (!SDL_strncmp(p, "\"kite.h\"", 8)) {
            if (!c->included && c->header) { c->included = 1; lex(c, c->header, 1); }
        } else if (SDL_strncmp(p, "<stdbool.h>", 11) && SDL_strncmp(p, "<stddef.h>", 10)) {
            lex_fail(c, *line, "Only #include \"kite.h\" works on the KITE-16");
        }
        while (*p && *p != '\n') p++;
        return p;
    }
    if (!SDL_strcmp(d.s, "define")) {
        ctok name;
        p = lex_one(c, p, line, &name, 1);
        SDL_free(name.str);
        if (name.t != CT_NAME) lex_fail(c, *line, "#define needs a name");
        if (*p == '(') lex_fail(c, *line, "#define with ( ) (macros with parameters) is not supported");
        if (c->nmac == 128) lex_fail(c, *line, "Too many #defines");
        cmacro *m = &c->mac[c->nmac++];
        SDL_zerop(m);
        SDL_strlcpy(m->name, name.s, sizeof m->name);
        for (;;) {
            ctok t;
            p = lex_one(c, p, line, &t, 1);
            if (t.t == CT_EOF) break;
            m->v = SDL_realloc(m->v, sizeof(ctok) * (size_t)(m->n + 1));
            m->v[m->n++] = t;
        }
        return p;
    }
    if (!SDL_strcmp(d.s, "ifndef") || !SDL_strcmp(d.s, "ifdef")) {
        ctok name;
        p = lex_one(c, p, line, &name, 1);
        SDL_free(name.str);
        int defined = find_macro(c, name.s) != NULL;
        if (defined == (d.s[2] == 'n')) *skip = 1;
        c->open_ifs++;
        return p;
    }
    if (!SDL_strcmp(d.s, "endif")) {
        if (!c->open_ifs) lex_fail(c, *line, "#endif without #ifndef");
        c->open_ifs--;
        return p;
    }
    (void)header;
    lex_fail(c, *line, "This # line is not supported on the KITE-16");
    return p;
}

static void lex(Cc *c, const char *src, int header) {
    const char *p = src;
    int line = 1, skip = 0, at_line_start = 1;
    int *lp = &line;
    while (*p) {
        while (*p == ' ' || *p == '\t' || *p == '\r') p++;
        if (*p == '\n') { line++; p++; at_line_start = 1; continue; }
        if (*p == '#' && at_line_start) {
            p = directive(c, p + 1, lp, header, &skip);
            continue;
        }
        at_line_start = 0;
        ctok t;
        const char *q = lex_one(c, p, lp, &t, 1);
        if (t.t == CT_EOF) { p = q; continue; }
        p = q;
        if (skip) { SDL_free(t.str); continue; }
        if (header) t.line = 0;
        cmacro *m = t.t == CT_NAME ? find_macro(c, t.s) : NULL;
        if (m) {
            for (int i = 0; i < m->n; i++) {
                ctok mt = m->v[i];
                mt.line = t.line;
                if (mt.str) mt.str = SDL_strdup(mt.str);
                push(c, mt);
            }
            continue;
        }
        push(c, t);
    }
    if (c->open_ifs && !header) lex_fail(c, line, "#ifndef without #endif");
}

/* ---------------- parser helpers ---------------- */
static ctok *cur(Cc *c) { return &c->tk[c->pos]; }
static ctok *peek(Cc *c, int n) { int i = c->pos + n; return &c->tk[i < c->ntk ? i : c->ntk - 1]; }
static int is_op(ctok *t, const char *s) { return t->t == CT_OP && !SDL_strcmp(t->s, s); }
static int is_name(ctok *t, const char *s) { return t->t == CT_NAME && !SDL_strcmp(t->s, s); }
static int accept(Cc *c, const char *s) {
    if (is_op(cur(c), s) || is_name(cur(c), s)) { c->pos++; return 1; }
    return 0;
}
static void expect(Cc *c, const char *s) { if (!accept(c, s)) fail(c, "Expected '%s' here", s); }

static int line_of(Cc *c) { return cur(c)->line; }
static int emit(Cc *c, uint32_t ins) { return kvm_emit(c->vm, c->proto, ins, line_of(c)); }
static int here(Cc *c) { return c->vm->protos[c->proto].ncode; }
static void patch(Cc *c, int at, int target) {
    uint32_t *code = c->vm->protos[c->proto].code;
    code[at] = (code[at] & 0xFFFF) | (uint32_t)(target - (at + 1) + 32767) << 16;
}
static int jump(Cc *c, kop op, int reg) { return emit(c, K_ABX(op, reg, 32767)); }
static int alloc(Cc *c) {
    if (c->freereg >= 250) fail(c, "This function is too big (too many values at once)");
    int r = c->freereg++;
    if (c->freereg > c->maxreg) c->maxreg = c->freereg;
    return r;
}
static int kconst(Cc *c, kv v) {
    int k = kvm_const(c->vm, c->proto, v);
    if (k > 0xFFFF) fail(c, "This program has too many constants");
    return k;
}
static int kname(Cc *c, const char *s) { return kconst(c, kvm_str(c->vm, s)); }
/* field names travel in an 8-bit slot of GETATTR/SETATTR */
static int kfield(Cc *c, const char *s) {
    int k = kname(c, s);
    if (k > 255) fail(c, "This program uses too many different names");
    return k;
}
static void loadk(Cc *c, int r, kv v) { emit(c, K_ABX(OP_LOADK, r, kconst(c, v))); }

static const char *ty_name(Cc *c, cty t) {
    static char bufs[2][64];
    static int which;
    char *buf = bufs[which ^= 1]; /* two names can appear in one message */
    const char *base = t.k == TY_INT ? "int" : t.k == TY_FLOAT ? "float" : t.k == TY_BOOL ? "bool" : t.k == TY_STR ? "text"
                     : t.k == TY_VOID ? "void" : t.k == TY_NULL ? "NULL" : t.k == TY_STRUCT ? "struct" : "pointer";
    if (t.k == TY_STRUCT || t.k == TY_PTR) SDL_snprintf(buf, 64, "%s %s%s", "struct", c->st[t.sid].name, t.k == TY_PTR ? " *" : "");
    else SDL_snprintf(buf, 64, "%s", base);
    if (t.nd) SDL_strlcat(buf, " array", 64);
    return buf;
}

static int is_num(cty t) { return !t.nd && (t.k == TY_INT || t.k == TY_FLOAT || t.k == TY_BOOL); }

/* ---------------- symbols ---------------- */
static csym *find_sym(Cc *c, const char *name) {
    for (int i = c->nsym - 1; i >= 0; i--) if (!SDL_strcmp(c->sym[i].name, name)) return &c->sym[i];
    return NULL;
}
static csym *add_sym(Cc *c, const char *name, skind k) {
    csym *s = find_sym(c, name);
    if (s) {
        if (s->kind != k) fail(c, "'%s' is already something else", name);
        return s;
    }
    if (c->nsym == 1024) fail(c, "Too many names in this program");
    s = &c->sym[c->nsym++];
    SDL_zerop(s);
    SDL_strlcpy(s->name, name, sizeof s->name);
    s->kind = k;
    return s;
}
static clocal *find_local(Cc *c, const char *name) {
    for (int i = c->nloc - 1; i >= 0; i--) if (!SDL_strcmp(c->loc[i].name, name)) return &c->loc[i];
    return NULL;
}
static int find_struct(Cc *c, const char *name, int create) {
    for (int i = 0; i < c->nst; i++) if (!SDL_strcmp(c->st[i].name, name)) return i;
    if (!create) fail(c, "I don't know struct %s", name);
    if (c->nst == 32) fail(c, "Too many structs");
    SDL_zerop(&c->st[c->nst]);
    SDL_strlcpy(c->st[c->nst].name, name, 32);
    return c->nst++;
}
static ctypedef *find_typedef(Cc *c, const char *name) {
    for (int i = 0; i < c->ntd; i++) if (!SDL_strcmp(c->td[i].name, name)) return &c->td[i];
    return NULL;
}

/* ---------------- types ---------------- */
static int64_t const_expr(Cc *c);
static void struct_body(Cc *c, int sid);

static int is_type_start(Cc *c, ctok *t) {
    static const char *kw[] = {"int", "char", "bool", "_Bool", "float", "double", "void", "struct", "const", "unsigned",
                               "signed", "short", "long", "enum", "static", NULL};
    if (t->t != CT_NAME) return 0;
    for (int i = 0; kw[i]; i++) if (!SDL_strcmp(t->s, kw[i])) return 1;
    return find_typedef(c, t->s) != NULL;
}

static void enum_body(Cc *c) {
    expect(c, "{");
    int64_t v = 0;
    while (!accept(c, "}")) {
        if (cur(c)->t != CT_NAME) fail(c, "Expected a name in the enum");
        csym *s = add_sym(c, cur(c)->s, S_CONST);
        c->pos++;
        if (accept(c, "=")) v = const_expr(c);
        s->t = T_INT;
        s->cval = v++;
        if (!accept(c, ",")) { expect(c, "}"); break; }
    }
}

/* Base type: int, float, struct name { ... }, typedef names... */
static cty base_type(Cc *c) {
    cty t = T_INT;
    int seen = 0;
    for (;;) {
        ctok *k = cur(c);
        if (accept(c, "const") || accept(c, "unsigned") || accept(c, "signed") || accept(c, "short") || accept(c, "long")) { seen = 1; continue; }
        if (is_name(k, "static")) fail(c, "'static' is not supported on the KITE-16");
        break;
    }
    ctok *k = cur(c);
    if (accept(c, "int")) t = T_INT;
    else if (accept(c, "char")) t = T_INT;
    else if (accept(c, "bool") || accept(c, "_Bool")) t = T_BOOL;
    else if (accept(c, "float") || accept(c, "double")) t = T_FLOAT;
    else if (accept(c, "void")) t = T_VOID;
    else if (accept(c, "enum")) {
        if (cur(c)->t == CT_NAME) c->pos++;
        if (is_op(cur(c), "{")) enum_body(c);
        t = T_INT;
    } else if (accept(c, "struct")) {
        if (cur(c)->t != CT_NAME) fail(c, "Give the struct a name: struct point { ... }");
        int sid = find_struct(c, cur(c)->s, 1);
        c->pos++;
        if (is_op(cur(c), "{")) struct_body(c, sid);
        t = (cty){TY_STRUCT, 0, (int16_t)sid, {0}};
    } else if (k->t == CT_NAME && find_typedef(c, k->s)) {
        t = find_typedef(c, k->s)->t;
        c->pos++;
    } else if (!seen) {
        fail(c, "Expected a type like int or float here");
    }
    while (accept(c, "const")) {}
    if (is_name(k, "char") && is_op(cur(c), "*")) { c->pos++; t = T_STR; while (accept(c, "const")) {} }
    return t;
}

/* Pointer stars after the base type. */
static cty stars(Cc *c, cty t) {
    while (accept(c, "*")) {
        if (t.k == TY_STRUCT) t.k = TY_PTR;
        else fail(c, "On the KITE-16 pointers only point to structs (struct name *p)");
        while (accept(c, "const")) {}
    }
    return t;
}

/* [N][M] after a name. allow_empty: the first size may be left out (filled from the initializer). */
static cty array_dims(Cc *c, cty t, int allow_empty) {
    while (accept(c, "[")) {
        if (t.nd == 3) fail(c, "Arrays can have at most 3 dimensions");
        int n = -1;
        if (!is_op(cur(c), "]")) {
            int64_t v = const_expr(c);
            if (v < 1 || v > 4096) fail(c, "Array sizes must be 1..4096");
            n = (int)v;
        } else if (!(allow_empty && t.nd == 0)) {
            fail(c, "This array needs a size like [10]");
        }
        expect(c, "]");
        t.dim[t.nd++] = n;
    }
    return t;
}

static void struct_body(Cc *c, int sid) {
    cstruct *s = &c->st[sid];
    if (s->defined) fail(c, "struct %s is defined twice", s->name);
    expect(c, "{");
    while (!accept(c, "}")) {
        cty bt = base_type(c);
        do {
            cty t = stars(c, bt);
            if (cur(c)->t != CT_NAME) fail(c, "Expected a field name");
            if (s->nf == 32) fail(c, "Too many fields in struct %s", s->name);
            cfield *f = &c->st[sid].f[c->st[sid].nf++];
            SDL_strlcpy(f->name, cur(c)->s, sizeof f->name);
            kname(c, f->name); /* early, so the globals' set-up finds it in its first 256 constants */
            c->pos++;
            f->t = array_dims(c, t, 0);
            if (f->t.k == TY_STRUCT && f->t.sid == sid) fail(c, "A struct can't contain itself (use a pointer)");
        } while (accept(c, ","));
        expect(c, ";");
    }
    c->st[sid].defined = 1;
}

/* ---------------- constant expressions (array sizes, enums, case labels) ---------------- */
static int64_t const_unary(Cc *c) {
    ctok *t = cur(c);
    if (accept(c, "-")) return -const_unary(c);
    if (accept(c, "+")) return const_unary(c);
    if (accept(c, "(")) {
        int64_t v = const_expr(c);
        expect(c, ")");
        return v;
    }
    if (t->t == CT_INT) { c->pos++; return (int64_t)t->num; }
    if (t->t == CT_NAME) {
        csym *s = find_sym(c, t->s);
        if (s && s->kind == S_CONST) { c->pos++; return s->cval; }
    }
    fail(c, "This must be a fixed whole number");
    return 0;
}
static int64_t const_term(Cc *c) {
    int64_t v = const_unary(c);
    for (;;) {
        if (accept(c, "*")) v *= const_unary(c);
        else if (accept(c, "/")) { int64_t d = const_unary(c); if (!d) fail(c, "Division by zero"); v /= d; }
        else return v;
    }
}
static int64_t const_expr(Cc *c) {
    int64_t v = const_term(c);
    for (;;) {
        if (accept(c, "+")) v += const_term(c);
        else if (accept(c, "-")) v -= const_term(c);
        else return v;
    }
}

/* ---------------- code generation for values ---------------- */
static void discharge(Cc *c, cval v, int dst) {
    switch (v.k) {
    case D_REG: case D_LOCAL: if (v.a != dst) emit(c, K_ABC(OP_MOVE, dst, v.a, 0)); break;
    case D_GLOBAL: emit(c, K_ABX(OP_GETG, dst, v.a)); break;
    case D_INDEX: emit(c, K_ABC(OP_GETI, dst, v.a, v.b)); break;
    case D_ATTR: emit(c, K_ABC(OP_GETATTR, dst, v.a, v.b)); break;
    }
}
static void store(Cc *c, cval v, int src) {
    switch (v.k) {
    case D_LOCAL: if (v.a != src) emit(c, K_ABC(OP_MOVE, v.a, src, 0)); break;
    case D_GLOBAL: emit(c, K_ABX(OP_SETG, src, v.a)); break;
    case D_INDEX: emit(c, K_ABC(OP_SETI, v.a, v.b, src)); break;
    case D_ATTR: emit(c, K_ABC(OP_SETATTR, v.a, v.b, src)); break;
    default: fail(c, "You can't assign to this");
    }
}
static int to_reg(Cc *c, cval v) {
    if (v.k == D_REG || v.k == D_LOCAL) return v.a;
    int r = alloc(c);
    discharge(c, v, r);
    return r;
}

/* Call a global native/function by name with the values in regs base+1..base+n; result in base. */
static void call_named(Cc *c, int base, const char *fn, int n) {
    emit(c, K_ABX(OP_GETG, base, kname(c, fn)));
    emit(c, K_ABC(OP_CALL, base, n, 0));
}

/* Convert the value in reg r from type `from` to `to` (C's implicit conversions). */
static void convert(Cc *c, int r, cty from, cty to, const char *what) {
    if (to.k == TY_VOID) fail(c, "void has no value");
    if (from.nd || to.nd) {
        if (from.nd != to.nd || from.k != to.k || from.sid != to.sid) fail(c, "%s: can't use %s as %s", what, ty_name(c, from), ty_name(c, to));
        return;
    }
    if (from.k == to.k && from.sid == to.sid) return;
    if (is_num(from) && is_num(to)) {
        if (to.k == TY_BOOL) { emit(c, K_ABC(OP_NOT, r, r, 0)); emit(c, K_ABC(OP_NOT, r, r, 0)); return; }
        if (to.k == TY_FLOAT && from.k == TY_FLOAT) return;
        int base = alloc(c);
        emit(c, K_ABC(OP_MOVE, base + 1 < 250 ? alloc(c) : base, r, 0));
        call_named(c, base, to.k == TY_FLOAT ? "float" : "int", 1);
        emit(c, K_ABC(OP_MOVE, r, base, 0));
        c->freereg = base;
        return;
    }
    if (from.k == TY_NULL && (to.k == TY_PTR || to.k == TY_STR)) return;
    if (from.k == TY_VOID) fail(c, "%s: this has no value (it is void)", what);
    fail(c, "%s: can't use %s as %s", what, ty_name(c, from), ty_name(c, to));
}

/* ---------------- expressions ---------------- */
static cty expr_to(Cc *c, int dst);
static cty assign_to(Cc *c, int dst);
static void make_default(Cc *c, int dst, cty t);

static cval field(Cc *c, int obj, cty t, int arrow) {
    if (arrow ? t.k != TY_PTR : t.k != TY_STRUCT) {
        if (t.k == TY_PTR) fail(c, "Use -> with a pointer: p->field");
        if (t.k == TY_STRUCT) fail(c, "Use . with a struct: s.field");
        fail(c, "Only structs have fields");
    }
    if (t.nd) fail(c, "Pick an element first: a[i].field");
    if (cur(c)->t != CT_NAME) fail(c, "Expected a field name");
    cstruct *s = &c->st[t.sid];
    for (int i = 0; i < s->nf; i++) {
        if (!SDL_strcmp(s->f[i].name, cur(c)->s)) {
            int k = kfield(c, cur(c)->s);
            c->pos++;
            return (cval){D_ATTR, obj, k, s->f[i].t};
        }
    }
    fail(c, "struct %s has no field '%s'", s->name, cur(c)->s);
    return (cval){0};
}

static cty call(Cc *c, csym *fn, int dst) {
    int base = alloc(c), n = 0;
    emit(c, K_ABX(OP_GETG, base, kname(c, fn->name)));
    while (!is_op(cur(c), ")")) {
        if (n == fn->nparams && !fn->variadic) fail(c, "%s() takes %d argument(s)", fn->name, fn->nparams);
        if (n == 8) fail(c, "Functions can have at most 8 arguments");
        int r = alloc(c);
        cty t = assign_to(c, r);
        if (n < fn->nparams) {
            if (fn->params[n].k == TY_STRUCT && !fn->params[n].nd) fail(c, "Pass structs with a pointer: &value");
            convert(c, r, t, fn->params[n], fn->name);
        } else if (!is_num(t) && t.k != TY_BOOL) {
            fail(c, "%s(): the extra values must be numbers or true/false", fn->name);
        }
        n++;
        if (!accept(c, ",")) break;
    }
    expect(c, ")");
    if (n < fn->nparams || (n > fn->nparams && !fn->variadic))
        fail(c, "%s() needs %d argument(s) but got %d", fn->name, fn->nparams, n);
    emit(c, K_ABC(OP_CALL, base, n, 0));
    if (base != dst) emit(c, K_ABC(OP_MOVE, dst, base, 0));
    c->freereg = base;
    return fn->t;
}

static cval postfix(Cc *c, cval v);

static cval primary(Cc *c) {
    ctok *t = cur(c);
    if (t->t == CT_INT || t->t == CT_FLOAT) {
        c->pos++;
        int r = alloc(c);
        loadk(c, r, t->t == CT_INT ? kv_int((int64_t)t->num) : kv_float(t->num));
        return (cval){D_REG, r, 0, t->t == CT_INT ? T_INT : T_FLOAT};
    }
    if (t->t == CT_STR) {
        char *s = SDL_strdup(t->str);
        c->pos++;
        while (cur(c)->t == CT_STR) { /* "a" "b" joins */
            char *j;
            SDL_asprintf(&j, "%s%s", s, cur(c)->str);
            SDL_free(s);
            s = j;
            c->pos++;
        }
        int r = alloc(c);
        emit(c, K_ABX(OP_LOADK, r, kname(c, s)));
        SDL_free(s);
        return (cval){D_REG, r, 0, T_STR};
    }
    if (accept(c, "(")) {
        if (is_type_start(c, cur(c))) {        /* cast */
            cty to = stars(c, base_type(c));
            expect(c, ")");
            cval v = postfix(c, primary(c));
            int r = alloc(c);
            discharge(c, v, r);
            if (!is_num(to) || !is_num(v.t)) fail(c, "Casts only work between numbers here");
            if (to.k == TY_INT && v.t.k == TY_FLOAT) convert(c, r, v.t, to, "cast");
            else if (to.k == TY_FLOAT) convert(c, r, v.t, to, "cast");
            return (cval){D_REG, r, 0, to};
        }
        int r = alloc(c);
        cty ty = expr_to(c, r);
        expect(c, ")");
        return (cval){D_REG, r, 0, ty};
    }
    if (t->t == CT_NAME) {
        if (is_name(t, "true") || is_name(t, "false")) {
            c->pos++;
            int r = alloc(c);
            emit(c, K_ABC(OP_LOADBOOL, r, is_name(t, "true"), 0));
            return (cval){D_REG, r, 0, T_BOOL};
        }
        if (is_name(t, "NULL")) {
            c->pos++;
            int r = alloc(c);
            emit(c, K_ABC(OP_LOADNIL, r, 0, 0));
            return (cval){D_REG, r, 0, T_NULL};
        }
        if (is_name(t, "sizeof")) fail(c, "sizeof is not supported on the KITE-16");
        clocal *l = find_local(c, t->s);
        if (l) { c->pos++; return (cval){D_LOCAL, l->reg, 0, l->t}; }
        csym *s = find_sym(c, t->s);
        if (!s) fail(c, "I don't know '%s' (declare it first%s)", t->s, c->included ? "" : ", or #include \"kite.h\"");
        c->pos++;
        if (s->kind == S_CONST) {
            int r = alloc(c);
            loadk(c, r, kv_int(s->cval));
            return (cval){D_REG, r, 0, T_INT};
        }
        if (s->kind == S_FUNC) {
            if (!accept(c, "(")) fail(c, "Call %s with ( )", s->name);
            int r = alloc(c);
            cty rt = call(c, s, r);
            return (cval){D_REG, r, 0, rt};
        }
        return (cval){D_GLOBAL, kname(c, s->name), 0, s->t};
    }
    if (t->t == CT_EOF) fail(c, "The program ends too early");
    fail(c, "I didn't expect '%s' here", t->t == CT_OP ? t->s : "this");
    return (cval){0};
}

static cval postfix(Cc *c, cval v) {
    for (;;) {
        if (accept(c, "[")) {
            if (!v.t.nd && v.t.k == TY_STR) { /* s[i] is a character code, 0 past the end like C's '\0' */
                int src = to_reg(c, v), base = alloc(c), sreg = alloc(c), key = alloc(c);
                emit(c, K_ABC(OP_MOVE, sreg, src, 0));
                cty it = expr_to(c, key);
                if (it.k != TY_INT && it.k != TY_BOOL) fail(c, "Text positions must be whole numbers");
                expect(c, "]");
                call_named(c, base, "_charat", 2);
                c->freereg = base + 1;
                v = (cval){D_REG, base, 0, T_INT};
                continue;
            }
            if (!v.t.nd) fail(c, "Only arrays can use [ ]");
            int obj = to_reg(c, v), key = alloc(c);
            cty it = expr_to(c, key);
            if (it.k != TY_INT && it.k != TY_BOOL) fail(c, "Array positions must be whole numbers");
            expect(c, "]");
            cty et = v.t;
            et.nd--;
            for (int i = 0; i < et.nd; i++) et.dim[i] = et.dim[i + 1];
            v = (cval){D_INDEX, obj, key, et};
        } else if (accept(c, ".")) {
            v = field(c, to_reg(c, v), v.t, 0);
        } else if (accept(c, "->")) {
            v = field(c, to_reg(c, v), v.t, 1);
        } else if (is_op(cur(c), "(")) {
            fail(c, "Only functions can be called");
        } else {
            return v;
        }
    }
}

/* ++x / x++ / --x / x--. post: give back the old value. */
static cty incdec(Cc *c, cval v, int dst, int delta, int post) {
    if (v.k == D_REG) fail(c, "++ and -- need a variable");
    if (!is_num(v.t) || v.t.k == TY_BOOL) fail(c, "++ and -- need a number");
    int cur_r = alloc(c), one = alloc(c);
    discharge(c, v, cur_r);
    if (post) emit(c, K_ABC(OP_MOVE, dst, cur_r, 0));
    loadk(c, one, kv_int(1));
    emit(c, K_ABC(delta > 0 ? OP_ADD : OP_SUB, cur_r, cur_r, one));
    store(c, v, cur_r);
    if (!post) emit(c, K_ABC(OP_MOVE, dst, cur_r, 0));
    return v.t;
}

static cval unary(Cc *c) {
    if (accept(c, "-") || accept(c, "+") || accept(c, "!")) {
        const char *op = c->tk[c->pos - 1].s;
        cval v = unary(c);
        int r = alloc(c);
        discharge(c, v, r);
        if (!is_num(v.t)) fail(c, "'%s' needs a number", op);
        if (*op == '-') emit(c, K_ABC(OP_NEG, r, r, 0));
        if (*op == '!') { emit(c, K_ABC(OP_NOT, r, r, 0)); return (cval){D_REG, r, 0, T_BOOL}; }
        return (cval){D_REG, r, 0, v.t.k == TY_BOOL ? T_INT : v.t};
    }
    if (accept(c, "++") || accept(c, "--")) {
        int delta = c->tk[c->pos - 1].s[0] == '+' ? 1 : -1;
        cval v = postfix(c, primary(c));
        int r = alloc(c);
        cty t = incdec(c, v, r, delta, 0);
        return (cval){D_REG, r, 0, t};
    }
    if (accept(c, "&")) {
        cval v = postfix(c, primary(c));
        if (v.t.k != TY_STRUCT || v.t.nd) fail(c, "& only works on struct values here (&ball)");
        int r = alloc(c);
        discharge(c, v, r);
        cty t = v.t;
        t.k = TY_PTR;
        return (cval){D_REG, r, 0, t};
    }
    if (accept(c, "*")) fail(c, "Use p->field instead of *p on the KITE-16");
    if (accept(c, "~")) fail(c, "Bit operations are not supported on the KITE-16");
    cval v = postfix(c, primary(c));
    if (is_op(cur(c), "++") || is_op(cur(c), "--")) {
        int delta = cur(c)->s[0] == '+' ? 1 : -1;
        c->pos++;
        int r = alloc(c);
        cty t = incdec(c, v, r, delta, 1);
        return (cval){D_REG, r, 0, t};
    }
    return v;
}

typedef struct { const char *op; int prec; kop k; } binop;
static const binop BINOPS[] = {
    {"||", 1, OP_NOP}, {"&&", 2, OP_NOP},
    {"==", 6, OP_EQ}, {"!=", 6, OP_NE},
    {"<", 7, OP_LT}, {"<=", 7, OP_LE}, {">", 7, OP_GT}, {">=", 7, OP_GE},
    {"+", 9, OP_ADD}, {"-", 9, OP_SUB},
    {"*", 10, OP_MUL}, {"/", 10, OP_DIV}, {"%", 10, OP_MOD},
};

static const binop *find_binop(ctok *t) {
    if (t->t != CT_OP) return NULL;
    for (size_t i = 0; i < SDL_arraysize(BINOPS); i++) if (!SDL_strcmp(BINOPS[i].op, t->s)) return &BINOPS[i];
    if (!SDL_strcmp(t->s, "&") || !SDL_strcmp(t->s, "|") || !SDL_strcmp(t->s, "^") || !SDL_strcmp(t->s, "<<") || !SDL_strcmp(t->s, ">>"))
        return &BINOPS[0] - 1; /* marker: unsupported */
    return NULL;
}

static cty unary_to(Cc *c, int dst) {
    cval v = unary(c);
    discharge(c, v, dst);
    return v.t;
}

/* Precedence climbing; the left operand is already in dst with type lt. */
static cty binary_rest(Cc *c, int dst, cty lt, int minprec) {
    for (;;) {
        const binop *b = find_binop(cur(c));
        if (b == &BINOPS[0] - 1) fail(c, "Bit operations (& | ^ << >>) are not supported on the KITE-16");
        if (!b || b->prec < minprec) return lt;
        c->pos++;
        if (b->k == OP_NOP) { /* && || short-circuit */
            if (!is_num(lt) && lt.k != TY_PTR && lt.k != TY_STR) fail(c, "'%s' needs true/false values", b->op);
            convert(c, dst, lt.k == TY_PTR || lt.k == TY_STR ? T_BOOL : lt, T_BOOL, b->op);
            int j = jump(c, b->op[0] == '&' ? OP_JZ : OP_JNZ, dst);
            int r = alloc(c);
            cty rt = binary_rest(c, r, unary_to(c, r), b->prec + 1);
            if (!is_num(rt) && rt.k != TY_PTR) fail(c, "'%s' needs true/false values", b->op);
            if (is_num(rt)) convert(c, r, rt, T_BOOL, b->op);
            else { emit(c, K_ABC(OP_NOT, r, r, 0)); emit(c, K_ABC(OP_NOT, r, r, 0)); }
            emit(c, K_ABC(OP_MOVE, dst, r, 0));
            patch(c, j, here(c));
            c->freereg = r;
            lt = T_BOOL;
            continue;
        }
        int r = alloc(c);
        cty rt = binary_rest(c, r, unary_to(c, r), b->prec + 1);
        if (b->k == OP_EQ || b->k == OP_NE) {
            if (lt.k == TY_STR || rt.k == TY_STR) fail(c, "Use same(a, b) to compare texts");
            int ptrs = (lt.k == TY_PTR || lt.k == TY_NULL) && (rt.k == TY_PTR || rt.k == TY_NULL);
            if (!ptrs && !(is_num(lt) && is_num(rt))) fail(c, "Can't compare %s with %s", ty_name(c, lt), ty_name(c, rt));
            emit(c, K_ABC(b->k, dst, dst, r));
            lt = T_BOOL;
        } else if (b->prec == 7) {
            if (!is_num(lt) || !is_num(rt)) fail(c, "'%s' needs numbers", b->op);
            emit(c, K_ABC(b->k, dst, dst, r));
            lt = T_BOOL;
        } else {
            if (!is_num(lt) || !is_num(rt)) {
                if (lt.k == TY_STR || rt.k == TY_STR) fail(c, "C can't do '%s' with texts", b->op);
                fail(c, "'%s' needs numbers, not %s", b->op, ty_name(c, is_num(lt) ? rt : lt));
            }
            int flt = lt.k == TY_FLOAT || rt.k == TY_FLOAT;
            if (b->k == OP_MOD && flt) fail(c, "%% only works with whole numbers");
            if (!flt && (b->k == OP_DIV || b->k == OP_MOD)) {
                int base = alloc(c), x = alloc(c), y = alloc(c);
                emit(c, K_ABC(OP_MOVE, x, dst, 0));
                emit(c, K_ABC(OP_MOVE, y, r, 0));
                call_named(c, base, b->k == OP_DIV ? "_cdiv" : "_cmod", 2);
                emit(c, K_ABC(OP_MOVE, dst, base, 0));
            } else {
                emit(c, K_ABC(b->k, dst, dst, r));
            }
            lt = flt ? T_FLOAT : T_INT;
        }
        c->freereg = r;
    }
}

static cty ternary_rest(Cc *c, int dst, cty t) {
    if (!accept(c, "?")) return t;
    int j = jump(c, OP_JZ, dst);
    cty a = expr_to(c, dst);
    expect(c, ":");
    int out = jump(c, OP_JMP, 0);
    patch(c, j, here(c));
    int mark = c->freereg;
    cty b = assign_to(c, dst);
    c->freereg = mark;
    patch(c, out, here(c));
    if (is_num(a) && is_num(b)) return a.k == TY_FLOAT || b.k == TY_FLOAT ? T_FLOAT : a;
    return a;
}

/* An assignment expression into dst. */
static cty assign_to(Cc *c, int dst) {
    int mark = c->freereg;
    cval v = unary(c);
    ctok *t = cur(c);
    static const char *aops[] = {"=", "+=", "-=", "*=", "/=", "%=", NULL};
    for (int i = 0; aops[i]; i++) {
        if (!is_op(t, aops[i])) continue;
        if (v.k == D_REG) fail(c, "You can only assign to a variable");
        if (v.t.nd) fail(c, "Arrays can't be assigned all at once; set each element");
        if (v.t.k == TY_STRUCT) fail(c, "Structs can't be copied all at once; use a pointer or set each field");
        c->pos++;
        int r = alloc(c);
        cty rt;
        if (i == 0) {
            rt = assign_to(c, r);
        } else {
            discharge(c, v, r);
            char op[2] = {aops[i][0], 0};
            int rr = alloc(c);
            cty x = assign_to(c, rr);
            if (!is_num(v.t) || !is_num(x)) fail(c, "'%s' needs numbers", aops[i]);
            int flt = v.t.k == TY_FLOAT || x.k == TY_FLOAT;
            if (!flt && (op[0] == '/' || op[0] == '%')) {
                int base = alloc(c), a1 = alloc(c), a2 = alloc(c);
                emit(c, K_ABC(OP_MOVE, a1, r, 0));
                emit(c, K_ABC(OP_MOVE, a2, rr, 0));
                call_named(c, base, op[0] == '/' ? "_cdiv" : "_cmod", 2);
                emit(c, K_ABC(OP_MOVE, r, base, 0));
            } else {
                if (op[0] == '%') fail(c, "%% only works with whole numbers");
                kop k = op[0] == '+' ? OP_ADD : op[0] == '-' ? OP_SUB : op[0] == '*' ? OP_MUL : OP_DIV;
                emit(c, K_ABC(k, r, r, rr));
            }
            rt = flt ? T_FLOAT : T_INT;
        }
        convert(c, r, rt, v.t, "assignment");
        store(c, v, r);
        emit(c, K_ABC(OP_MOVE, dst, r, 0));
        c->freereg = mark;
        return v.t;
    }
    discharge(c, v, dst);
    c->freereg = mark;
    if (dst >= c->freereg) c->freereg = dst + 1;
    cty r = binary_rest(c, dst, v.t, 1);
    r = ternary_rest(c, dst, r);
    c->freereg = mark;
    return r;
}

static cty expr_to(Cc *c, int dst) {
    cty t = assign_to(c, dst);
    while (accept(c, ",")) t = assign_to(c, dst);
    return t;
}

/* ---------------- default values and initializers ---------------- */
static void make_default(Cc *c, int dst, cty t) {
    if (t.nd) {
        cty et = t;
        et.nd--;
        for (int i = 0; i < et.nd; i++) et.dim[i] = et.dim[i + 1];
        int base = alloc(c), n = alloc(c), tmpl = alloc(c);
        loadk(c, n, kv_int(t.dim[0]));
        make_default(c, tmpl, et);
        call_named(c, base, "_array", 2);
        emit(c, K_ABC(OP_MOVE, dst, base, 0));
        c->freereg = base;
        return;
    }
    switch (t.k) {
    case TY_INT: loadk(c, dst, kv_int(0)); break;
    case TY_FLOAT: loadk(c, dst, kv_float(0)); break;
    case TY_BOOL: emit(c, K_ABC(OP_LOADBOOL, dst, 0, 0)); break;
    case TY_STRUCT: {
        cstruct *s = &c->st[t.sid];
        if (!s->defined) fail(c, "struct %s has no fields yet", s->name);
        int base = alloc(c);
        call_named(c, base, "obj", 0);
        emit(c, K_ABC(OP_MOVE, dst, base, 0));
        for (int i = 0; i < s->nf; i++) {
            make_default(c, base, s->f[i].t);
            emit(c, K_ABC(OP_SETATTR, dst, kfield(c, s->f[i].name), base));
        }
        c->freereg = base;
        break;
    }
    default: emit(c, K_ABC(OP_LOADNIL, dst, 0, 0)); break;
    }
}

/* Initializer into dst (which already holds the default value). */
static void initializer(Cc *c, int dst, cty t) {
    if (accept(c, "{")) {
        int i = 0, r = alloc(c), key = alloc(c);
        if (t.nd) {
            cty et = t;
            et.nd--;
            for (int d = 0; d < et.nd; d++) et.dim[d] = et.dim[d + 1];
            while (!is_op(cur(c), "}")) {
                if (i >= t.dim[0]) fail(c, "Too many values for this array");
                loadk(c, key, kv_int(i));
                if (et.nd || et.k == TY_STRUCT) emit(c, K_ABC(OP_GETI, r, dst, key));
                if (et.nd || et.k == TY_STRUCT) initializer(c, r, et);
                else { cty vt = assign_to(c, r); convert(c, r, vt, et, "array value"); emit(c, K_ABC(OP_SETI, dst, key, r)); }
                i++;
                if (!accept(c, ",")) break;
            }
        } else if (t.k == TY_STRUCT) {
            cstruct *s = &c->st[t.sid];
            while (!is_op(cur(c), "}")) {
                if (i >= s->nf) fail(c, "Too many values for struct %s", s->name);
                cty ft = s->f[i].t;
                if (ft.nd || ft.k == TY_STRUCT) {
                    emit(c, K_ABC(OP_GETATTR, r, dst, kfield(c, s->f[i].name)));
                    initializer(c, r, ft);
                } else {
                    cty vt = assign_to(c, r);
                    convert(c, r, vt, ft, "struct value");
                    emit(c, K_ABC(OP_SETATTR, dst, kfield(c, s->f[i].name), r));
                }
                i++;
                if (!accept(c, ",")) break;
            }
        } else {
            fail(c, "{ } is for arrays and structs");
        }
        expect(c, "}");
        c->freereg = r;
        return;
    }
    if (t.nd || t.k == TY_STRUCT) fail(c, "Arrays and structs start with { ... }");
    cty vt = assign_to(c, dst);
    convert(c, dst, vt, t, "initial value");
}

/* Count the elements of a {...} initializer without compiling it (for int a[] = {...}). */
static int count_init(Cc *c) {
    int depth = 0, n = 0, p = c->pos;
    if (!is_op(&c->tk[p], "{")) fail(c, "An array without a size needs { values }");
    for (;; p++) {
        ctok *t = &c->tk[p];
        if (t->t == CT_EOF) fail(c, "The { } is never closed");
        if (is_op(t, "{") || is_op(t, "(") || is_op(t, "[")) { if (depth == 1 && is_op(t, "{") && n == 0) n = 1; depth++; if (depth == 2 && n == 0) n = 1; }
        else if (is_op(t, "}") || is_op(t, ")") || is_op(t, "]")) { depth--; if (!depth) break; }
        else { if (depth == 1 && n == 0) n = 1; if (depth == 1 && is_op(t, ",") && !is_op(&c->tk[p + 1], "}")) n++; }
    }
    return n;
}

/* ---------------- statements ---------------- */
static void statement(Cc *c);

static void block(Cc *c) {
    int mark_loc = c->nloc, mark_reg = c->freereg;
    while (!accept(c, "}")) {
        if (cur(c)->t == CT_EOF) fail(c, "A { is never closed with }");
        statement(c);
    }
    c->nloc = mark_loc;
    c->freereg = mark_reg;
}

static void local_decl(Cc *c) {
    cty bt = base_type(c);
    do {
        cty t = stars(c, bt);
        if (cur(c)->t != CT_NAME) fail(c, "Expected a variable name");
        char name[32];
        SDL_strlcpy(name, cur(c)->s, sizeof name);
        c->pos++;
        t = array_dims(c, t, 1);
        if (t.k == TY_VOID && !t.nd) fail(c, "A variable can't be void");
        int has_init = accept(c, "=");
        if (t.nd && t.dim[0] < 0) {
            if (!has_init) fail(c, "This array needs a size like [10]");
            t.dim[0] = count_init(c);
        }
        if (c->nloc == 200) fail(c, "Too many variables");
        int r = alloc(c);
        if (has_init && !t.nd && t.k != TY_STRUCT) {
            initializer(c, r, t);
        } else {
            make_default(c, r, t);
            if (has_init) initializer(c, r, t);
        }
        clocal *l = &c->loc[c->nloc++];
        SDL_strlcpy(l->name, name, sizeof l->name);
        l->reg = r;
        l->t = t;
        c->freereg = r + 1;
    } while (accept(c, ","));
    expect(c, ";");
}

static cloop *push_loop(Cc *c, cloop *l, int is_switch, cloop **saved_b, cloop **saved_c) {
    SDL_zerop(l);
    *saved_b = c->loop;
    *saved_c = c->cont_loop;
    c->loop = l;
    if (!is_switch) c->cont_loop = l;
    return l;
}
static void pop_loop(Cc *c, cloop *l, int brk_target, int cont_target, cloop *sb, cloop *sc) {
    for (int i = 0; i < l->nbreaks; i++) patch(c, l->breaks[i], brk_target);
    for (int i = 0; i < l->nconts; i++) patch(c, l->conts[i], cont_target);
    c->loop = sb;
    c->cont_loop = sc;
}

static void cond(Cc *c, int r) {
    expect(c, "(");
    cty t = expr_to(c, r);
    if (!is_num(t) && t.k != TY_PTR) fail(c, "A condition needs a true/false value");
    expect(c, ")");
}

static void switch_stmt(Cc *c) {
    int mark = c->freereg, r = alloc(c);
    cond(c, r);
    int to_dispatch = jump(c, OP_JMP, 0);
    cloop l, *sb, *sc;
    push_loop(c, &l, 1, &sb, &sc);
    int64_t vals[64];
    int pcs[64], n = 0, def = -1;
    expect(c, "{");
    int mark_loc = c->nloc;
    while (!accept(c, "}")) {
        if (accept(c, "case")) {
            if (n == 64) fail(c, "Too many cases");
            vals[n] = const_expr(c);
            for (int i = 0; i < n; i++) if (vals[i] == vals[n]) fail(c, "case %lld appears twice", (long long)vals[n]);
            pcs[n++] = here(c);
            expect(c, ":");
        } else if (accept(c, "default")) {
            if (def >= 0) fail(c, "Only one default per switch");
            def = here(c);
            expect(c, ":");
        } else {
            if (cur(c)->t == CT_EOF) fail(c, "A { is never closed with }");
            if (n == 0 && def < 0) fail(c, "Code in a switch must come after a case");
            statement(c);
        }
    }
    c->nloc = mark_loc;
    if (l.nbreaks == 64) fail(c, "Too many breaks");
    l.breaks[l.nbreaks++] = jump(c, OP_JMP, 0);
    patch(c, to_dispatch, here(c));
    int k = alloc(c), t = alloc(c);
    for (int i = 0; i < n; i++) {
        loadk(c, k, kv_int(vals[i]));
        emit(c, K_ABC(OP_EQ, t, r, k));
        patch(c, jump(c, OP_JNZ, t), pcs[i]);
    }
    if (def >= 0) patch(c, jump(c, OP_JMP, 0), def);
    pop_loop(c, &l, here(c), 0, sb, sc);
    c->freereg = mark;
}

static void statement(Cc *c) {
    int mark = c->freereg;
    if (accept(c, "{")) { block(c); return; }
    if (accept(c, ";")) return;
    if (is_type_start(c, cur(c)) && !(is_name(cur(c), "struct") && is_op(peek(c, 2), "{") && 0)) {
        if (is_name(cur(c), "enum") || (is_name(cur(c), "struct") && is_op(peek(c, 2), "{")))
            fail(c, "Define structs and enums outside of functions");
        local_decl(c);
        return;
    }
    if (accept(c, "if")) {
        int r = alloc(c);
        cond(c, r);
        int j = jump(c, OP_JZ, r);
        c->freereg = mark;
        statement(c);
        if (accept(c, "else")) {
            int out = jump(c, OP_JMP, 0);
            patch(c, j, here(c));
            statement(c);
            patch(c, out, here(c));
        } else {
            patch(c, j, here(c));
        }
        return;
    }
    if (accept(c, "while")) {
        int top = here(c), r = alloc(c);
        cond(c, r);
        int j = jump(c, OP_JZ, r);
        c->freereg = mark;
        cloop l, *sb, *sc;
        push_loop(c, &l, 0, &sb, &sc);
        statement(c);
        patch(c, jump(c, OP_JMP, 0), top);
        patch(c, j, here(c));
        pop_loop(c, &l, here(c), top, sb, sc);
        return;
    }
    if (accept(c, "do")) {
        int top = here(c);
        cloop l, *sb, *sc;
        push_loop(c, &l, 0, &sb, &sc);
        statement(c);
        int cont = here(c);
        expect(c, "while");
        int r = alloc(c);
        cond(c, r);
        expect(c, ";");
        patch(c, jump(c, OP_JNZ, r), top);
        pop_loop(c, &l, here(c), cont, sb, sc);
        c->freereg = mark;
        return;
    }
    if (accept(c, "for")) {
        int mark_loc = c->nloc;
        expect(c, "(");
        if (is_type_start(c, cur(c))) local_decl(c);
        else { if (!is_op(cur(c), ";")) { int r = alloc(c); expr_to(c, r); c->freereg = mark; } expect(c, ";"); }
        int keep = c->freereg;
        int top = here(c), j = -1;
        if (!is_op(cur(c), ";")) {
            int r = alloc(c);
            cty t = expr_to(c, r);
            if (!is_num(t) && t.k != TY_PTR) fail(c, "A condition needs a true/false value");
            j = jump(c, OP_JZ, r);
            c->freereg = keep;
        }
        expect(c, ";");
        int step_pos = c->pos, depth = 0; /* skip the step expression, compile it after the body */
        while (!(depth == 0 && is_op(cur(c), ")"))) {
            if (cur(c)->t == CT_EOF) fail(c, "for ( ... ) is never closed");
            if (is_op(cur(c), "(")) depth++;
            if (is_op(cur(c), ")")) depth--;
            c->pos++;
        }
        expect(c, ")");
        cloop l, *sb, *sc;
        push_loop(c, &l, 0, &sb, &sc);
        statement(c);
        int cont = here(c), after_body = c->pos;
        c->pos = step_pos;
        if (!is_op(cur(c), ")")) { int r = alloc(c); expr_to(c, r); c->freereg = keep; }
        c->pos = after_body;
        patch(c, jump(c, OP_JMP, 0), top);
        if (j >= 0) patch(c, j, here(c));
        pop_loop(c, &l, here(c), cont, sb, sc);
        c->nloc = mark_loc;
        c->freereg = mark;
        return;
    }
    if (accept(c, "switch")) { switch_stmt(c); return; }
    if (accept(c, "break")) {
        if (!c->loop) fail(c, "'break' only works inside a loop or switch");
        if (c->loop->nbreaks == 64) fail(c, "Too many breaks");
        c->loop->breaks[c->loop->nbreaks++] = jump(c, OP_JMP, 0);
        expect(c, ";");
        return;
    }
    if (accept(c, "continue")) {
        if (!c->cont_loop) fail(c, "'continue' only works inside a loop");
        if (c->cont_loop->nconts == 64) fail(c, "Too many continues");
        c->cont_loop->conts[c->cont_loop->nconts++] = jump(c, OP_JMP, 0);
        expect(c, ";");
        return;
    }
    if (accept(c, "return")) {
        if (accept(c, ";")) {
            if (c->ret.k != TY_VOID) fail(c, "This function must return a %s", ty_name(c, c->ret));
            emit(c, K_ABC(OP_RET, 0, 0, 0));
            return;
        }
        if (c->ret.k == TY_VOID) fail(c, "A void function can't return a value");
        int r = alloc(c);
        cty t = expr_to(c, r);
        convert(c, r, t, c->ret, "return");
        expect(c, ";");
        emit(c, K_ABC(OP_RET, r, 1, 0));
        c->freereg = mark;
        return;
    }
    if (is_name(cur(c), "case") || is_name(cur(c), "default")) fail(c, "'%s' only works inside a switch", cur(c)->s);
    if (is_name(cur(c), "else")) fail(c, "'else' without a matching 'if'");
    if (is_name(cur(c), "goto")) fail(c, "goto is not supported on the KITE-16");
    int r = alloc(c);
    expr_to(c, r);
    expect(c, ";");
    c->freereg = mark;
}

/* ---------------- top level ---------------- */
static void function_def(Cc *c, csym *fn, char pnames[8][32]) {
    int proto = kvm_add_proto(c->vm, fn->name);
    int saved_proto = c->proto, saved_free = c->freereg, saved_max = c->maxreg;
    c->proto = proto;
    c->vm->protos[proto].nparams = fn->nparams;
    c->vm->protos[proto].strict = 1;
    c->nloc = 0;
    for (int i = 0; i < fn->nparams; i++) {
        SDL_strlcpy(c->loc[i].name, pnames[i], 32);
        c->loc[i].reg = i;
        c->loc[i].t = fn->params[i];
    }
    c->nloc = fn->nparams;
    c->freereg = c->maxreg = fn->nparams;
    c->ret = fn->t;
    c->in_func = 1;
    expect(c, "{");
    block(c);
    emit(c, K_ABC(OP_RET, 0, 0, 0));
    kproto *p = &c->vm->protos[proto];
    p->nregs = c->maxreg + 1;
    for (int i = 0; i < fn->nparams && i < p->nregs; i++) SDL_strlcpy(p->regnames[i], pnames[i], 16);
    c->in_func = 0;
    c->nloc = 0;
    c->proto = saved_proto;
    c->freereg = saved_free;
    c->maxreg = saved_max;
    int r = alloc(c);
    emit(c, K_ABX(OP_CLOSURE, r, proto));
    emit(c, K_ABX(OP_SETG, r, kname(c, fn->name)));
    c->freereg = r;
}

static void top_level(Cc *c) {
    if (accept(c, ";")) return;
    if (accept(c, "typedef")) {
        cty t = stars(c, base_type(c));
        if (cur(c)->t != CT_NAME) fail(c, "typedef needs a new name");
        if (c->ntd == 64) fail(c, "Too many typedefs");
        ctypedef *d = &c->td[c->ntd++];
        SDL_strlcpy(d->name, cur(c)->s, sizeof d->name);
        c->pos++;
        d->t = array_dims(c, t, 0);
        expect(c, ";");
        return;
    }
    int is_extern = accept(c, "extern");
    cty bt = base_type(c);
    if (accept(c, ";")) return; /* struct/enum definition only */
    do {
        cty t = stars(c, bt);
        if (cur(c)->t != CT_NAME) fail(c, "Expected a name here");
        char name[32];
        SDL_strlcpy(name, cur(c)->s, sizeof name);
        int header = cur(c)->line == 0;
        c->pos++;
        if (accept(c, "(")) {
            csym *fn = find_sym(c, name);
            if (fn && fn->kind != S_FUNC) fail(c, "'%s' is already something else", name);
            int existed = fn != NULL;
            if (!fn) fn = add_sym(c, name, S_FUNC);
            cty params[8];
            char pnames[8][32];
            int n = 0, variadic = 0;
            if (is_name(cur(c), "void") && is_op(peek(c, 1), ")")) c->pos++;
            while (!is_op(cur(c), ")")) {
                if (n == 8) fail(c, "Functions can have at most 8 parameters");
                if (accept(c, "...")) { variadic = 1; break; }
                cty pt = stars(c, base_type(c));
                pnames[n][0] = 0;
                if (cur(c)->t == CT_NAME) { SDL_strlcpy(pnames[n], cur(c)->s, 32); c->pos++; }
                if (accept(c, "[")) {
                    if (!is_op(cur(c), "]")) const_expr(c);
                    expect(c, "]");
                    pt.nd = 1;
                    pt.dim[0] = -1;
                    pt = array_dims(c, pt, 0);
                }
                if (pt.k == TY_VOID && !pt.nd) fail(c, "A parameter can't be void");
                params[n++] = pt;
                if (!accept(c, ",")) break;
            }
            expect(c, ")");
            if (existed && (fn->nparams != n || fn->t.k != t.k)) fail(c, "%s() doesn't match its earlier declaration", name);
            fn->t = t;
            fn->nparams = n;
            fn->variadic = variadic;
            for (int i = 0; i < n; i++) fn->params[i] = params[i];
            if (is_op(cur(c), "{")) {
                if (fn->defined) fail(c, "%s() is defined twice", name);
                if (variadic) fail(c, "Only the KITE's own functions can take ... (write all the parameters)");
                if (header) fail(c, "kite.h can't define functions");
                for (int i = 0; i < n; i++) if (!pnames[i][0]) fail(c, "Parameter %d of %s() needs a name", i + 1, name);
                fn->defined = 1;
                function_def(c, fn, pnames);
                return;
            }
            continue;
        }
        t = array_dims(c, t, 1);
        if (t.k == TY_VOID && !t.nd) fail(c, "A variable can't be void");
        csym *s = find_sym(c, name);
        if (s && (s->kind != S_VAR || s->defined)) fail(c, "'%s' is declared twice", name);
        s = add_sym(c, name, S_VAR);
        int has_init = accept(c, "=");
        if (t.nd && t.dim[0] < 0) {
            if (!has_init) fail(c, "This array needs a size like [10]");
            t.dim[0] = count_init(c);
        }
        s->t = t;
        if (is_extern) continue; /* lives in the Game Kit */
        s->defined = 1;
        int r = alloc(c);
        make_default(c, r, t);
        if (has_init) initializer(c, r, t);
        emit(c, K_ABX(OP_SETG, r, kname(c, name)));
        c->freereg = r;
    } while (accept(c, ","));
    expect(c, ";");
}

int kite_compile_c(kvm *vm, const char *header, const char *src, char *err, int errsz, int *line) {
    Cc *c = SDL_calloc(1, sizeof(Cc));
    c->vm = vm;
    c->header = header;
    c->err = err;
    c->errsz = errsz;
    c->errline = line;
    *line = 0;
    int rc = -1;
    if (setjmp(c->jb) == 0) {
        lex(c, src, 0);
        ctok eof;
        SDL_zero(eof);
        eof.t = CT_EOF;
        eof.line = c->ntk ? c->tk[c->ntk - 1].line : 1;
        push(c, eof);
        c->proto = kvm_add_proto(vm, "main");
        c->vm->protos[c->proto].strict = 1;
        while (cur(c)->t != CT_EOF) top_level(c);
        emit(c, K_ABC(OP_RET, 0, 0, 0));
        vm->protos[c->proto].nregs = c->maxreg + 1;
        rc = c->proto;
    }
    for (int i = 0; i < c->ntk; i++) SDL_free(c->tk[i].str);
    for (int i = 0; i < c->nmac; i++) {
        for (int j = 0; j < c->mac[i].n; j++) SDL_free(c->mac[i].v[j].str);
        SDL_free(c->mac[i].v);
    }
    SDL_free(c->tk);
    SDL_free(c);
    return rc;
}
