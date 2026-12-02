#include "kite/haskell.h"
#include <SDL3/SDL.h>
#include <setjmp.h>
#include <stdarg.h>
#include <stdlib.h>

/* KITE Haskell: a subset of Haskell 2010 compiled to KITE-16 bytecode.
   - layout rule, equations with pattern matching and guards, where/let, case, if, lambdas,
     operator sections, list comprehensions, ranges, data types, type synonyms, fixity declarations
   - Hindley-Milner type inference; Num/Eq/Ord/Show are built in (no user classes)
   - call-by-need: arguments become lazy values (THUNK/FORCE), results are computed once
   Runtime values: see hbuiltins.c. Every Haskell global is stored as "hs_<name>". */

#define NAMELEN 40

/* ======================================================================= tokens */
typedef enum { K_NAME, K_OP, K_INT, K_FLOAT, K_CHAR, K_STR, K_EOF } kkind;
typedef struct {
    kkind k;
    char s[NAMELEN];
    char *str;
    double num;
    int line, col, virt, pre; /* virt: inserted by the layout rule; pre: from the prelude */
} htok;

/* ======================================================================= syntax tree */
typedef enum {
    E_VAR, E_CON, E_INT, E_FLOAT, E_CHAR, E_STR, E_APP, E_LAM, E_LET, E_IF, E_CASE, E_TUPLE, E_LIST,
    P_VAR, P_WILD, P_LIT, P_CON, P_TUPLE, P_LIST, P_AS,
    D_FUN, D_EQN, D_PATBIND, D_SIG, D_DATA, D_SYN, D_BLOCK,
    R_RHS, A_ALT,
    T_VAR, T_CON, T_FUN, T_LISTTY, T_TUPLETY
} nkind;

typedef struct hty hty;
typedef struct hn {
    nkind k;
    int line, pre, n, cap;
    char name[NAMELEN];
    int64_t i;
    double f;
    char *s;
    struct hn **kid;
    hty *ty;          /* inferred type (literals, variables) */
    int arity;        /* D_FUN: number of parameters */
} hn;

/* ======================================================================= types */
enum { TV, TC };
struct hty {
    int k, id, num, rigid;
    hty *link;
    char name[NAMELEN];
    hty *a[8];
    int n;
};

typedef struct { int nvars; int vars[16]; hty *t; } hscheme;

typedef struct {
    char name[NAMELEN];
    char type[NAMELEN];   /* data type it belongs to */
    int tag, arity, siblings;
    hscheme sc;
} hcon;

typedef struct henv {
    char name[NAMELEN];
    hscheme sc;
    struct henv *next;
} henv;

/* ======================================================================= compiler state */
typedef struct hvar {
    char name[NAMELEN];
    int where;   /* 0 register, 1 upvalue */
    int idx, boxed, arity;
} hvar;

typedef struct hfn {
    int proto, freereg, maxreg;
    hvar vars[256];
    int nvars;
    struct { hvar src; char name[NAMELEN]; } ups[64];
    int nups;
    struct hfn *parent;
} hfn;

typedef struct { char op[NAMELEN]; int prec, assoc; } hfix; /* assoc: 0 left, 1 right, 2 none */

typedef struct {
    kvm *vm;
    jmp_buf jb;
    char *err;
    int errsz, *errline;
    /* tokens */
    htok *tk;
    int ntk, cap, pos;
    /* allocation */
    void **mem;
    int nmem, capmem;
    /* syntax */
    hfix fix[128];
    int nfix;
    hn *top[2048];
    int ntop;
    /* types */
    int next_tv;
    hcon cons[256];
    int ncons;
    struct { char name[NAMELEN]; int nvars; char vars[8][NAMELEN]; hn *body; } syn[64];
    int nsyn;
    char datatypes[64][NAMELEN];
    int ndatatypes, datavars[64];
    henv *genv;
    /* code */
    hfn *fn;
    int curry[9][9];  /* curried wrapper protos C_n_k */
    int conproto[256];
    int fresh;
    int at_line;
    int parsing_pre;  /* errors while reading the prelude name its line and report line 0 */
    htok *raw;        /* tokens before layout (freed on errors too) */
    int nraw;
} H;

static void hfail(H *h, int line, const char *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    SDL_vsnprintf(h->err, (size_t)h->errsz, fmt, ap);
    va_end(ap);
    if (h->parsing_pre) {
        char where[48];
        SDL_snprintf(where, sizeof where, " (KITE prelude, line %d)", line);
        SDL_strlcat(h->err, where, (size_t)h->errsz);
        line = 0;
    }
    *h->errline = line;
    longjmp(h->jb, 1);
}

static void *halloc(H *h, size_t n) {
    void *p = SDL_calloc(1, n);
    if (h->nmem == h->capmem) {
        h->capmem = h->capmem ? h->capmem * 2 : 1024;
        h->mem = SDL_realloc(h->mem, sizeof(void *) * (size_t)h->capmem);
    }
    h->mem[h->nmem++] = p;
    return p;
}
static char *hstrdup(H *h, const char *s) {
    char *d = halloc(h, SDL_strlen(s) + 1);
    SDL_strlcpy(d, s, SDL_strlen(s) + 1);
    return d;
}

/* ======================================================================= lexer */
static const char *SYMCH = "!#$%&*+./<=>?@\\^|-~:";
static int is_sym(char c) { return c && SDL_strchr(SYMCH, c) != NULL; }

static void push_tok(H *h, htok t) {
    if (h->ntk == h->cap) {
        h->cap = h->cap ? h->cap * 2 : 1024;
        h->tk = SDL_realloc(h->tk, sizeof(htok) * (size_t)h->cap);
    }
    h->tk[h->ntk++] = t;
}

static void lex_raw(H *h, const char *src, int pre, htok **out, int *nout) {
    h->raw = NULL;
    h->nraw = 0;
    const char *p = src, *line_start = src;
    int line = 1, cap = 0, n = 0;
    htok *v = NULL;
    for (;;) {
        /* whitespace and comments */
        for (;;) {
            if (*p == '\n') { line++; p++; line_start = p; }
            else if (*p == ' ' || *p == '\r') p++;
            else if (*p == '\t') hfail(h, line, "Please use spaces, not tabs, in Haskell");
            else if (p[0] == '-' && p[1] == '-') {
                const char *q = p;
                while (*q == '-') q++;
                if (is_sym(*q)) break; /* an operator like --> */
                while (*p && *p != '\n') p++;
            } else if (p[0] == '{' && p[1] == '-') {
                int depth = 1;
                p += 2;
                while (*p && depth) {
                    if (p[0] == '{' && p[1] == '-') { depth++; p += 2; }
                    else if (p[0] == '-' && p[1] == '}') { depth--; p += 2; }
                    else { if (*p == '\n') { line++; line_start = p + 1; } p++; }
                }
                if (depth) hfail(h, line, "A {- comment is never closed with -}");
            } else break;
        }
        htok t;
        SDL_zero(t);
        t.line = line;
        t.col = (int)(p - line_start) + 1;
        t.pre = pre;
        if (!*p) {
            t.k = K_EOF;
        } else if (SDL_isalpha(*p) || *p == '_') {
            int k = 0;
            while (SDL_isalnum(*p) || *p == '_' || *p == '\'' || (*p == '.' && SDL_isupper(p[1]) && k && SDL_isupper(t.s[0]))) {
                if (k < NAMELEN - 1) t.s[k++] = *p;
                p++;
            }
            t.k = K_NAME;
        } else if (SDL_isdigit(*p)) {
            char *end;
            t.num = SDL_strtod(p, &end);
            t.k = K_INT;
            for (const char *q = p; q < end; q++) if (*q == '.' || *q == 'e' || *q == 'E') t.k = K_FLOAT;
            if (t.k == K_FLOAT && end > p && end[-1] == '.') { end--; t.k = K_INT; } /* 1..5 is a range */
            if (t.k == K_INT) t.num = (double)SDL_strtoll(p, &end, 10);
            p = end;
        } else if (*p == '"' || *p == '\'') {
            char q = *p++;
            char buf[512];
            int k = 0;
            while (*p && *p != q && *p != '\n') {
                char ch = *p++;
                if (ch == '\\' && *p) { ch = *p++; ch = ch == 'n' ? '\n' : ch == 't' ? '\t' : ch; }
                if (k < 511) buf[k++] = ch;
            }
            if (*p != q) hfail(h, line, q == '"' ? "A text is missing its closing \"" : "A character is missing its closing '");
            p++;
            buf[k] = 0;
            if (q == '\'' && k != 1) hfail(h, line, "A character like 'a' holds exactly one letter");
            t.k = q == '"' ? K_STR : K_CHAR;
            t.str = SDL_strdup(buf);
        } else if (is_sym(*p)) {
            int k = 0;
            while (is_sym(*p)) { if (k < NAMELEN - 1) t.s[k++] = *p; p++; }
            t.k = K_OP;
        } else if (SDL_strchr("()[],;`{}", *p)) {
            t.s[0] = *p++;
            t.k = K_OP;
        } else {
            hfail(h, line, "I don't know the symbol '%c'", *p);
        }
        if (n == cap) { cap = cap ? cap * 2 : 512; v = SDL_realloc(v, sizeof(htok) * (size_t)cap); h->raw = v; }
        v[n++] = t;
        h->nraw = n;
        if (t.k == K_EOF) break;
    }
    *out = v;
    *nout = n;
}

static int tok_is(const htok *t, const char *s) { return (t->k == K_OP || t->k == K_NAME) && !SDL_strcmp(t->s, s); }

static htok virt(const htok *at, const char *s) {
    htok t;
    SDL_zero(t);
    t.k = K_OP;
    SDL_strlcpy(t.s, s, sizeof t.s);
    t.line = at->line;
    t.col = at->col;
    t.virt = 1;
    t.pre = at->pre;
    return t;
}

/* The layout rule: indentation becomes { ; } */
static void layout(H *h, htok *raw, int n) {
    struct { int col, implicit, let, depth; } ctx[128];
    int nctx = 0, pending = 0, pending_let = 0, depth = 0, prev_line = -1;
    int first = 1;
    for (int i = 0; i < n; i++) {
        htok *t = &raw[i];
        int col = t->k == K_EOF ? 0 : t->col;
        if (first) {
            first = 0;
            if (!tok_is(t, "module") && !tok_is(t, "{")) { pending = 1; pending_let = 0; }
        }
        if (pending) {
            pending = 0;
            if (tok_is(t, "{")) {
                if (nctx == 128) hfail(h, t->line, "Too deeply nested");
                ctx[nctx].col = 0; ctx[nctx].implicit = 0; ctx[nctx].let = 0; ctx[nctx].depth = depth;
                nctx++;
                push_tok(h, *t);
                t->str = NULL;
                prev_line = t->line;
                continue;
            }
            int m = nctx && ctx[nctx - 1].implicit ? ctx[nctx - 1].col : 0;
            if (col > m) {
                if (nctx == 128) hfail(h, t->line, "Too deeply nested");
                ctx[nctx].col = col; ctx[nctx].implicit = 1; ctx[nctx].let = pending_let; ctx[nctx].depth = depth;
                nctx++;
                push_tok(h, virt(t, "{"));
                prev_line = t->line;
                goto token;
            }
            push_tok(h, virt(t, "{"));
            push_tok(h, virt(t, "}"));
        }
        if (t->k == K_EOF || t->line != prev_line || t->pre != raw[i ? i - 1 : 0].pre) {
            while (nctx && ctx[nctx - 1].implicit && col < ctx[nctx - 1].col) { push_tok(h, virt(t, "}")); nctx--; }
            if (nctx && ctx[nctx - 1].implicit && col == ctx[nctx - 1].col && h->ntk && !tok_is(&h->tk[h->ntk - 1], "{"))
                push_tok(h, virt(t, ";"));
        }
    token:
        prev_line = t->line;
        if (t->k == K_EOF) {
            while (nctx) { if (ctx[nctx - 1].implicit) push_tok(h, virt(t, "}")); nctx--; }
            push_tok(h, *t);
            t->str = NULL;
            break;
        }
        if (tok_is(t, "in") && nctx && ctx[nctx - 1].implicit && ctx[nctx - 1].let) { push_tok(h, virt(t, "}")); nctx--; }
        if (tok_is(t, ")") || tok_is(t, "]") || tok_is(t, ",") || tok_is(t, "then") || tok_is(t, "else") || tok_is(t, "of")) {
            int d = (tok_is(t, ")") || tok_is(t, "]")) ? depth : depth;
            while (nctx && ctx[nctx - 1].implicit && ctx[nctx - 1].depth >= d && d > 0 && (t->s[0] == ')' || t->s[0] == ']' || t->s[0] == ',')) {
                push_tok(h, virt(t, "}"));
                nctx--;
            }
        }
        if (tok_is(t, "(") || tok_is(t, "[")) depth++;
        if ((tok_is(t, ")") || tok_is(t, "]")) && depth > 0) depth--;
        if (tok_is(t, "{") && !t->virt) { /* braces outside layout (records): track them too */
            if (nctx == 128) hfail(h, t->line, "Too deeply nested");
            ctx[nctx].col = 0; ctx[nctx].implicit = 0; ctx[nctx].let = 0; ctx[nctx].depth = depth;
            nctx++;
        }
        if (tok_is(t, "}") && !t->virt) {
            if (!nctx || ctx[nctx - 1].implicit) hfail(h, t->line, "There is a } without its opening partner");
            nctx--;
        }
        push_tok(h, *t);
        t->str = NULL;
        if (tok_is(t, "where") || tok_is(t, "let") || tok_is(t, "of") || tok_is(t, "do")) {
            pending = 1;
            pending_let = tok_is(t, "let");
        }
    }
}

/* ======================================================================= parser */
static htok *cur(H *h) { return &h->tk[h->pos]; }
static htok *peek(H *h, int k) { int i = h->pos + k; return &h->tk[i < h->ntk ? i : h->ntk - 1]; }
static int at(H *h, const char *s) { return tok_is(cur(h), s); }
static int accept(H *h, const char *s) { if (at(h, s)) { h->pos++; return 1; } return 0; }
static void expect(H *h, const char *s) {
    if (!accept(h, s)) {
        htok *t = cur(h);
        if (t->virt && !SDL_strcmp(t->s, "}")) hfail(h, t->line, "Expected '%s' here (check the indentation)", s);
        hfail(h, t->line, "Expected '%s' here", s);
    }
}
static int line_of(H *h) { return cur(h)->line; }

static hn *node(H *h, nkind k, int line) {
    hn *n = halloc(h, sizeof(hn));
    n->k = k;
    n->line = line;
    n->pre = h->pos < h->ntk ? cur(h)->pre : 0;
    return n;
}
static void add(H *h, hn *p, hn *k) {
    if (p->n == p->cap) {
        int cap = p->cap ? p->cap * 2 : 4;
        hn **nk = halloc(h, sizeof(hn *) * (size_t)cap);
        if (p->n) SDL_memcpy(nk, p->kid, sizeof(hn *) * (size_t)p->n);
        p->kid = nk;
        p->cap = cap;
    }
    p->kid[p->n++] = k;
}
static hn *named(H *h, nkind k, int line, const char *name) {
    hn *n = node(h, k, line);
    SDL_strlcpy(n->name, name, sizeof n->name);
    return n;
}

static const char *KEYWORDS[] = {"case", "class", "data", "deriving", "do", "else", "if", "import", "in", "infix", "infixl",
                                 "infixr", "instance", "let", "module", "newtype", "of", "then", "type", "where", "_", NULL};
static int is_keyword(const char *s) {
    for (int i = 0; KEYWORDS[i]; i++) if (!SDL_strcmp(s, KEYWORDS[i])) return 1;
    return 0;
}
static int is_varid(htok *t) { return t->k == K_NAME && !SDL_isupper(t->s[0]) && !is_keyword(t->s); }
static int is_conid(htok *t) { return t->k == K_NAME && SDL_isupper(t->s[0]); }
static const char *RESERVED_OPS[] = {"..", "::", "=", "\\", "|", "<-", "->", "@", "~", "=>", NULL};
static int is_varop(htok *t) {
    if (t->k != K_OP || !is_sym(t->s[0])) return 0;
    for (int i = 0; RESERVED_OPS[i]; i++) if (!SDL_strcmp(t->s, RESERVED_OPS[i])) return 0;
    return 1;
}

/* fixity of an operator */
static hfix *fixity(H *h, const char *op) {
    for (int i = h->nfix - 1; i >= 0; i--) if (!SDL_strcmp(h->fix[i].op, op)) return &h->fix[i];
    return NULL;
}
static void add_fix(H *h, const char *op, int prec, int assoc) {
    if (h->nfix == 128) hfail(h, line_of(h), "Too many fixity declarations");
    SDL_strlcpy(h->fix[h->nfix].op, op, NAMELEN);
    h->fix[h->nfix].prec = prec;
    h->fix[h->nfix].assoc = assoc;
    h->nfix++;
}

/* ---- types ---- */
static hn *type_(H *h);
static hn *atype(H *h) {
    int line = line_of(h);
    htok *t = cur(h);
    if (is_varid(t)) { h->pos++; return named(h, T_VAR, line, t->s); }
    if (is_conid(t)) { h->pos++; return named(h, T_CON, line, t->s); }
    if (accept(h, "[")) {
        hn *n = node(h, T_LISTTY, line);
        add(h, n, type_(h));
        expect(h, "]");
        return n;
    }
    if (accept(h, "(")) {
        hn *n = node(h, T_TUPLETY, line);
        if (accept(h, ")")) return n;
        if (at(h, "->") && tok_is(peek(h, 1), ")")) { h->pos += 2; return named(h, T_CON, line, "->"); }
        add(h, n, type_(h));
        while (accept(h, ",")) add(h, n, type_(h));
        expect(h, ")");
        return n->n == 1 ? n->kid[0] : n;
    }
    hfail(h, line, "Expected a type here");
    return NULL;
}
static hn *btype(H *h) {
    hn *t = atype(h);
    while (is_varid(cur(h)) || is_conid(cur(h)) || at(h, "[") || at(h, "(")) {
        if (t->k != T_CON && t->k != T_VAR) hfail(h, line_of(h), "Only type names can take type arguments");
        add(h, t, atype(h));
    }
    return t;
}
static hn *type_(H *h) {
    hn *t = btype(h);
    if (accept(h, "->")) {
        hn *f = node(h, T_FUN, t->line);
        add(h, f, t);
        add(h, f, type_(h));
        return f;
    }
    return t;
}
/* Num a => ... : the context is kept as a list of (class, var) pairs in kid[0] of a D_SIG */
static hn *sig_type(H *h, hn **context) {
    int save = h->pos;
    *context = NULL;
    /* look ahead for => on this signature */
    int depth = 0;
    for (int i = h->pos; i < h->ntk && h->tk[i].k != K_EOF; i++) {
        htok *t = &h->tk[i];
        if (tok_is(t, "(") || tok_is(t, "[")) depth++;
        else if (tok_is(t, ")") || tok_is(t, "]")) depth--;
        else if (depth == 0 && (tok_is(t, ";") || tok_is(t, "}") || tok_is(t, "="))) break;
        else if (depth == 0 && tok_is(t, "=>")) {
            hn *ctx = node(h, D_BLOCK, line_of(h));
            int paren = accept(h, "(");
            while (!at(h, "=>") && !at(h, ")")) {
                if (!is_conid(cur(h))) hfail(h, line_of(h), "Expected a class like Num here");
                hn *c = named(h, T_CON, line_of(h), cur(h)->s);
                h->pos++;
                if (!is_varid(cur(h))) hfail(h, line_of(h), "Expected a type variable after %s", c->name);
                add(h, c, named(h, T_VAR, line_of(h), cur(h)->s));
                h->pos++;
                add(h, ctx, c);
                if (!accept(h, ",")) break;
            }
            if (paren) expect(h, ")");
            expect(h, "=>");
            *context = ctx;
            return type_(h);
        }
    }
    h->pos = save;
    return type_(h);
}

/* ---- patterns ---- */
static hn *pattern(H *h);
static hn *apat(H *h) {
    int line = line_of(h);
    htok *t = cur(h);
    if (is_varid(t)) {
        h->pos++;
        if (accept(h, "@")) {
            hn *as = named(h, P_AS, line, t->s);
            add(h, as, apat(h));
            return as;
        }
        return named(h, P_VAR, line, t->s);
    }
    if (tok_is(t, "_")) { h->pos++; return node(h, P_WILD, line); }
    if (is_conid(t)) { h->pos++; return named(h, P_CON, line, t->s); }
    if (t->k == K_INT || t->k == K_FLOAT || t->k == K_CHAR || t->k == K_STR) {
        h->pos++;
        hn *p = node(h, P_LIT, line);
        p->i = (int64_t)t->num;
        p->f = t->num;
        p->s = t->str ? hstrdup(h, t->str) : NULL;
        p->arity = t->k; /* literal kind */
        return p;
    }
    if (accept(h, "(")) {
        if (accept(h, ")")) return node(h, P_TUPLE, line);
        if (tok_is(cur(h), "-") && (peek(h, 1)->k == K_INT || peek(h, 1)->k == K_FLOAT)) {
            h->pos++;
            hn *p = apat(h);
            p->i = -p->i;
            p->f = -p->f;
            expect(h, ")");
            return p;
        }
        if (is_varop(cur(h)) && tok_is(peek(h, 1), ")")) { /* (op) as a name */
            hn *p = named(h, P_VAR, line, cur(h)->s);
            h->pos += 2;
            return p;
        }
        hn *p = pattern(h);
        if (accept(h, ",")) {
            hn *tup = node(h, P_TUPLE, line);
            add(h, tup, p);
            do add(h, tup, pattern(h)); while (accept(h, ","));
            expect(h, ")");
            return tup;
        }
        expect(h, ")");
        return p;
    }
    if (accept(h, "[")) {
        hn *l = node(h, P_LIST, line);
        while (!at(h, "]")) {
            add(h, l, pattern(h));
            if (!accept(h, ",")) break;
        }
        expect(h, "]");
        return l;
    }
    hfail(h, line, "Expected a pattern here");
    return NULL;
}
/* constructor application and x:xs */
static hn *pattern(H *h) {
    hn *p = apat(h);
    if (p->k == P_CON && p->n == 0)
        while (is_varid(cur(h)) || is_conid(cur(h)) || at(h, "_") || at(h, "(") || at(h, "[") || cur(h)->k == K_INT ||
               cur(h)->k == K_CHAR || cur(h)->k == K_STR || cur(h)->k == K_FLOAT)
            add(h, p, apat(h));
    if (accept(h, ":")) {
        hn *c = named(h, P_CON, p->line, ":");
        add(h, c, p);
        add(h, c, pattern(h));
        return c;
    }
    return p;
}

/* ---- expressions ---- */
static hn *expr(H *h);
static hn *decl_block(H *h, int top);

static hn *app(H *h, hn *f, hn *x) {
    hn *a = node(h, E_APP, f->line);
    add(h, a, f);
    add(h, a, x);
    return a;
}
static hn *var(H *h, int line, const char *name) { return named(h, SDL_isupper(name[0]) || name[0] == ':' ? E_CON : E_VAR, line, name); }

static char *fresh_name(H *h, char *buf) {
    SDL_snprintf(buf, NAMELEN, "$v%d", h->fresh++);
    return buf;
}

static hn *lambda1(H *h, int line, const char *param, hn *body) {
    hn *l = node(h, E_LAM, line);
    add(h, l, named(h, P_VAR, line, param));
    add(h, l, body);
    return l;
}

static hn *aexp(H *h);

static hn *list_expr(H *h, int line) {
    if (accept(h, "]")) return node(h, E_LIST, line);
    hn *first = expr(h);
    if (accept(h, "..")) { /* [a..] [a..b] */
        if (accept(h, "]")) return app(h, var(h, line, "enumFrom"), first);
        hn *last = expr(h);
        expect(h, "]");
        return app(h, app(h, var(h, line, "enumFromTo"), first), last);
    }
    if (accept(h, "|")) { /* comprehension: [e | quals] */
        hn *quals[32];
        int nq = 0;
        do {
            if (nq == 32) hfail(h, line_of(h), "Too many parts in this list comprehension");
            hn *q = NULL;
            if (accept(h, "let")) {
                q = node(h, D_BLOCK, line_of(h));
                q->i = 2; /* let */
                hn *b = decl_block(h, 0);
                add(h, q, b);
            } else {
                int save = h->pos;
                hn *pat = NULL;
                /* p <- e ? try a pattern followed by <- */
                int ok = 1;
                jmp_buf saved;
                SDL_memcpy(saved, h->jb, sizeof saved);
                char err[200];
                char *serr = h->err;
                int el, *sel = h->errline;
                h->err = err;
                h->errline = &el;
                if (setjmp(h->jb) == 0) { pat = pattern(h); ok = at(h, "<-"); } else ok = 0;
                SDL_memcpy(h->jb, saved, sizeof saved);
                h->err = serr;
                h->errline = sel;
                if (ok) {
                    h->pos++;
                    q = node(h, D_BLOCK, pat->line);
                    q->i = 1; /* generator */
                    add(h, q, pat);
                    add(h, q, expr(h));
                } else {
                    h->pos = save;
                    q = node(h, D_BLOCK, line_of(h));
                    q->i = 0; /* guard */
                    add(h, q, expr(h));
                }
            }
            quals[nq++] = q;
        } while (accept(h, ","));
        expect(h, "]");
        /* desugar right to left */
        hn *body = node(h, E_LIST, line);
        add(h, body, first);
        for (int i = nq - 1; i >= 0; i--) {
            hn *q = quals[i];
            if (q->i == 0) { /* if g then body else [] */
                hn *iff = node(h, E_IF, q->line);
                add(h, iff, q->kid[0]);
                add(h, iff, body);
                add(h, iff, node(h, E_LIST, q->line));
                body = iff;
            } else if (q->i == 2) {
                hn *let = node(h, E_LET, q->line);
                add(h, let, q->kid[0]);
                add(h, let, body);
                body = let;
            } else { /* concatMap (\x -> case x of p -> body; _ -> []) list */
                char v[NAMELEN];
                fresh_name(h, v);
                hn *cs = node(h, E_CASE, q->line);
                add(h, cs, var(h, q->line, v));
                hn *a1 = node(h, A_ALT, q->line), *r1 = node(h, R_RHS, q->line);
                add(h, a1, q->kid[0]);
                add(h, r1, NULL);
                add(h, r1, NULL);
                add(h, r1, body);
                add(h, a1, r1);
                add(h, cs, a1);
                hn *a2 = node(h, A_ALT, q->line), *r2 = node(h, R_RHS, q->line);
                add(h, a2, node(h, P_WILD, q->line));
                add(h, r2, NULL);
                add(h, r2, NULL);
                add(h, r2, node(h, E_LIST, q->line));
                add(h, a2, r2);
                add(h, cs, a2);
                body = app(h, app(h, var(h, q->line, "concatMap"), lambda1(h, q->line, v, cs)), q->kid[1]);
            }
        }
        return body;
    }
    if (accept(h, ",")) {
        hn *second = expr(h);
        if (accept(h, "..")) { /* [a, b .. c] */
            hn *last = expr(h);
            expect(h, "]");
            return app(h, app(h, app(h, var(h, line, "enumFromThenTo"), first), second), last);
        }
        hn *l = node(h, E_LIST, line);
        add(h, l, first);
        add(h, l, second);
        while (accept(h, ",")) add(h, l, expr(h));
        expect(h, "]");
        return l;
    }
    expect(h, "]");
    hn *l = node(h, E_LIST, line);
    add(h, l, first);
    return l;
}

static const char *op_name(H *h) {
    htok *t = cur(h);
    if (is_varop(t) || tok_is(t, ":")) { h->pos++; return t->s; }
    if (tok_is(t, "`")) {
        htok *n = peek(h, 1);
        if (n->k != K_NAME || !tok_is(peek(h, 2), "`")) hfail(h, t->line, "Expected `name` here");
        h->pos += 3;
        return n->s;
    }
    return NULL;
}
static int at_op(H *h) {
    return is_varop(cur(h)) || at(h, ":") || (at(h, "`") && peek(h, 1)->k == K_NAME && tok_is(peek(h, 2), "`"));
}

static hn *aexp(H *h) {
    int line = line_of(h);
    htok *t = cur(h);
    if (t->k == K_NAME && !is_keyword(t->s)) { h->pos++; return var(h, line, t->s); }
    if (t->k == K_INT) { h->pos++; hn *n = node(h, E_INT, line); n->i = (int64_t)t->num; return n; }
    if (t->k == K_FLOAT) { h->pos++; hn *n = node(h, E_FLOAT, line); n->f = t->num; return n; }
    if (t->k == K_CHAR || t->k == K_STR) {
        h->pos++;
        hn *n = node(h, t->k == K_CHAR ? E_CHAR : E_STR, line);
        n->s = hstrdup(h, t->str);
        return n;
    }
    if (accept(h, "[")) return list_expr(h, line);
    if (accept(h, "(")) {
        if (accept(h, ")")) return node(h, E_TUPLE, line);
        /* (op) and right sections (op e) */
        if (at_op(h) && !(at(h, "-") && !tok_is(peek(h, 1), ")"))) {
            const char *op = op_name(h);
            if (accept(h, ")")) return var(h, line, op);
            hn *e = expr(h);
            expect(h, ")");
            char v[NAMELEN];
            fresh_name(h, v);
            return lambda1(h, line, v, app(h, app(h, var(h, line, op), var(h, line, v)), e));
        }
        if (at(h, ",")) { /* (,) (,,) */
            int n = 1;
            while (accept(h, ",")) n++;
            expect(h, ")");
            char v[8][NAMELEN];
            hn *tup = node(h, E_TUPLE, line);
            for (int i = 0; i < n; i++) add(h, tup, var(h, line, fresh_name(h, v[i])));
            hn *body = tup;
            for (int i = n - 1; i >= 0; i--) body = lambda1(h, line, v[i], body);
            return body;
        }
        hn *e = expr(h);
        if (at_op(h) && tok_is(peek(h, at(h, "`") ? 3 : 1), ")")) { /* left section (e op) */
            const char *op = op_name(h);
            expect(h, ")");
            return app(h, var(h, line, op), e);
        }
        if (accept(h, ",")) {
            hn *tup = node(h, E_TUPLE, line);
            add(h, tup, e);
            do add(h, tup, expr(h)); while (accept(h, ","));
            expect(h, ")");
            if (tup->n > 8) hfail(h, line, "Tuples can have at most 8 parts");
            return tup;
        }
        expect(h, ")");
        return e;
    }
    if (t->k == K_EOF) hfail(h, line, "The program ends too early");
    if (t->virt) hfail(h, line, "Something is missing before this line (check the indentation)");
    hfail(h, line, "I didn't expect '%s' here", t->k == K_OP || t->k == K_NAME ? t->s : "this");
    return NULL;
}

static hn *alts(H *h);
static hn *rhs(H *h, const char *eq);

static int starts_aexp(H *h) {
    htok *t = cur(h);
    if (t->virt) return 0;
    if (t->k == K_NAME) return !is_keyword(t->s);
    return t->k == K_INT || t->k == K_FLOAT || t->k == K_CHAR || t->k == K_STR || tok_is(t, "(") || tok_is(t, "[");
}

static hn *lexp(H *h) {
    int line = line_of(h);
    if (accept(h, "\\")) {
        hn *l = node(h, E_LAM, line);
        while (!at(h, "->")) add(h, l, apat(h));
        expect(h, "->");
        if (!l->n) hfail(h, line, "A lambda needs at least one parameter: \\x -> ...");
        add(h, l, expr(h));
        return l;
    }
    if (accept(h, "let")) {
        hn *l = node(h, E_LET, line);
        add(h, l, decl_block(h, 0));
        expect(h, "in");
        add(h, l, expr(h));
        return l;
    }
    if (accept(h, "if")) {
        hn *n = node(h, E_IF, line);
        add(h, n, expr(h));
        accept(h, ";");
        expect(h, "then");
        add(h, n, expr(h));
        accept(h, ";");
        expect(h, "else");
        add(h, n, expr(h));
        return n;
    }
    if (accept(h, "case")) {
        hn *n = node(h, E_CASE, line);
        add(h, n, expr(h));
        expect(h, "of");
        hn *a = alts(h);
        for (int i = 0; i < a->n; i++) add(h, n, a->kid[i]);
        return n;
    }
    if (at(h, "do")) hfail(h, line, "do is not supported in KITE Haskell (games here are pure functions)");
    hn *f = aexp(h);
    while (starts_aexp(h)) f = app(h, f, aexp(h));
    return f;
}

/* operator expressions with fixity resolution (shunting yard) */
static hn *expr(H *h) {
    hn *vals[128];
    const char *ops[128];
    int lines[128];
    int nv = 0, no = 0;
    int line = line_of(h);
    for (;;) {
        hn *operand;
        if (at(h, "-")) { /* negation */
            int l = line_of(h);
            h->pos++;
            operand = app(h, var(h, l, "negate"), lexp(h));
        } else {
            operand = lexp(h);
        }
        if (nv == 128) hfail(h, line, "This expression is too long");
        vals[nv++] = operand;
        if (!at_op(h) || tok_is(peek(h, at(h, "`") ? 3 : 1), ")")) break; /* (e op) is a section */
        int l = line_of(h);
        const char *op = op_name(h);
        hfix *f = fixity(h, op);
        int prec = f ? f->prec : 9, assoc = f ? f->assoc : 0;
        while (no) {
            hfix *g = fixity(h, ops[no - 1]);
            int p2 = g ? g->prec : 9;
            if (p2 > prec || (p2 == prec && assoc == 0)) {
                hn *b = vals[--nv], *a = vals[--nv];
                vals[nv++] = app(h, app(h, var(h, lines[no - 1], ops[no - 1]), a), b);
                no--;
            } else break;
        }
        lines[no] = l;
        ops[no++] = op;
    }
    while (no) {
        hn *b = vals[--nv], *a = vals[--nv];
        vals[nv++] = app(h, app(h, var(h, lines[no - 1], ops[no - 1]), a), b);
        no--;
    }
    hn *e = vals[0];
    if (accept(h, "::")) { hn *ctx; sig_type(h, &ctx); } /* annotations are accepted and not checked */
    return e;
}

/* { alt ; alt } with alt = pat rhs('->') */
static hn *alts(H *h) {
    hn *b = node(h, D_BLOCK, line_of(h));
    expect(h, "{");
    while (!accept(h, "}")) {
        if (accept(h, ";")) continue;
        hn *a = node(h, A_ALT, line_of(h));
        add(h, a, pattern(h));
        add(h, a, rhs(h, "->"));
        add(h, b, a);
        if (!at(h, "}")) expect(h, ";");
    }
    return b;
}

/* rhs: kid[0] = where-block (or NULL), kid[1..] = (guard, expr) pairs, guard NULL = always */
static hn *rhs(H *h, const char *eq) {
    hn *r = node(h, R_RHS, line_of(h));
    add(h, r, NULL);
    if (at(h, "|")) {
        while (accept(h, "|")) {
            add(h, r, expr(h));
            expect(h, eq);
            add(h, r, expr(h));
            accept(h, ";"); /* a guard on the next line at the same column */
            if (!at(h, "|")) { if (h->tk[h->pos - 1].virt && tok_is(&h->tk[h->pos - 1], ";")) h->pos--; break; }
        }
    } else {
        expect(h, eq);
        add(h, r, NULL);
        add(h, r, expr(h));
    }
    if (at(h, "where") || (at(h, ";") && tok_is(peek(h, 1), "where"))) {
        accept(h, ";");
        expect(h, "where");
        r->kid[0] = decl_block(h, 0);
    }
    return r;
}

/* ---- declarations ---- */
static hn *data_decl(H *h, int line) {
    if (!is_conid(cur(h))) hfail(h, line, "Expected the type's name after data");
    hn *d = named(h, D_DATA, line, cur(h)->s);
    h->pos++;
    hn *vars = node(h, D_BLOCK, line);
    while (is_varid(cur(h))) { add(h, vars, named(h, T_VAR, line, cur(h)->s)); h->pos++; }
    add(h, d, vars);
    expect(h, "=");
    do {
        if (!is_conid(cur(h))) hfail(h, line_of(h), "Expected a constructor name (it starts with a capital letter)");
        hn *c = named(h, T_CON, line_of(h), cur(h)->s);
        h->pos++;
        if (at(h, "{")) hfail(h, line_of(h), "Record syntax { ... } is not supported yet; use plain constructor fields");
        while (is_varid(cur(h)) || is_conid(cur(h)) || at(h, "(") || at(h, "[")) add(h, c, atype(h));
        add(h, d, c);
    } while (accept(h, "|"));
    if (accept(h, "deriving")) {
        if (accept(h, "(")) { while (!accept(h, ")")) h->pos++; }
        else if (is_conid(cur(h))) h->pos++;
    }
    return d;
}

static hn *decl(H *h, int top) {
    int line = line_of(h);
    if (top && accept(h, "import")) {
        if (!tok_is(cur(h), "Kite") && !tok_is(cur(h), "Data.Array")) /* Data.Array is in the prelude */ hfail(h, line, "Only 'import Kite' and 'import Data.Array' work on the KITE-16");
        h->pos++;
        return NULL;
    }
    if (top && accept(h, "data")) return data_decl(h, line);
    if (top && accept(h, "type")) {
        if (!is_conid(cur(h))) hfail(h, line, "Expected the type's name after type");
        hn *s = named(h, D_SYN, line, cur(h)->s);
        h->pos++;
        hn *vars = node(h, D_BLOCK, line);
        while (is_varid(cur(h))) { add(h, vars, named(h, T_VAR, line, cur(h)->s)); h->pos++; }
        add(h, s, vars);
        expect(h, "=");
        add(h, s, type_(h));
        return s;
    }
    if (at(h, "infixl") || at(h, "infixr") || at(h, "infix")) {
        int assoc = at(h, "infixl") ? 0 : at(h, "infixr") ? 1 : 2;
        h->pos++;
        int prec = 9;
        if (cur(h)->k == K_INT) { prec = (int)cur(h)->num; h->pos++; }
        do {
            const char *op = op_name(h);
            if (!op) hfail(h, line, "Expected an operator here");
            add_fix(h, op, prec, assoc);
        } while (accept(h, ","));
        return NULL;
    }
    if (at(h, "class") || at(h, "instance") || at(h, "newtype") || at(h, "module"))
        hfail(h, line, "'%s' is not supported in KITE Haskell", cur(h)->s);
    /* type signature: names :: type */
    int k = 0;
    while ((is_varid(peek(h, k)) || (tok_is(peek(h, k), "(") && is_varop(peek(h, k + 1)))) ) {
        k += tok_is(peek(h, k), "(") ? 3 : 1;
        if (!tok_is(peek(h, k), ",")) break;
        k++;
    }
    if (tok_is(peek(h, k), "::")) {
        hn *s = node(h, D_SIG, line);
        hn *names = node(h, D_BLOCK, line);
        while (!at(h, "::")) {
            if (accept(h, "(")) { add(h, names, named(h, P_VAR, line, cur(h)->s)); h->pos++; expect(h, ")"); }
            else { add(h, names, named(h, P_VAR, line, cur(h)->s)); h->pos++; }
            accept(h, ",");
        }
        expect(h, "::");
        hn *ctx;
        hn *t = sig_type(h, &ctx);
        add(h, s, names);
        add(h, s, t);
        add(h, s, ctx);
        return s;
    }
    /* equations: f p1 p2 rhs | p1 op p2 rhs | (op) p1 p2 rhs | pattern binding */
    hn *eq = node(h, D_EQN, line);
    char name[NAMELEN] = "";
    if (is_varid(cur(h)) && !is_varop(peek(h, 1)) && !tok_is(peek(h, 1), "`") && !tok_is(peek(h, 1), "@")) {
        SDL_strlcpy(name, cur(h)->s, sizeof name);
        h->pos++;
        while (!at(h, "=") && !at(h, "|")) add(h, eq, apat(h));
    } else if (at(h, "(") && is_varop(peek(h, 1)) && tok_is(peek(h, 2), ")")) {
        SDL_strlcpy(name, peek(h, 1)->s, sizeof name);
        h->pos += 3;
        while (!at(h, "=") && !at(h, "|")) add(h, eq, apat(h));
    } else if (at(h, "(") && is_varid(peek(h, 1)) && is_varop(peek(h, 2)) && !tok_is(peek(h, 2), ":")) { /* (f . g) x = ... */
        h->pos++;
        add(h, eq, pattern(h));
        const char *op = op_name(h);
        if (!op) hfail(h, line, "Expected an operator here");
        SDL_strlcpy(name, op, sizeof name);
        add(h, eq, pattern(h));
        expect(h, ")");
        while (!at(h, "=") && !at(h, "|")) add(h, eq, apat(h));
    } else {
        hn *p = pattern(h);
        if (at_op(h) && !at(h, ":")) { /* infix definition */
            const char *op = op_name(h);
            SDL_strlcpy(name, op, sizeof name);
            add(h, eq, p);
            add(h, eq, pattern(h));
        } else {
            if (top) hfail(h, line, "At the top level, define functions or simple names (like x = 1)");
            hn *pb = node(h, D_PATBIND, line);
            add(h, pb, p);
            add(h, pb, rhs(h, "="));
            return pb;
        }
    }
    add(h, eq, rhs(h, "="));
    hn *f = named(h, D_FUN, line, name);
    f->arity = eq->n - 1;
    add(h, f, eq);
    return f;
}

/* { decl ; decl } merging consecutive equations of the same function */
static hn *decl_block(H *h, int top) {
    hn *b = node(h, D_BLOCK, line_of(h));
    expect(h, "{");
    while (!accept(h, "}")) {
        if (accept(h, ";")) continue;
        if (cur(h)->k == K_EOF) hfail(h, line_of(h), "The program ends too early");
        hn *d = decl(h, top);
        if (d && d->k == D_FUN && b->n) {
            hn *last = b->kid[b->n - 1];
            if (last->k == D_FUN && !SDL_strcmp(last->name, d->name)) {
                if (last->arity != d->arity) hfail(h, d->line, "All equations of %s need the same number of arguments", d->name);
                add(h, last, d->kid[0]);
                d = NULL;
            }
        }
        if (d) {
            if (d->k == D_FUN)
                for (int i = 0; i < b->n; i++)
                    if (b->kid[i]->k == D_FUN && !SDL_strcmp(b->kid[i]->name, d->name))
                        hfail(h, d->line, "%s is defined twice (keep all its equations together)", d->name);
            add(h, b, d);
        }
        if (!at(h, "}")) expect(h, ";");
    }
    return b;
}

/* ======================================================================= type checking */
static hty *prune(hty *t) {
    while (t->k == TV && t->link) t = t->link;
    return t;
}
static hty *tvar(H *h, int num) {
    hty *t = halloc(h, sizeof(hty));
    t->k = TV;
    t->id = h->next_tv++;
    t->num = num;
    return t;
}
static hty *tcon(H *h, const char *name, int n, hty *a0, hty *a1) {
    hty *t = halloc(h, sizeof(hty));
    t->k = TC;
    SDL_strlcpy(t->name, name, sizeof t->name);
    t->n = n;
    if (n > 0) t->a[0] = a0;
    if (n > 1) t->a[1] = a1;
    return t;
}
static hty *tfun(H *h, hty *a, hty *b) { return tcon(h, "->", 2, a, b); }
static hty *tlist(H *h, hty *a) { return tcon(h, "[]", 1, a, NULL); }
static hty *T_DOUBLE(H *h) { return tcon(h, "Double", 0, NULL, NULL); }
static hty *T_CHAR(H *h) { return tcon(h, "Char", 0, NULL, NULL); }
static hty *T_BOOL(H *h) { return tcon(h, "Bool", 0, NULL, NULL); }

/* Readable type text; type variables are named a, b, c... in order of appearance. */
static void ty_str(hty *t, char *buf, size_t size, int *ids, int *nids, int prec) {
    t = prune(t);
    if (t->k == TV) {
        int i = 0;
        while (i < *nids && ids[i] != t->id) i++;
        if (i == *nids && *nids < 26) ids[(*nids)++] = t->id;
        char v[4] = {(char)('a' + (i < 26 ? i : 25)), 0};
        SDL_strlcat(buf, v, size);
        return;
    }
    if (!SDL_strcmp(t->name, "->")) {
        if (prec > 0) SDL_strlcat(buf, "(", size);
        ty_str(t->a[0], buf, size, ids, nids, 1);
        SDL_strlcat(buf, " -> ", size);
        ty_str(t->a[1], buf, size, ids, nids, 0);
        if (prec > 0) SDL_strlcat(buf, ")", size);
        return;
    }
    if (!SDL_strcmp(t->name, "[]")) {
        hty *e = prune(t->a[0]);
        if (e->k == TC && !SDL_strcmp(e->name, "Char")) { SDL_strlcat(buf, "String", size); return; }
        SDL_strlcat(buf, "[", size);
        ty_str(t->a[0], buf, size, ids, nids, 0);
        SDL_strlcat(buf, "]", size);
        return;
    }
    if (!SDL_strcmp(t->name, ",")) {
        SDL_strlcat(buf, "(", size);
        for (int i = 0; i < t->n; i++) {
            if (i) SDL_strlcat(buf, ", ", size);
            ty_str(t->a[i], buf, size, ids, nids, 0);
        }
        SDL_strlcat(buf, ")", size);
        return;
    }
    if (t->n && prec > 1) SDL_strlcat(buf, "(", size);
    SDL_strlcat(buf, t->name, size);
    for (int i = 0; i < t->n; i++) {
        SDL_strlcat(buf, " ", size);
        ty_str(t->a[i], buf, size, ids, nids, 2);
    }
    if (t->n && prec > 1) SDL_strlcat(buf, ")", size);
}

static const char *show_ty(hty *t, char *buf, size_t size) {
    int ids[26], n = 0;
    buf[0] = 0;
    ty_str(t, buf, size, ids, &n, 0);
    return buf;
}

static int occurs(hty *v, hty *t) {
    t = prune(t);
    if (t == v) return 1;
    if (t->k == TC)
        for (int i = 0; i < t->n; i++) if (occurs(v, t->a[i])) return 1;
    return 0;
}

static int numeric(hty *t) { return t->k == TC && (t->rigid ? t->num : (!SDL_strcmp(t->name, "Int") || !SDL_strcmp(t->name, "Double"))); }

/* 0 = ok; otherwise a reason code for the message */
static int unify_(hty *a, hty *b) {
    a = prune(a);
    b = prune(b);
    if (a == b) return 0;
    if (a->k == TV) {
        if (occurs(a, b)) return 2;
        if (a->num) {
            if (b->k == TV) b->num = 1;
            else if (!numeric(b)) return 3;
        }
        a->link = b;
        return 0;
    }
    if (b->k == TV) return unify_(b, a);
    if (a->rigid || b->rigid) return (a->rigid && b->rigid && a->id == b->id) ? 0 : 4;
    if (SDL_strcmp(a->name, b->name) || a->n != b->n) return 1;
    for (int i = 0; i < a->n; i++) {
        int r = unify_(a->a[i], b->a[i]);
        if (r) return r;
    }
    return 0;
}

static void unify(H *h, int line, hty *want, hty *got, const char *what) {
    char w[160], g[160];
    int ids[26], n = 0;
    /* name both types with one shared set of variable names */
    int r = unify_(want, got);
    if (!r) return;
    w[0] = g[0] = 0;
    ty_str(want, w, sizeof w, ids, &n, 0);
    ty_str(got, g, sizeof g, ids, &n, 0);
    if (r == 2) hfail(h, line, "%s: this type would be infinite (%s = %s)", what, w, g);
    if (r == 3) hfail(h, line, "%s: %s is not a number type", what, prune(want)->num ? g : w);
    if (r == 4) hfail(h, line, "%s: expected %s but got %s (the type signature is too general)", what, w, g);
    hfail(h, line, "%s: expected %s but got %s", what, w, g);
}

/* ---- schemes ---- */
static void ftv(hty *t, int *out, int *n, int max) {
    t = prune(t);
    if (t->k == TV) {
        for (int i = 0; i < *n; i++) if (out[i] == t->id) return;
        if (*n < max) out[(*n)++] = t->id;
        return;
    }
    for (int i = 0; i < t->n; i++) ftv(t->a[i], out, n, max);
}

static hty *copy_ty(H *h, hty *t, hscheme *sc, hty **fresh) {
    t = prune(t);
    if (t->k == TV) {
        for (int i = 0; i < sc->nvars; i++) if (sc->vars[i] == t->id) return fresh[i];
        return t;
    }
    if (!t->n) return t;
    hty *c = halloc(h, sizeof(hty));
    *c = *t;
    for (int i = 0; i < t->n; i++) c->a[i] = copy_ty(h, t->a[i], sc, fresh);
    return c;
}

static hty *find_tv(hty *t, int id) {
    t = prune(t);
    if (t->k == TV) return t->id == id ? t : NULL;
    for (int i = 0; i < t->n; i++) { hty *r = find_tv(t->a[i], id); if (r) return r; }
    return NULL;
}

static hty *instantiate(H *h, hscheme *sc) {
    hty *fresh[16];
    for (int i = 0; i < sc->nvars; i++) {
        hty *old = find_tv(sc->t, sc->vars[i]);
        fresh[i] = tvar(h, old ? old->num : 0);
    }
    return copy_ty(h, sc->t, sc, fresh);
}

static hscheme mono(hty *t) { hscheme s; s.nvars = 0; s.t = t; return s; }

/* Generalize t over the variables not free in the environment chain env (and not in skip). */
static hscheme generalize(H *h, hty *t, henv *env) {
    int envv[512], ne = 0;
    for (henv *e = env; e; e = e->next) ftv(e->sc.t, envv, &ne, 512);
    int tv[64], nt = 0;
    ftv(t, tv, &nt, 64);
    hscheme sc;
    sc.nvars = 0;
    sc.t = t;
    for (int i = 0; i < nt; i++) {
        int in_env = 0;
        for (int j = 0; j < ne; j++) in_env |= envv[j] == tv[i];
        if (!in_env && sc.nvars < 16) sc.vars[sc.nvars++] = tv[i];
    }
    (void)h;
    return sc;
}

static henv *bind(H *h, henv *env, const char *name, hscheme sc) {
    henv *e = halloc(h, sizeof(henv));
    SDL_strlcpy(e->name, name, sizeof e->name);
    e->sc = sc;
    e->next = env;
    return e;
}
static henv *lookup(henv *env, const char *name) {
    for (; env; env = env->next) if (!SDL_strcmp(env->name, name)) return env;
    return NULL;
}
static hcon *find_con(H *h, const char *name) {
    for (int i = 0; i < h->ncons; i++) if (!SDL_strcmp(h->cons[i].name, name)) return &h->cons[i];
    return NULL;
}

/* ---- syntax types -> types ---- */
typedef struct { char name[NAMELEN]; hty *t; } tvmap;

static hty *to_ty(H *h, hn *n, tvmap *m, int *nm, int allow_new) {
    switch (n->k) {
    case T_VAR: {
        for (int i = 0; i < *nm; i++) if (!SDL_strcmp(m[i].name, n->name)) return m[i].t;
        if (!allow_new || *nm == 16) hfail(h, n->line, "Type variable '%s' is not declared here", n->name);
        SDL_strlcpy(m[*nm].name, n->name, NAMELEN);
        m[*nm].t = tvar(h, 0);
        return m[(*nm)++].t;
    }
    case T_FUN: return tfun(h, to_ty(h, n->kid[0], m, nm, allow_new), to_ty(h, n->kid[1], m, nm, allow_new));
    case T_LISTTY: return tlist(h, to_ty(h, n->kid[0], m, nm, allow_new));
    case T_TUPLETY: {
        hty *t = tcon(h, n->n ? "," : "()", 0, NULL, NULL);
        if (n->n > 8) hfail(h, n->line, "Tuples can have at most 8 parts");
        for (int i = 0; i < n->n; i++) t->a[t->n++] = to_ty(h, n->kid[i], m, nm, allow_new);
        return t;
    }
    default: break;
    }
    /* T_CON with arguments */
    const char *name = n->name;
    if (!SDL_strcmp(name, "String") && !n->n) return tlist(h, T_CHAR(h));
    if (!SDL_strcmp(name, "Float")) name = "Double";
    if (!SDL_strcmp(name, "Integer")) name = "Int";
    for (int i = 0; i < h->nsyn; i++) {
        if (SDL_strcmp(h->syn[i].name, name)) continue;
        if (h->syn[i].nvars != n->n) hfail(h, n->line, "%s needs %d type argument(s)", name, h->syn[i].nvars);
        tvmap sm[16];
        int ns = 0;
        for (int j = 0; j < n->n; j++) {
            SDL_strlcpy(sm[ns].name, h->syn[i].vars[j], NAMELEN);
            sm[ns++].t = to_ty(h, n->kid[j], m, nm, allow_new);
        }
        return to_ty(h, h->syn[i].body, sm, &ns, 0);
    }
    int arity = -1;
    static const char *base[] = {"Int", "Double", "Char", "Bool", NULL};
    for (int i = 0; base[i]; i++) if (!SDL_strcmp(name, base[i])) arity = 0;
    if (!SDL_strcmp(name, "->")) arity = 2;
    for (int i = 0; i < h->ndatatypes; i++) if (!SDL_strcmp(h->datatypes[i], name)) arity = h->datavars[i];
    if (arity < 0) hfail(h, n->line, "I don't know the type '%s'", name);
    if (arity != n->n) hfail(h, n->line, "%s needs %d type argument(s)", name, arity);
    hty *t = tcon(h, name, 0, NULL, NULL);
    for (int i = 0; i < n->n; i++) t->a[t->n++] = to_ty(h, n->kid[i], m, nm, allow_new);
    return t;
}

/* A signature's scheme. rigid: make its variables rigid (for checking a definition against it). */
static hscheme sig_scheme(H *h, hn *sig, int rigid) {
    tvmap m[16];
    int nm = 0;
    hty *t = to_ty(h, sig->kid[1], m, &nm, 1);
    hn *ctx = sig->kid[2];
    for (int i = 0; ctx && i < ctx->n; i++) {
        hn *c = ctx->kid[i];
        for (int j = 0; j < nm; j++) {
            if (SDL_strcmp(m[j].name, c->kid[0]->name)) continue;
            if (!SDL_strcmp(c->name, "Num") || !SDL_strcmp(c->name, "Integral") || !SDL_strcmp(c->name, "Fractional")) m[j].t->num = 1;
            else if (SDL_strcmp(c->name, "Eq") && SDL_strcmp(c->name, "Ord") && SDL_strcmp(c->name, "Show"))
                hfail(h, c->line, "The class %s is not available in KITE Haskell (only Num, Eq, Ord, Show)", c->name);
        }
    }
    hscheme sc;
    sc.nvars = 0;
    sc.t = t;
    for (int i = 0; i < nm; i++) {
        if (rigid) {
            hty *v = prune(m[i].t);
            int num = v->num;
            v->k = TC;
            v->rigid = 1;
            v->num = num;
            SDL_strlcpy(v->name, m[i].name, NAMELEN);
        } else {
            sc.vars[sc.nvars++] = prune(m[i].t)->id;
        }
    }
    return sc;
}

/* ---- data declarations ---- */
static void declare_data(H *h, hn *d) {
    for (int i = 0; i < h->ndatatypes; i++)
        if (!SDL_strcmp(h->datatypes[i], d->name)) hfail(h, d->line, "The type %s is defined twice", d->name);
    if (h->ndatatypes == 64) hfail(h, d->line, "Too many data types");
    SDL_strlcpy(h->datatypes[h->ndatatypes], d->name, NAMELEN);
    h->datavars[h->ndatatypes++] = d->kid[0]->n;
}

static void data_constructors(H *h, hn *d) {
    tvmap m[16];
    int nm = 0;
    hn *vars = d->kid[0];
    hty *result = tcon(h, d->name, 0, NULL, NULL);
    for (int i = 0; i < vars->n; i++) {
        if (nm == 8) hfail(h, d->line, "Too many type variables");
        SDL_strlcpy(m[nm].name, vars->kid[i]->name, NAMELEN);
        m[nm].t = tvar(h, 0);
        result->a[result->n++] = m[nm++].t;
    }
    for (int c = 1; c < d->n; c++) {
        hn *cn = d->kid[c];
        if (find_con(h, cn->name)) hfail(h, cn->line, "The constructor %s is defined twice", cn->name);
        if (h->ncons == 256) hfail(h, cn->line, "Too many constructors");
        if (cn->n > 16) hfail(h, cn->line, "A constructor can have at most 16 fields");
        hcon *k = &h->cons[h->ncons];
        SDL_strlcpy(k->name, cn->name, NAMELEN);
        SDL_strlcpy(k->type, d->name, NAMELEN);
        k->tag = h->ncons;
        k->arity = cn->n;
        k->siblings = d->n - 1;
        hty *t = result;
        for (int i = cn->n - 1; i >= 0; i--) t = tfun(h, to_ty(h, cn->kid[i], m, &nm, 0), t);
        k->sc.t = t;
        k->sc.nvars = 0;
        for (int i = 0; i < vars->n; i++) k->sc.vars[k->sc.nvars++] = prune(m[i].t)->id;
        h->ncons++;
    }
}

/* ---- inference ---- */
static hty *infer(H *h, hn *e, henv *env);
static henv *infer_block(H *h, hn *block, henv *env, int top);

static hty *infer_pat(H *h, hn *p, henv **env) {
    switch (p->k) {
    case P_VAR: {
        hty *t = tvar(h, 0);
        *env = bind(h, *env, p->name, mono(t));
        return t;
    }
    case P_WILD: return tvar(h, 0);
    case P_AS: {
        hty *t = infer_pat(h, p->kid[0], env);
        *env = bind(h, *env, p->name, mono(t));
        return t;
    }
    case P_LIT:
        p->ty = p->arity == K_INT ? tvar(h, 1) : p->arity == K_FLOAT ? T_DOUBLE(h) : p->arity == K_CHAR ? T_CHAR(h) : tlist(h, T_CHAR(h));
        return p->ty;
    case P_TUPLE: {
        if (!p->n) return tcon(h, "()", 0, NULL, NULL);
        hty *t = tcon(h, ",", 0, NULL, NULL);
        for (int i = 0; i < p->n; i++) t->a[t->n++] = infer_pat(h, p->kid[i], env);
        return t;
    }
    case P_LIST: {
        hty *el = tvar(h, 0);
        for (int i = 0; i < p->n; i++) unify(h, p->line, el, infer_pat(h, p->kid[i], env), "list pattern");
        return tlist(h, el);
    }
    default: break;
    }
    /* constructors */
    hty *ct;
    int arity;
    if (!SDL_strcmp(p->name, ":")) {
        hty *a = tvar(h, 0);
        ct = tfun(h, a, tfun(h, tlist(h, a), tlist(h, a)));
        arity = 2;
    } else if (!SDL_strcmp(p->name, "True") || !SDL_strcmp(p->name, "False")) {
        ct = T_BOOL(h);
        arity = 0;
    } else {
        hcon *k = find_con(h, p->name);
        if (!k) hfail(h, p->line, "I don't know the constructor '%s'", p->name);
        ct = instantiate(h, &k->sc);
        arity = k->arity;
    }
    if (p->n != arity) hfail(h, p->line, "%s needs %d field(s) in a pattern, not %d", p->name, arity, p->n);
    for (int i = 0; i < p->n; i++) {
        hty *f = prune(ct);
        unify(h, p->kid[i]->line, f->a[0], infer_pat(h, p->kid[i], env), p->name);
        ct = prune(f)->a[1];
    }
    return ct;
}

static hty *infer_rhs(H *h, hn *r, henv *env) {
    if (r->kid[0]) env = infer_block(h, r->kid[0], env, 0);
    hty *t = tvar(h, 0);
    for (int i = 1; i + 1 < r->n; i += 2) {
        if (r->kid[i]) unify(h, r->kid[i]->line, T_BOOL(h), infer(h, r->kid[i], env), "a guard");
        unify(h, r->kid[i + 1]->line, t, infer(h, r->kid[i + 1], env), "this result");
    }
    return t;
}

static hty *infer_fun(H *h, hn *f, henv *env) {
    hty *t = tvar(h, 0);
    for (int e = 0; e < f->n; e++) {
        hn *eq = f->kid[e];
        henv *local = env;
        hty *params[16];
        if (f->arity > 16) hfail(h, eq->line, "Functions can have at most 16 parameters");
        for (int i = 0; i < f->arity; i++) params[i] = infer_pat(h, eq->kid[i], &local);
        hty *ft = infer_rhs(h, eq->kid[f->arity], local);
        for (int i = f->arity - 1; i >= 0; i--) ft = tfun(h, params[i], ft);
        unify(h, eq->line, t, ft, f->name);
    }
    return t;
}

static hty *infer(H *h, hn *e, henv *env) {
    switch (e->k) {
    case E_INT: return e->ty = tvar(h, 1);
    case E_FLOAT: return e->ty = T_DOUBLE(h);
    case E_CHAR: return T_CHAR(h);
    case E_STR: return tlist(h, T_CHAR(h));
    case E_VAR: {
        henv *b = lookup(env, e->name);
        if (!b) b = lookup(h->genv, e->name);
        if (!b) hfail(h, e->line, "I don't know '%s'", e->name);
        return e->ty = instantiate(h, &b->sc);
    }
    case E_CON: {
        if (!SDL_strcmp(e->name, ":")) { hty *a = tvar(h, 0); return tfun(h, a, tfun(h, tlist(h, a), tlist(h, a))); }
        if (!SDL_strcmp(e->name, "True") || !SDL_strcmp(e->name, "False")) return T_BOOL(h);
        hcon *k = find_con(h, e->name);
        if (!k) hfail(h, e->line, "I don't know the constructor '%s'", e->name);
        return instantiate(h, &k->sc);
    }
    case E_APP: {
        hty *f = infer(h, e->kid[0], env), *a = infer(h, e->kid[1], env), *r = tvar(h, 0);
        hty *pf = prune(f);
        if (pf->k == TV && pf->num) hfail(h, e->line, "A number can't take an argument (is an operator missing?)");
        if (pf->k == TC && SDL_strcmp(pf->name, "->")) {
            char b[160];
            hfail(h, e->line, "This is a %s, not a function, so it can't take an argument", show_ty(pf, b, sizeof b));
        }
        unify(h, e->kid[1]->line, f, tfun(h, a, r), "function argument");
        return r;
    }
    case E_LAM: {
        henv *local = env;
        hty *params[16];
        if (e->n - 1 > 16) hfail(h, e->line, "Too many lambda parameters");
        for (int i = 0; i < e->n - 1; i++) params[i] = infer_pat(h, e->kid[i], &local);
        hty *t = infer(h, e->kid[e->n - 1], local);
        for (int i = e->n - 2; i >= 0; i--) t = tfun(h, params[i], t);
        return t;
    }
    case E_LET: return infer(h, e->kid[1], infer_block(h, e->kid[0], env, 0));
    case E_IF: {
        unify(h, e->kid[0]->line, T_BOOL(h), infer(h, e->kid[0], env), "if's test");
        hty *t = infer(h, e->kid[1], env);
        unify(h, e->kid[2]->line, t, infer(h, e->kid[2], env), "else branch");
        return t;
    }
    case E_CASE: {
        hty *s = infer(h, e->kid[0], env), *t = tvar(h, 0);
        for (int i = 1; i < e->n; i++) {
            henv *local = env;
            unify(h, e->kid[i]->line, s, infer_pat(h, e->kid[i]->kid[0], &local), "case pattern");
            unify(h, e->kid[i]->line, t, infer_rhs(h, e->kid[i]->kid[1], local), "case result");
        }
        return t;
    }
    case E_TUPLE: {
        if (!e->n) return tcon(h, "()", 0, NULL, NULL);
        hty *t = tcon(h, ",", 0, NULL, NULL);
        for (int i = 0; i < e->n; i++) t->a[t->n++] = infer(h, e->kid[i], env);
        return t;
    }
    case E_LIST: {
        hty *el = tvar(h, 0);
        for (int i = 0; i < e->n; i++) unify(h, e->kid[i]->line, el, infer(h, e->kid[i], env), "list element");
        return tlist(h, el);
    }
    default: break;
    }
    hfail(h, e->line, "internal: cannot type this");
    return NULL;
}

/* names a pattern binds */
static void pat_names(hn *p, const char **out, int *n) {
    if ((p->k == P_VAR || p->k == P_AS) && *n < 64) out[(*n)++] = p->name;
    for (int i = 0; i < p->n; i++) if (p->kid[i]) pat_names(p->kid[i], out, n);
}

/* Local declaration block: one recursive group, generalized together. */
static henv *infer_block(H *h, hn *block, henv *env, int top) {
    (void)top;
    henv *inner = env;
    hty *types[256];
    int nb = 0;
    for (int i = 0; i < block->n; i++) {
        hn *d = block->kid[i];
        if (nb >= 200) hfail(h, d->line, "Too many definitions in one block");
        if (d->k == D_FUN) {
            hn *sig = NULL;
            for (int j = 0; j < block->n; j++)
                if (block->kid[j]->k == D_SIG)
                    for (int k = 0; k < block->kid[j]->kid[0]->n; k++)
                        if (!SDL_strcmp(block->kid[j]->kid[0]->kid[k]->name, d->name)) sig = block->kid[j];
            types[i] = tvar(h, 0);
            inner = bind(h, inner, d->name, sig ? sig_scheme(h, sig, 0) : mono(types[i]));
            d->ty = sig ? (hty *)sig : NULL; /* remember the signature node */
        } else if (d->k == D_PATBIND) {
            const char *names[64];
            int n = 0;
            pat_names(d->kid[0], names, &n);
            for (int k = 0; k < n; k++) inner = bind(h, inner, names[k], mono(tvar(h, 0)));
        }
        nb++;
    }
    for (int i = 0; i < block->n; i++) {
        hn *d = block->kid[i];
        if (d->k == D_FUN) {
            hty *t = infer_fun(h, d, inner);
            henv *b = lookup(inner, d->name);
            if (d->ty) {
                hscheme rig = sig_scheme(h, (hn *)d->ty, 1);
                unify(h, d->line, rig.t, t, d->name);
            } else {
                unify(h, d->line, b->sc.t, t, d->name);
            }
        } else if (d->k == D_PATBIND) {
            henv *penv = NULL;
            hty *pt = infer_pat(h, d->kid[0], &penv);
            unify(h, d->line, pt, infer_rhs(h, d->kid[1], inner), "pattern binding");
            for (henv *p = penv; p; p = p->next) unify(h, d->line, lookup(inner, p->name)->sc.t, p->sc.t, p->name);
        }
    }
    /* generalize everything defined here */
    henv *out = env;
    for (henv *b = inner; b != env; b = b->next) {
        hn *def = NULL;
        for (int i = 0; i < block->n; i++)
            if (block->kid[i]->k == D_FUN && !SDL_strcmp(block->kid[i]->name, b->name)) def = block->kid[i];
        out = bind(h, out, b->name, def && def->ty ? b->sc : (def ? generalize(h, b->sc.t, env) : b->sc));
    }
    return out;
}

/* ======================================================================= top-level inference */
typedef struct {
    hn *fun;      /* D_FUN, or NULL for a primitive */
    hn *sig;
    int prim;     /* index into PRIMS */
    int index, low, onstack, done;
} htop;

static const char *PRIMS[] = {"+", "-", "*", "/", "div", "mod", "quot", "rem", "^", "**", "negate", "abs", "==", "/=", "<",
                              "<=", ">", ">=", "fromIntegral", "truncate", "round", "floor", "ceiling", "sqrt", "sin",
                              "cos", "atan2", "pi", "show", "error", "seq", "not", "&&", "||", "listArray", "!", "//",
                              "bounds", "elems", NULL};
static int prim_index(const char *name) {
    for (int i = 0; PRIMS[i]; i++) if (!SDL_strcmp(PRIMS[i], name)) return i;
    return -1;
}

typedef struct {
    htop t[1024];
    int n;
    int stack[1024], sp, counter;
} htops;

static htop *find_top(htops *T, const char *name) {
    for (int i = 0; i < T->n; i++) {
        const char *n = T->t[i].fun ? T->t[i].fun->name : T->t[i].sig->name;
        if (!SDL_strcmp(n, name)) return &T->t[i];
    }
    return NULL;
}

static void deps(hn *e, htops *T, int *out, int *n) {
    if (!e) return;
    if (e->k == E_VAR) {
        htop *t = find_top(T, e->name);
        if (t && t->fun && !t->sig && *n < 256) out[(*n)++] = (int)(t - T->t);
    }
    for (int i = 0; i < e->n; i++) deps(e->kid[i], T, out, n);
}

static void infer_group(H *h, htops *T, int *members, int nm) {
    henv *env = h->genv;
    hty *ts[256];
    for (int i = 0; i < nm; i++) {
        htop *t = &T->t[members[i]];
        if (t->sig) continue;
        ts[i] = tvar(h, 0);
        env = bind(h, env, t->fun->name, mono(ts[i]));
    }
    for (int i = 0; i < nm; i++) {
        htop *t = &T->t[members[i]];
        hty *it = infer_fun(h, t->fun, env);
        if (t->sig) {
            hscheme rig = sig_scheme(h, t->sig, 1);
            unify(h, t->fun->line, rig.t, it, t->fun->name);
        } else {
            unify(h, t->fun->line, ts[i], it, t->fun->name);
        }
    }
    for (int i = 0; i < nm; i++) {
        htop *t = &T->t[members[i]];
        if (!t->sig) h->genv = bind(h, h->genv, t->fun->name, generalize(h, ts[i], NULL));
    }
}

static void tarjan(H *h, htops *T, int v) {
    htop *t = &T->t[v];
    t->index = t->low = ++T->counter;
    T->stack[T->sp++] = v;
    t->onstack = 1;
    int d[256], nd = 0;
    if (t->fun) deps(t->fun, T, d, &nd);
    for (int i = 0; i < nd; i++) {
        htop *w = &T->t[d[i]];
        if (!w->index) { tarjan(h, T, d[i]); if (w->low < t->low) t->low = w->low; }
        else if (w->onstack && w->index < t->low) t->low = w->index;
    }
    if (t->low == t->index) {
        int members[256], nm = 0;
        int w;
        do {
            w = T->stack[--T->sp];
            T->t[w].onstack = 0;
            if (nm < 256) members[nm++] = w;
        } while (w != v);
        if (T->t[v].fun) infer_group(h, T, members, nm);
    }
}

/* ======================================================================= code generation */
static int emit(H *h, uint32_t ins) { return kvm_emit(h->vm, h->fn->proto, ins, h->at_line); }
static int here(H *h) { return h->vm->protos[h->fn->proto].ncode; }
static void patch(H *h, int at, int target) {
    uint32_t *code = h->vm->protos[h->fn->proto].code;
    code[at] = (code[at] & 0xFFFF) | (uint32_t)(target - (at + 1) + 32767) << 16;
}
static int jump(H *h, kop op, int reg) { return emit(h, K_ABX(op, reg, 32767)); }
static int alloc(H *h) {
    if (h->fn->freereg >= 250) hfail(h, h->at_line, "This function is too big (too many values at once)");
    int r = h->fn->freereg++;
    if (h->fn->freereg > h->fn->maxreg) h->fn->maxreg = h->fn->freereg;
    return r;
}
static int kconst(H *h, kv v) {
    int k = kvm_const(h->vm, h->fn->proto, v);
    if (k > 0xFFFF) hfail(h, h->at_line, "This program has too many constants");
    return k;
}
static void loadk(H *h, int r, kv v) { emit(h, K_ABX(OP_LOADK, r, kconst(h, v))); }
static int kname(H *h, const char *s) { return kconst(h, kvm_str(h->vm, s)); }
static void getg(H *h, int r, const char *name) { emit(h, K_ABX(OP_GETG, r, kname(h, name))); }
static void getg_hs(H *h, int r, const char *name) {
    char g[NAMELEN + 4];
    SDL_snprintf(g, sizeof g, "hs_%s", name);
    getg(h, r, g);
}

static hfn *begin_fn(H *h, const char *name, int nparams) {
    hfn *f = SDL_calloc(1, sizeof(hfn));
    f->proto = kvm_add_proto(h->vm, name);
    h->vm->protos[f->proto].nparams = nparams;
    f->freereg = f->maxreg = nparams;
    f->parent = h->fn;
    h->fn = f;
    return f;
}
static hfn *end_fn(H *h) {
    hfn *f = h->fn;
    h->vm->protos[f->proto].nregs = f->maxreg + 1;
    h->fn = f->parent;
    return f;
}

static hvar *add_var(H *h, const char *name, int reg, int boxed, int arity) {
    hfn *f = h->fn;
    if (f->nvars == 256) hfail(h, h->at_line, "Too many variables in one function");
    hvar *v = &f->vars[f->nvars++];
    SDL_strlcpy(v->name, name, NAMELEN);
    v->where = 0;
    v->idx = reg;
    v->boxed = boxed;
    v->arity = arity;
    return v;
}

/* Find a local variable, capturing it from enclosing functions if needed. */
static int find_var(H *h, hfn *f, const char *name, hvar *out) {
    for (int i = f->nvars - 1; i >= 0; i--)
        if (!SDL_strcmp(f->vars[i].name, name)) { *out = f->vars[i]; return 1; }
    for (int i = 0; i < f->nups; i++)
        if (!SDL_strcmp(f->ups[i].name, name)) { *out = f->ups[i].src; out->where = 1; out->idx = i; return 1; }
    hvar src;
    if (!f->parent || !find_var(h, f->parent, name, &src)) return 0;
    if (f->nups == 64) hfail(h, h->at_line, "A function uses too many outside values");
    SDL_strlcpy(f->ups[f->nups].name, name, NAMELEN);
    f->ups[f->nups].src = src;
    *out = src;
    out->where = 1;
    out->idx = f->nups++;
    return 1;
}

/* the slot of a variable (its box for boxed ones) into dst */
static void load_slot(H *h, hvar *v, int dst) {
    if (v->where == 0) { if (v->idx != dst) emit(h, K_ABC(OP_MOVE, dst, v->idx, 0)); }
    else emit(h, K_ABC(OP_GETUP, dst, v->idx, 0));
}
static void load_var(H *h, hvar *v, int dst) {
    load_slot(h, v, dst);
    if (v->boxed) {
        int z = alloc(h);
        loadk(h, z, kv_int(0));
        emit(h, K_ABC(OP_GETI, dst, dst, z));
        h->fn->freereg = z;
    }
}

/* Finish a child function: closure in dst (of the parent) with its captured values. */
static void close_fn(H *h, hfn *child, int dst) {
    emit(h, K_ABX(OP_CLOSURE, dst, child->proto));
    for (int i = 0; i < child->nups; i++) {
        int t = alloc(h);
        hvar src = child->ups[i].src;
        /* the source is described from the parent's point of view */
        hvar here_v;
        find_var(h, h->fn, child->ups[i].name, &here_v);
        (void)src;
        load_slot(h, &here_v, t);
        emit(h, K_ABC(OP_CAPTURE, dst, t, 0));
        h->fn->freereg = t;
    }
    SDL_free(child);
}

/* Curried wrapper C_n_k: takes 1 argument; captures the n-ary function and k earlier arguments. */
static int curry_proto(H *h, int n, int k) {
    if (h->curry[n][k]) return h->curry[n][k];
    int next = k + 1 < n ? curry_proto(h, n, k + 1) : 0;
    hfn *saved = h->fn;
    h->fn = NULL;
    begin_fn(h, "curried", 1);
    if (k + 1 == n) {
        int base = alloc(h);
        for (int i = 0; i <= k; i++) emit(h, K_ABC(OP_GETUP, base + i, i, 0)), alloc(h);
        emit(h, K_ABC(OP_MOVE, base + n, 0, 0));
        emit(h, K_ABC(OP_CALL, base, n, 0));
        emit(h, K_ABC(OP_RET, base, 1, 0));
    } else {
        int r = alloc(h), t = alloc(h);
        emit(h, K_ABX(OP_CLOSURE, r, next));
        for (int i = 0; i <= k; i++) { emit(h, K_ABC(OP_GETUP, t, i, 0)); emit(h, K_ABC(OP_CAPTURE, r, t, 0)); }
        emit(h, K_ABC(OP_CAPTURE, r, 0, 0));
        emit(h, K_ABC(OP_RET, r, 1, 0));
    }
    int proto = h->fn->proto;
    hfn *f = end_fn(h);
    SDL_free(f);
    h->fn = saved;
    h->curry[n][k] = proto;
    return proto;
}

/* Wrap the n-ary function value in fnreg (plus k argument registers args[]) as a curried closure in dst. */
static void curry_value(H *h, int dst, int fnreg, int n, int *args, int k) {
    int p = curry_proto(h, n, k);
    int f = alloc(h);
    emit(h, K_ABC(OP_MOVE, f, fnreg, 0));
    emit(h, K_ABX(OP_CLOSURE, dst, p));
    emit(h, K_ABC(OP_CAPTURE, dst, f, 0));
    for (int i = 0; i < k; i++) emit(h, K_ABC(OP_CAPTURE, dst, args[i], 0));
    h->fn->freereg = f;
}

static int cg(H *h, hn *e, int dst, int strict, int tail);
static void cg_block(H *h, hn *block);

static void force(H *h, int r) { emit(h, K_ABC(OP_FORCE, r, 0, 0)); }

/* expressions that are cheap enough to compute right away instead of making a lazy value */
static int is_cheap(hn *e) {
    return e->k == E_VAR || e->k == E_INT || e->k == E_FLOAT || e->k == E_CHAR || e->k == E_LAM ||
           (e->k == E_CON) || (e->k == E_TUPLE && e->n == 0) || (e->k == E_LIST && e->n == 0);
}

/* e as a (possibly lazy) value in dst */
static void cg_lazy(H *h, hn *e, int dst) {
    if (is_cheap(e)) { cg(h, e, dst, 0, 0); return; }
    begin_fn(h, "lazy", 0);
    int r = alloc(h);
    int line = h->at_line;
    cg(h, e, r, 1, 1);
    emit(h, K_ABC(OP_RET, r, 1, 0));
    hfn *child = end_fn(h);
    h->at_line = line;
    close_fn(h, child, dst);
    emit(h, K_ABC(OP_THUNK, dst, 0, 0));
}

typedef struct { const char *name; int arity; int global; int prim; hvar var; int is_var; int con; } head_info;

static int top_arity(H *h, const char *name, int *is_top);

static void call_native(H *h, int dst, const char *name, int *args, int n) {
    int base = alloc(h);
    getg(h, base, name);
    for (int i = 0; i < n; i++) { int r = alloc(h); emit(h, K_ABC(OP_MOVE, r, args[i], 0)); }
    emit(h, K_ABC(OP_CALL, base, n, 0));
    emit(h, K_ABC(OP_MOVE, dst, base, 0));
    h->fn->freereg = base;
}

static int simple_type(hty *t) {
    t = prune(t);
    return t->k == TV ? t->num : (!SDL_strcmp(t->name, "Int") || !SDL_strcmp(t->name, "Double") || !SDL_strcmp(t->name, "Char") || !SDL_strcmp(t->name, "Bool"));
}
static int is_double(hty *t) { t = prune(t); return t->k == TC && !SDL_strcmp(t->name, "Double"); }

/* A fully applied primitive. op: the E_VAR node (its type tells == on numbers from == on lists). */
static int cg_prim(H *h, hn *op, hn **args, int dst, int tail) {
    const char *name = op->name;
    hty *ft = prune(op->ty);
    hty *argt = ft && ft->k == TC && ft->n ? ft->a[0] : NULL;
    int a = alloc(h), b = -1;
    static const struct { const char *n; kop k; } binops[] = {
        {"+", OP_ADD}, {"-", OP_SUB}, {"*", OP_MUL}, {"/", OP_DIV}, {"div", OP_IDIV}, {"mod", OP_MOD}, {"^", OP_POW}, {"**", OP_POW}};
    if (!SDL_strcmp(name, "&&") || !SDL_strcmp(name, "||")) {
        cg(h, args[0], dst, 1, 0);
        int j = jump(h, name[0] == '&' ? OP_JZ : OP_JNZ, dst);
        cg(h, args[1], dst, 1, tail); /* a tail call: any, all and elem walk long lists */
        patch(h, j, here(h));
        h->fn->freereg = a;
        return 1;
    }
    if (!SDL_strcmp(name, "seq")) {
        cg(h, args[0], a, 1, 0);
        cg(h, args[1], dst, 1, tail); /* a tail call: foldl-style loops run in constant space */
        h->fn->freereg = a;
        return 1;
    }
    if (!SDL_strcmp(name, "pi")) { loadk(h, dst, kv_float(3.141592653589793)); h->fn->freereg = a; return 1; }
    cg(h, args[0], a, 1, 0);
    for (size_t i = 0; i < SDL_arraysize(binops); i++) {
        if (SDL_strcmp(name, binops[i].n)) continue;
        b = alloc(h);
        cg(h, args[1], b, 1, 0);
        h->at_line = op->line;
        emit(h, K_ABC(binops[i].k, dst, a, b));
        h->fn->freereg = a;
        return 1;
    }
    if (!SDL_strcmp(name, "==") || !SDL_strcmp(name, "/=") || !SDL_strcmp(name, "<") || !SDL_strcmp(name, "<=") ||
        !SDL_strcmp(name, ">") || !SDL_strcmp(name, ">=")) {
        b = alloc(h);
        cg(h, args[1], b, 1, 0);
        h->at_line = op->line;
        int eq = name[0] == '=' || name[0] == '/';
        if (argt && simple_type(argt)) {
            kop k = !SDL_strcmp(name, "==") ? OP_EQ : !SDL_strcmp(name, "/=") ? OP_NE : !SDL_strcmp(name, "<") ? OP_LT
                  : !SDL_strcmp(name, "<=") ? OP_LE : !SDL_strcmp(name, ">") ? OP_GT : OP_GE;
            emit(h, K_ABC(k, dst, a, b));
        } else if (eq) {
            int ab[2] = {a, b};
            call_native(h, dst, "_heq", ab, 2);
            if (name[0] == '/') emit(h, K_ABC(OP_NOT, dst, dst, 0));
        } else {
            int ab[2] = {a, b}, z = alloc(h);
            call_native(h, dst, "_hcmp", ab, 2);
            loadk(h, z, kv_int(0));
            kop k = !SDL_strcmp(name, "<") ? OP_LT : !SDL_strcmp(name, "<=") ? OP_LE : !SDL_strcmp(name, ">") ? OP_GT : OP_GE;
            emit(h, K_ABC(k, dst, dst, z));
        }
        h->fn->freereg = a;
        return 1;
    }
    static const char *binary[][2] = {{"quot", "_cdiv"}, {"rem", "_cmod"}, {"atan2", "atan2"}, {"listArray", "_hlistarray"},
                                      {"!", "_hindex"}, {"//", "_hupdate"}};
    for (size_t i = 0; i < SDL_arraysize(binary); i++) {
        if (SDL_strcmp(name, binary[i][0])) continue;
        b = alloc(h);
        cg(h, args[1], b, 1, 0);
        int ab[2] = {a, b};
        call_native(h, dst, binary[i][1], ab, 2);
        h->fn->freereg = a;
        return 1;
    }
    h->at_line = op->line;
    if (!SDL_strcmp(name, "negate")) emit(h, K_ABC(OP_NEG, dst, a, 0));
    else if (!SDL_strcmp(name, "not")) emit(h, K_ABC(OP_NOT, dst, a, 0));
    else if (!SDL_strcmp(name, "fromIntegral")) {
        hty *rt = ft && ft->k == TC && ft->n > 1 ? ft->a[1] : NULL;
        if (rt && is_double(rt)) call_native(h, dst, "float", &a, 1);
        else emit(h, K_ABC(OP_MOVE, dst, a, 0));
    } else {
        static const char *natives[][2] = {{"abs", "abs"}, {"truncate", "int"}, {"round", "round"}, {"floor", "_hfloor"},
                                          {"ceiling", "_hceil"}, {"sqrt", "sqrt"}, {"sin", "sin"}, {"cos", "cos"},
                                          {"show", "_hshow"}, {"error", "_herror"}, {"bounds", "_hbounds"},
                                          {"elems", "_helems"}};
        for (size_t i = 0; i < SDL_arraysize(natives); i++)
            if (!SDL_strcmp(name, natives[i][0])) call_native(h, dst, natives[i][1], &a, 1);
    }
    h->fn->freereg = a;
    return 1;
}

static int prim_arity(const char *name) {
    if (!SDL_strcmp(name, "pi")) return 0;
    static const char *unary[] = {"negate", "abs", "fromIntegral", "truncate", "round", "floor", "ceiling", "sqrt", "sin",
                                  "cos", "show", "error", "not", "bounds", "elems", NULL};
    for (int i = 0; unary[i]; i++) if (!SDL_strcmp(unary[i], name)) return 1;
    return 2;
}

/* a constructor's value: [tag, fields...]; Bool, lists and tuples have their own forms */
static int con_info(H *h, const char *name, int *tag) {
    if (!SDL_strcmp(name, "True") || !SDL_strcmp(name, "False")) { *tag = -2; return 0; }
    if (!SDL_strcmp(name, ":")) { *tag = -3; return 2; }
    hcon *k = find_con(h, name);
    *tag = k->tag;
    return k->arity;
}

static void build_con(H *h, const char *name, int tag, int *fields, int n, int dst) {
    if (tag == -2) { emit(h, K_ABC(OP_LOADBOOL, dst, !SDL_strcmp(name, "True"), 0)); return; }
    if (tag == -3) { call_native(h, dst, "cons", fields, 2); return; }
    int first = alloc(h);
    loadk(h, first, kv_int(tag));
    for (int i = 0; i < n; i++) { int r = alloc(h); emit(h, K_ABC(OP_MOVE, r, fields[i], 0)); }
    emit(h, K_ABC(OP_NEWLIST, dst, first, n + 1));
    h->fn->freereg = first;
}

static hn *mk_lambda_for(H *h, hn *headnode, int n) {
    /* \a1 .. an -> head a1 .. an */
    hn *lam = node(h, E_LAM, headnode->line);
    hn *body = headnode;
    char names[16][NAMELEN];
    for (int i = 0; i < n; i++) {
        fresh_name(h, names[i]);
        add(h, lam, named(h, P_VAR, headnode->line, names[i]));
    }
    for (int i = 0; i < n; i++) body = app(h, body, named(h, E_VAR, headnode->line, names[i]));
    add(h, lam, body);
    return lam;
}

static int cg_app(H *h, hn *e, int dst, int tail) {
    hn *args[64];
    int n = 0;
    hn *head = e;
    while (head->k == E_APP) {
        if (n == 64) hfail(h, e->line, "Too many arguments");
        args[n++] = head->kid[1];
        head = head->kid[0];
    }
    for (int i = 0; i < n / 2; i++) { hn *t = args[i]; args[i] = args[n - 1 - i]; args[n - 1 - i] = t; }
    h->at_line = e->line;
    int arity = -1, kind = 0; /* kind 1 global fn, 2 local known fn, 3 prim, 4 constructor */
    hvar v;
    int tag = 0;
    if (head->k == E_VAR) {
        int is_top = 0;
        if (find_var(h, h->fn, head->name, &v)) { if (v.arity > 0) { arity = v.arity; kind = 2; } }
        else if ((arity = top_arity(h, head->name, &is_top)) > 0 && is_top) kind = 1;
        else if (prim_index(head->name) >= 0 && prim_arity(head->name) > 0) { arity = prim_arity(head->name); kind = 3; }
        else arity = -1;
    } else if (head->k == E_CON) {
        arity = con_info(h, head->name, &tag);
        kind = 4;
    }
    if (kind && n >= arity && arity > 0) {
        if (kind == 3) {
            cg_prim(h, head, args, dst, tail && n == arity);
        } else if (kind == 4) {
            int regs[16];
            int mark = h->fn->freereg;
            for (int i = 0; i < arity; i++) { regs[i] = alloc(h); cg_lazy(h, args[i], regs[i]); }
            build_con(h, head->name, tag, regs, arity, dst);
            h->fn->freereg = mark;
        } else {
            int base = alloc(h);
            if (kind == 1) getg_hs(h, base, head->name);
            else load_var(h, &v, base);
            for (int i = 0; i < arity; i++) cg_lazy(h, args[i], alloc(h));
            h->at_line = e->line;
            if (tail && n == arity && h->fn->parent != NULL) {
                emit(h, K_ABC(OP_TAILCALL, base, arity, 0));
                emit(h, K_ABC(OP_RET, base, 1, 0));
            } else {
                emit(h, K_ABC(OP_CALL, base, arity, 0));
            }
            if (base != dst) emit(h, K_ABC(OP_MOVE, dst, base, 0));
            h->fn->freereg = base;
        }
        for (int i = arity; i < n; i++) { /* extra arguments: the result is a function */
            int base = alloc(h);
            emit(h, K_ABC(OP_MOVE, base, dst, 0));
            cg_lazy(h, args[i], alloc(h));
            emit(h, K_ABC(OP_CALL, base, 1, 0));
            emit(h, K_ABC(OP_MOVE, dst, base, 0));
            h->fn->freereg = base;
        }
        return 1;
    }
    if (kind >= 3 && arity > 0) { /* partly applied primitive or constructor: via a lambda */
        int base = alloc(h);
        cg(h, mk_lambda_for(h, head, arity), base, 0, 0);
        for (int i = 0; i < n; i++) {
            cg_lazy(h, args[i], alloc(h));
            emit(h, K_ABC(OP_CALL, base, 1, 0));
            h->fn->freereg = base + 1;
        }
        if (base != dst) emit(h, K_ABC(OP_MOVE, dst, base, 0));
        h->fn->freereg = base;
        return 1;
    }
    if (kind && arity > 0) { /* partial application */
        int fnr = alloc(h), regs[16]; /* up to 16 parameters or fields */
        if (kind == 1) getg_hs(h, fnr, head->name);
        else load_var(h, &v, fnr);
        for (int i = 0; i < n; i++) { regs[i] = alloc(h); cg_lazy(h, args[i], regs[i]); }
        curry_value(h, dst, fnr, arity, regs, n);
        h->fn->freereg = fnr;
        return 1;
    }
    /* unknown function value: apply one argument at a time */
    int base = alloc(h);
    cg(h, head, base, 1, 0);
    for (int i = 0; i < n; i++) {
        cg_lazy(h, args[i], base + 1 < 250 ? alloc(h) : base);
        h->at_line = e->line;
        emit(h, K_ABC(OP_CALL, base, 1, 0));
        h->fn->freereg = base + 1;
    }
    if (base != dst) emit(h, K_ABC(OP_MOVE, dst, base, 0));
    h->fn->freereg = base;
    return 1;
}

/* ---- pattern matching: binds variables, adds failure jumps ---- */
typedef struct { int j[256]; int n; } hfails;
static void add_fail(H *h, hfails *f, int j) {
    if (f->n == 256) hfail(h, h->at_line, "This pattern is too complicated");
    f->j[f->n++] = j;
}

static void match(H *h, hn *p, int reg, hfails *fails) {
    h->at_line = p->line;
    switch (p->k) {
    case P_VAR: add_var(h, p->name, reg, 0, 0); return;
    case P_WILD: return;
    case P_AS: add_var(h, p->name, reg, 0, 0); match(h, p->kid[0], reg, fails); return;
    case P_LIT: {
        force(h, reg);
        int t = alloc(h);
        if (p->arity == K_STR) {
            int k = alloc(h), ab[2];
            emit(h, K_ABX(OP_LOADK, k, kname(h, p->s)));
            call_native(h, k, "_hs", &k, 1);
            ab[0] = reg;
            ab[1] = k;
            call_native(h, t, "_heq", ab, 2);
        } else {
            int k = alloc(h);
            if (p->arity == K_CHAR) emit(h, K_ABX(OP_LOADK, k, kname(h, p->s)));
            else if (p->arity == K_FLOAT || (p->ty && is_double(p->ty))) loadk(h, k, kv_float(p->arity == K_FLOAT ? p->f : (double)p->i));
            else loadk(h, k, kv_int(p->i));
            emit(h, K_ABC(OP_EQ, t, reg, k));
        }
        add_fail(h, fails, jump(h, OP_JZ, t));
        return;
    }
    case P_TUPLE: case P_LIST: case P_CON: break;
    default: return;
    }
    if (p->k == P_TUPLE) {
        if (!p->n) return;
        force(h, reg);
        for (int i = 0; i < p->n; i++) {
            int r = alloc(h), k = alloc(h);
            loadk(h, k, kv_int(i + 1));
            emit(h, K_ABC(OP_GETI, r, reg, k));
            h->fn->freereg = r + 1;
            match(h, p->kid[i], r, fails);
        }
        return;
    }
    if (p->k == P_LIST) {
        int cur_r = reg;
        for (int i = 0; i < p->n; i++) {
            force(h, cur_r);
            add_fail(h, fails, jump(h, OP_JZ, cur_r));
            int hd = alloc(h), tl = alloc(h), k = alloc(h);
            loadk(h, k, kv_int(0));
            emit(h, K_ABC(OP_GETI, hd, cur_r, k));
            loadk(h, k, kv_int(1));
            emit(h, K_ABC(OP_GETI, tl, cur_r, k));
            h->fn->freereg = tl + 1;
            match(h, p->kid[i], hd, fails);
            cur_r = tl;
        }
        force(h, cur_r);
        add_fail(h, fails, jump(h, OP_JNZ, cur_r));
        return;
    }
    /* constructors */
    force(h, reg);
    if (!SDL_strcmp(p->name, "True")) { add_fail(h, fails, jump(h, OP_JZ, reg)); return; }
    if (!SDL_strcmp(p->name, "False")) { add_fail(h, fails, jump(h, OP_JNZ, reg)); return; }
    if (!SDL_strcmp(p->name, ":")) {
        add_fail(h, fails, jump(h, OP_JZ, reg));
        int hd = alloc(h), tl = alloc(h), k = alloc(h);
        loadk(h, k, kv_int(0));
        emit(h, K_ABC(OP_GETI, hd, reg, k));
        loadk(h, k, kv_int(1));
        emit(h, K_ABC(OP_GETI, tl, reg, k));
        h->fn->freereg = tl + 1;
        match(h, p->kid[0], hd, fails);
        match(h, p->kid[1], tl, fails);
        return;
    }
    hcon *c = find_con(h, p->name);
    if (c->siblings > 1) {
        int t = alloc(h), k = alloc(h);
        loadk(h, k, kv_int(0));
        emit(h, K_ABC(OP_GETI, t, reg, k));
        loadk(h, k, kv_int(c->tag));
        emit(h, K_ABC(OP_EQ, t, t, k));
        add_fail(h, fails, jump(h, OP_JZ, t));
        h->fn->freereg = t;
    }
    for (int i = 0; i < p->n; i++) {
        int r = alloc(h), k = alloc(h);
        loadk(h, k, kv_int(i + 1));
        emit(h, K_ABC(OP_GETI, r, reg, k));
        h->fn->freereg = r + 1;
        match(h, p->kid[i], r, fails);
    }
}

/* rhs (where-block + guarded results) into dst; done/fail jumps are collected */
static void cg_rhs(H *h, hn *r, int dst, int tail, hfails *done, hfails *fails) {
    int mark_vars = h->fn->nvars;
    if (r->kid[0]) cg_block(h, r->kid[0]);
    for (int i = 1; i + 1 < r->n; i += 2) {
        int skip = -1;
        if (r->kid[i]) {
            int t = alloc(h);
            cg(h, r->kid[i], t, 1, 0);
            skip = jump(h, OP_JZ, t);
            h->fn->freereg = t;
        }
        cg(h, r->kid[i + 1], dst, 1, tail);
        add_fail(h, done, jump(h, OP_JMP, 0));
        if (skip >= 0) patch(h, skip, here(h));
        else break;
    }
    if (r->kid[r->n - 2]) add_fail(h, fails, jump(h, OP_JMP, 0)); /* every guard failed */
    h->fn->nvars = mark_vars;
}

static void no_match(H *h, int dst, const char *what, int line);

/* A lazy value whose body is a whole rhs (guards, where): for x = ... without parameters. */
static void cg_lazy_rhs(H *h, hn *r, int dst, const char *what, int line) {
    int saved = h->at_line;
    begin_fn(h, what, 0);
    int res = alloc(h);
    hfails done = {{0}, 0}, fails = {{0}, 0};
    cg_rhs(h, r, res, 1, &done, &fails);
    for (int k = 0; k < fails.n; k++) patch(h, fails.j[k], here(h));
    no_match(h, res, what, line);
    for (int k = 0; k < done.n; k++) patch(h, done.j[k], here(h));
    emit(h, K_ABC(OP_RET, res, 1, 0));
    hfn *child = end_fn(h);
    h->at_line = saved;
    close_fn(h, child, dst);
    emit(h, K_ABC(OP_THUNK, dst, 0, 0));
}

static void no_match(H *h, int dst, const char *what, int line) {
    char msg[128];
    SDL_snprintf(msg, sizeof msg, "No pattern matches in %s (line %d)", what, line);
    int r = alloc(h);
    emit(h, K_ABX(OP_LOADK, r, kname(h, msg)));
    call_native(h, dst, "_herror", &r, 1);
    h->fn->freereg = r;
}

/* Body of a function whose parameters are in registers 0..arity-1. */
static void cg_equations(H *h, hn *f) {
    int result = alloc(h);
    hfails done = {{0}, 0};
    for (int e = 0; e < f->n; e++) {
        hn *eq = f->kid[e];
        hfails fails = {{0}, 0};
        int mark_vars = h->fn->nvars, mark_reg = h->fn->freereg;
        for (int i = 0; i < f->arity; i++) match(h, eq->kid[i], i, &fails);
        cg_rhs(h, eq->kid[f->arity], result, 1, &done, &fails);
        for (int i = 0; i < fails.n; i++) patch(h, fails.j[i], here(h));
        h->fn->nvars = mark_vars;
        h->fn->freereg = mark_reg;
    }
    no_match(h, result, f->name, f->line);
    for (int i = 0; i < done.n; i++) patch(h, done.j[i], here(h));
    emit(h, K_ABC(OP_RET, result, 1, 0));
}

/* An n-ary closure for a local/top-level function definition, in dst. */
static void cg_function(H *h, hn *f, int dst, const char *pname) {
    int line = h->at_line;
    begin_fn(h, pname, f->arity);
    h->at_line = f->line;
    cg_equations(h, f);
    hfn *child = end_fn(h);
    h->at_line = line;
    close_fn(h, child, dst);
}

/* let/where: every binding gets a box first, so the definitions can refer to each other */
static void cg_block(H *h, hn *block) {
    int boxes[256];
    hn *patvars[256];
    int npv = 0;
    for (int i = 0; i < block->n; i++) {
        hn *d = block->kid[i];
        boxes[i] = -1;
        if (d->k != D_FUN && d->k != D_PATBIND) continue;
        int r = alloc(h);
        emit(h, K_ABC(OP_LOADNIL, r, 0, 0));
        emit(h, K_ABC(OP_NEWLIST, r, r, 1));
        boxes[i] = r;
        if (d->k == D_FUN) add_var(h, d->name, r, 1, d->arity);
        else {
            char hidden[NAMELEN];
            fresh_name(h, hidden);
            SDL_strlcpy(d->name, hidden, NAMELEN);
            add_var(h, hidden, r, 1, 0);
            const char *names[64];
            int n = 0;
            pat_names(d->kid[0], names, &n);
            for (int k = 0; k < n && npv < 256; k++) {
                int pr = alloc(h);
                emit(h, K_ABC(OP_LOADNIL, pr, 0, 0));
                emit(h, K_ABC(OP_NEWLIST, pr, pr, 1));
                add_var(h, names[k], pr, 1, 0);
                patvars[npv++] = d;
            }
        }
    }
    for (int i = 0; i < block->n; i++) {
        hn *d = block->kid[i];
        if (boxes[i] < 0) continue;
        int v = alloc(h), z = alloc(h);
        h->at_line = d->line;
        if (d->k == D_FUN && d->arity > 0) cg_function(h, d, v, d->name);
        else if (d->k == D_FUN) cg_lazy_rhs(h, d->kid[0]->kid[0], v, d->name, d->line);
        else {
            /* the hidden value, then one lazy selector per variable: case hidden of pat -> x */
            hn *r = d->kid[1];
            if (r->n == 3 && !r->kid[0] && !r->kid[1]) cg_lazy(h, r->kid[2], v);
            else hfail(h, d->line, "Pattern bindings can't have guards or where here");
            loadk(h, z, kv_int(0));
            emit(h, K_ABC(OP_SETI, boxes[i], z, v));
            const char *names[64];
            int n = 0;
            pat_names(d->kid[0], names, &n);
            for (int k = 0; k < n; k++) {
                hn *cs = node(h, E_CASE, d->line);
                add(h, cs, named(h, E_VAR, d->line, d->name));
                hn *alt = node(h, A_ALT, d->line), *rr = node(h, R_RHS, d->line);
                add(h, alt, d->kid[0]);
                add(h, rr, NULL);
                add(h, rr, NULL);
                add(h, rr, named(h, E_VAR, d->line, names[k]));
                add(h, alt, rr);
                add(h, cs, alt);
                hvar pv;
                find_var(h, h->fn, names[k], &pv);
                cg_lazy(h, cs, v);
                emit(h, K_ABC(OP_SETI, pv.idx, z, v));
            }
            h->fn->freereg = v;
            continue;
        }
        loadk(h, z, kv_int(0));
        emit(h, K_ABC(OP_SETI, boxes[i], z, v));
        h->fn->freereg = v;
    }
    (void)patvars;
}

static int cg(H *h, hn *e, int dst, int strict, int tail) {
    if (!e) hfail(h, h->at_line, "Pattern bindings with guards are not supported");
    h->at_line = e->line;
    int whnf = 1;
    switch (e->k) {
    case E_INT:
        if (e->ty && is_double(e->ty)) loadk(h, dst, kv_float((double)e->i));
        else loadk(h, dst, kv_int(e->i));
        break;
    case E_FLOAT: loadk(h, dst, kv_float(e->f)); break;
    case E_CHAR: emit(h, K_ABX(OP_LOADK, dst, kname(h, e->s))); break;
    case E_STR: {
        int r = alloc(h);
        emit(h, K_ABX(OP_LOADK, r, kname(h, e->s)));
        call_native(h, dst, "_hs", &r, 1);
        h->fn->freereg = r;
        break;
    }
    case E_VAR: {
        hvar v;
        int is_top = 0;
        if (find_var(h, h->fn, e->name, &v)) {
            int fnr = alloc(h);
            load_var(h, &v, v.arity > 0 ? fnr : dst);
            if (v.arity > 0) curry_value(h, dst, fnr, v.arity, NULL, 0);
            else whnf = 0;
            h->fn->freereg = fnr;
        } else if (top_arity(h, e->name, &is_top) >= 0 && is_top) {
            int a = top_arity(h, e->name, &is_top);
            if (a > 0) {
                int fnr = alloc(h);
                getg_hs(h, fnr, e->name);
                curry_value(h, dst, fnr, a, NULL, 0);
                h->fn->freereg = fnr;
            } else {
                getg_hs(h, dst, e->name);
                whnf = 0;
            }
        } else if (!SDL_strcmp(e->name, "pi")) {
            loadk(h, dst, kv_float(3.141592653589793));
        } else {
            cg(h, mk_lambda_for(h, e, prim_arity(e->name)), dst, strict, 0);
        }
        break;
    }
    case E_CON: {
        int tag, arity = con_info(h, e->name, &tag);
        if (arity == 0) build_con(h, e->name, tag, NULL, 0, dst);
        else cg(h, mk_lambda_for(h, e, arity), dst, strict, 0);
        break;
    }
    case E_APP: cg_app(h, e, dst, tail); break;
    case E_LAM: {
        hn f = {0};
        hn eq = {0}, rhsn = {0};
        hn *eqk[20], *rk[3];
        int n = e->n - 1;
        for (int i = 0; i < n; i++) eqk[i] = e->kid[i];
        rk[0] = NULL;
        rk[1] = NULL;
        rk[2] = e->kid[n];
        rhsn.k = R_RHS; rhsn.kid = rk; rhsn.n = 3; rhsn.line = e->line;
        eqk[n] = &rhsn;
        eq.k = D_EQN; eq.kid = eqk; eq.n = n + 1; eq.line = e->line;
        hn *fk[1] = {&eq};
        f.k = D_FUN; f.kid = fk; f.n = 1; f.arity = n; f.line = e->line;
        SDL_strlcpy(f.name, "lambda", NAMELEN);
        int fnr = alloc(h);
        cg_function(h, &f, fnr, "lambda");
        curry_value(h, dst, fnr, n, NULL, 0);
        h->fn->freereg = fnr;
        break;
    }
    case E_LET: {
        int mark_vars = h->fn->nvars, mark_reg = h->fn->freereg;
        cg_block(h, e->kid[0]);
        whnf = cg(h, e->kid[1], dst, strict, tail);
        h->fn->nvars = mark_vars;
        h->fn->freereg = mark_reg;
        return whnf || !strict ? whnf : (force(h, dst), 1);
    }
    case E_IF: {
        int t = alloc(h);
        cg(h, e->kid[0], t, 1, 0);
        int j = jump(h, OP_JZ, t);
        h->fn->freereg = t;
        cg(h, e->kid[1], dst, 1, tail);
        int out = jump(h, OP_JMP, 0);
        patch(h, j, here(h));
        cg(h, e->kid[2], dst, 1, tail);
        patch(h, out, here(h));
        break;
    }
    case E_CASE: {
        int s = alloc(h);
        cg_lazy(h, e->kid[0], s);
        hfails done = {{0}, 0};
        for (int i = 1; i < e->n; i++) {
            hfails fails = {{0}, 0};
            int mark_vars = h->fn->nvars, mark_reg = h->fn->freereg;
            match(h, e->kid[i]->kid[0], s, &fails);
            cg_rhs(h, e->kid[i]->kid[1], dst, tail, &done, &fails);
            for (int k = 0; k < fails.n; k++) patch(h, fails.j[k], here(h));
            h->fn->nvars = mark_vars;
            h->fn->freereg = mark_reg;
        }
        no_match(h, dst, "case", e->line);
        for (int i = 0; i < done.n; i++) patch(h, done.j[i], here(h));
        h->fn->freereg = s;
        break;
    }
    case E_TUPLE: {
        int regs[8];
        int mark = h->fn->freereg;
        for (int i = 0; i < e->n; i++) { regs[i] = alloc(h); cg_lazy(h, e->kid[i], regs[i]); }
        build_con(h, "", -1, regs, e->n, dst);
        h->fn->freereg = mark;
        break;
    }
    case E_LIST: {
        int acc = alloc(h);
        emit(h, K_ABC(OP_LOADNIL, acc, 0, 0));
        for (int i = e->n - 1; i >= 0; i--) {
            int pair[2];
            pair[0] = alloc(h);
            cg_lazy(h, e->kid[i], pair[0]);
            pair[1] = acc;
            call_native(h, acc, "cons", pair, 2);
            h->fn->freereg = acc + 1;
        }
        emit(h, K_ABC(OP_MOVE, dst, acc, 0));
        h->fn->freereg = acc;
        break;
    }
    default: hfail(h, e->line, "internal: cannot compile this");
    }
    if (strict && !whnf) force(h, dst);
    return 1;
}

/* ======================================================================= entry */
static htops *g_tops; /* the top-level table of the compile in progress */

static int top_arity(H *h, const char *name, int *is_top) {
    (void)h;
    htop *t = find_top(g_tops, name);
    *is_top = t && t->fun;
    return t && t->fun ? t->fun->arity : -1;
}

static void check_hook(H *h, const char *name, const char *type_src) {
    htop *t = find_top(g_tops, name);
    if (!t || !t->fun || t->fun->pre) return;
    henv *b = lookup(h->genv, name);
    /* parse the expected type from a tiny source */
    htok *saved = h->tk;
    int sn = h->ntk, sc = h->cap, sp = h->pos;
    h->tk = NULL;
    h->ntk = h->cap = h->pos = 0;
    htok *raw;
    int nraw;
    lex_raw(h, type_src, 1, &raw, &nraw);
    for (int i = 0; i < nraw; i++) push_tok(h, raw[i]);
    SDL_free(raw);
    h->raw = NULL;
    h->nraw = 0;
    tvmap m[16];
    int nm = 0;
    hty *want = to_ty(h, type_(h), m, &nm, 1);
    for (int i = 0; i < h->ntk; i++) SDL_free(h->tk[i].str);
    SDL_free(h->tk);
    h->tk = saved;
    h->ntk = sn;
    h->cap = sc;
    h->pos = sp;
    hty *got = instantiate(h, &b->sc);
    char w[160];
    if (unify_(want, got)) hfail(h, t->fun->line, "%s must have the type %s", name, show_ty(want, w, sizeof w));
}

static void parse_source(H *h, const char *src, int pre) {
    htok *raw;
    int nraw;
    lex_raw(h, src, pre, &raw, &nraw);
    for (int i = 0; i < h->ntk; i++) SDL_free(h->tk[i].str);
    h->ntk = h->pos = 0;
    layout(h, raw, nraw);
    SDL_free(raw);
    h->raw = NULL;
    h->nraw = 0;
    if (accept(h, "module")) {
        if (!is_conid(cur(h))) hfail(h, line_of(h), "Expected the module's name");
        h->pos++;
        expect(h, "where");
    }
    hn *b = decl_block(h, 1);
    if (cur(h)->k != K_EOF) hfail(h, line_of(h), "I didn't expect '%s' here", cur(h)->s);
    for (int i = 0; i < b->n; i++) {
        if (h->ntop == 2048) hfail(h, b->kid[i]->line, "This program is too big");
        h->top[h->ntop++] = b->kid[i];
    }
}

int kite_compile_haskell(kvm *vm, const char *prelude, const char *src, char *err, int errsz, int *line) {
    H *h = SDL_calloc(1, sizeof(H));
    h->parsing_pre = 0;
    htops *T = SDL_calloc(1, sizeof(htops));
    h->vm = vm;
    h->err = err;
    h->errsz = errsz;
    h->errline = line;
    *line = 0;
    int rc = -1;
    static const struct { const char *op; int p, a; } FIX[] = {
        {".", 9, 1}, {"!!", 9, 0}, {"^", 8, 1}, {"**", 8, 1}, {"*", 7, 0}, {"/", 7, 0}, {"div", 7, 0}, {"mod", 7, 0},
        {"quot", 7, 0}, {"rem", 7, 0}, {"+", 6, 0}, {"-", 6, 0}, {":", 5, 1}, {"++", 5, 1}, {"==", 4, 2}, {"/=", 4, 2},
        {"<", 4, 2}, {"<=", 4, 2}, {">", 4, 2}, {">=", 4, 2}, {"elem", 4, 2}, {"notElem", 4, 2}, {"&&", 3, 1},
        {"||", 2, 1}, {"$", 0, 1}, {"seq", 0, 1}, {"!", 9, 0}, {"//", 9, 0}};
    if (setjmp(h->jb) == 0) {
        for (size_t i = 0; i < SDL_arraysize(FIX); i++) add_fix(h, FIX[i].op, FIX[i].p, FIX[i].a);
        h->parsing_pre = 1;
        if (prelude) parse_source(h, prelude, 1);
        h->parsing_pre = 0;
        int user_from = h->ntop;
        parse_source(h, src, 0);
        /* types: data, synonyms */
        for (int i = 0; i < h->ntop; i++) if (h->top[i]->k == D_DATA) declare_data(h, h->top[i]);
        for (int i = 0; i < h->ntop; i++) {
            hn *d = h->top[i];
            if (d->k != D_SYN) continue;
            if (h->nsyn == 64) hfail(h, d->line, "Too many type synonyms");
            SDL_strlcpy(h->syn[h->nsyn].name, d->name, NAMELEN);
            h->syn[h->nsyn].nvars = d->kid[0]->n;
            for (int k = 0; k < d->kid[0]->n && k < 8; k++) SDL_strlcpy(h->syn[h->nsyn].vars[k], d->kid[0]->kid[k]->name, NAMELEN);
            h->syn[h->nsyn].body = d->kid[1];
            h->nsyn++;
        }
        for (int i = 0; i < h->ntop; i++) if (h->top[i]->k == D_DATA) data_constructors(h, h->top[i]);
        /* functions and signatures */
        for (int i = 0; i < h->ntop; i++) {
            hn *d = h->top[i];
            if (d->k != D_FUN) continue;
            if (find_top(T, d->name)) hfail(h, d->line, "%s is defined twice", d->name);
            if (T->n == 1024) hfail(h, d->line, "Too many definitions");
            if (prim_index(d->name) >= 0 && !d->pre) hfail(h, d->line, "%s is built in; give your function another name", d->name);
            T->t[T->n++].fun = d;
        }
        for (int i = 0; i < h->ntop; i++) {
            hn *d = h->top[i];
            if (d->k != D_SIG) continue;
            for (int k = 0; k < d->kid[0]->n; k++) {
                const char *name = d->kid[0]->kid[k]->name;
                htop *t = find_top(T, name);
                if (t) {
                    if (t->sig) hfail(h, d->line, "%s has two type signatures", name);
                    t->sig = d;
                } else if (d->pre && prim_index(name) >= 0) {
                    h->genv = bind(h, h->genv, name, sig_scheme(h, d, 0));
                } else {
                    hfail(h, d->line, "%s has a type signature but no definition", name);
                }
            }
        }
        for (int i = 0; i < T->n; i++)
            if (T->t[i].sig) h->genv = bind(h, h->genv, T->t[i].fun->name, sig_scheme(h, T->t[i].sig, 0));
        g_tops = T;
        for (int i = 0; i < T->n; i++) if (!T->t[i].index) tarjan(h, T, i);
        (void)user_from;
        /* the game hooks have fixed types */
        check_hook(h, "start", "Int -> [Effect]");
        check_hook(h, "enemy", "Double -> Move");
        check_hook(h, "collect", "String -> [Effect]");
        check_hook(h, "defeat", "String -> [Effect]");
        check_hook(h, "picture", "Int -> [Shape]");
        {
            htop *ti = find_top(T, "initial"), *ts = find_top(T, "step"), *tv = find_top(T, "view");
            if ((ti && !ti->fun->pre) || (ts && !ts->fun->pre) || (tv && !tv->fun->pre)) {
                if (!ti || !ts || !tv) hfail(h, 0, "A game with a world needs all three: initial, step and view");
                hty *s = instantiate(h, &lookup(h->genv, "initial")->sc);
                char w[160];
                hty *st = tfun(h, tcon(h, "Input", 0, NULL, NULL), tfun(h, s, s));
                if (unify_(st, instantiate(h, &lookup(h->genv, "step")->sc)))
                    hfail(h, ts->fun->line, "step must have the type Input -> %s", show_ty(tfun(h, s, s), w, sizeof w));
                hty *vt = tfun(h, s, tlist(h, tcon(h, "Shape", 0, NULL, NULL)));
                if (unify_(vt, instantiate(h, &lookup(h->genv, "view")->sc)))
                    hfail(h, tv->fun->line, "view must have the type %s", show_ty(vt, w, sizeof w));
            }
        }
        /* code */
        h->fn = NULL;
        begin_fn(h, "main", 0);
        h->vm->protos[h->fn->proto].nparams = 0;
        {
            kv names = klist_new(&vm->heap, h->ncons);
            for (int i = 0; i < h->ncons; i++) klist_push(&vm->heap, KLIST(names), kvm_str(vm, h->cons[i].name));
            int r = alloc(h);
            emit(h, K_ABX(OP_LOADK, r, kconst(h, names)));
            emit(h, K_ABX(OP_SETG, r, kname(h, "_hcnames")));
            h->fn->freereg = 0;
        }
        for (int i = 0; i < T->n; i++) {
            hn *f = T->t[i].fun;
            char g[NAMELEN + 4];
            SDL_snprintf(g, sizeof g, "hs_%s", f->name);
            int r = alloc(h);
            h->at_line = f->line;
            if (f->arity > 0) {
                cg_function(h, f, r, f->name);
            } else {
                cg_lazy_rhs(h, f->kid[0]->kid[0], r, f->name, f->line);
            }
            emit(h, K_ABX(OP_SETG, r, kname(h, g)));
            h->fn->freereg = 0;
        }
        emit(h, K_ABC(OP_RET, 0, 0, 0));
        rc = h->fn->proto;
        SDL_free(end_fn(h));
    }
    while (h->fn) SDL_free(end_fn(h));
    for (int i = 0; i < h->nraw; i++) SDL_free(h->raw[i].str);
    SDL_free(h->raw);
    for (int i = 0; i < h->ntk; i++) SDL_free(h->tk[i].str);
    SDL_free(h->tk);
    for (int i = 0; i < h->nmem; i++) SDL_free(h->mem[i]);
    SDL_free(h->mem);
    SDL_free(T);
    SDL_free(h);
    g_tops = NULL;
    return rc;
}
