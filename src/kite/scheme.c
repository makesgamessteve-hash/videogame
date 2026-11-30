#include "kite/scheme.h"
#include <SDL3/SDL.h>
#include <setjmp.h>
#include <stdarg.h>
#include <stdlib.h>

/* KITE Scheme: a subset of R7RS-small compiled to KITE-16 bytecode.
   define, lambda, if, cond, case, and, or, when, unless, let, let*, letrec, named let, begin, set!,
   quote; closures (captured variables that change are boxed); proper tail calls. '() is None,
   symbols are texts, vectors are KITE lists, (/ 7 2) is 3.5 (no fractions). */

/* ---------------- reader ---------------- */
typedef enum { N_INT, N_FLOAT, N_STR, N_SYM, N_BOOL, N_LIST } nkind;
typedef struct bind bind;
typedef struct node {
    nkind k;
    int line, n, cap;
    int64_t i;
    double f;
    char *s;
    struct node **kid;
    bind *b;        /* symbols: the local variable they mean (NULL = global) */
    struct lam *lam; /* lambda forms: their scope info */
} node;

struct bind {
    char name[40];
    struct lam *owner;
    int captured, mutated, boxed, live; /* live: has its register in the current function */
    int reg;        /* register inside the owner */
    bind *next_all;
};

typedef struct lam {
    bind *free[64];   /* captured from outside, in capture order */
    int nfree;
    struct lam *parent;
} lam;

typedef struct {
    kvm *vm;
    const char *p;
    int line;
    node **all;
    int nall, capall;
    bind *binds;
    lam *lams[256];
    int nlams;
    /* codegen */
    int proto, freereg, maxreg;
    lam *cur;
    jmp_buf jb;
    char *err;
    int errsz, *errline, at_line;
} S;

static void fail_at(S *s, int line, const char *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    SDL_vsnprintf(s->err, (size_t)s->errsz, fmt, ap);
    va_end(ap);
    *s->errline = line;
    longjmp(s->jb, 1);
}

static node *mk(S *s, nkind k, int line) {
    node *n = SDL_calloc(1, sizeof(node));
    n->k = k;
    n->line = line;
    if (s->nall == s->capall) {
        s->capall = s->capall ? s->capall * 2 : 256;
        s->all = SDL_realloc(s->all, sizeof(node *) * (size_t)s->capall);
    }
    s->all[s->nall++] = n;
    return n;
}
static void add_kid(node *l, node *k) {
    if (l->n == l->cap) {
        l->cap = l->cap ? l->cap * 2 : 4;
        l->kid = SDL_realloc(l->kid, sizeof(node *) * (size_t)l->cap);
    }
    l->kid[l->n++] = k;
}

static void skip_space(S *s) {
    for (;;) {
        char c = *s->p;
        if (c == '\n') { s->line++; s->p++; }
        else if (c == ' ' || c == '\t' || c == '\r') s->p++;
        else if (c == ';') { while (*s->p && *s->p != '\n') s->p++; }
        else if (c == '#' && s->p[1] == '|') {
            s->p += 2;
            while (*s->p && !(s->p[0] == '|' && s->p[1] == '#')) { if (*s->p == '\n') s->line++; s->p++; }
            if (!*s->p) fail_at(s, s->line, "A #| comment is never closed with |#");
            s->p += 2;
        } else return;
    }
}

static int delim(char c) { return !c || c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == '(' || c == ')' || c == '[' || c == ']' || c == '"' || c == ';'; }

static node *read_datum(S *s);

static node *read_list(S *s, char close) {
    node *l = mk(s, N_LIST, s->line);
    for (;;) {
        skip_space(s);
        if (!*s->p) fail_at(s, l->line, "A ( is never closed with )");
        if (*s->p == ')' || *s->p == ']') {
            if (*s->p != close) fail_at(s, s->line, "This %c should be %c", *s->p, close);
            s->p++;
            return l;
        }
        if (*s->p == '.' && delim(s->p[1])) fail_at(s, s->line, "Dotted pairs like (a . b) can't be written here; use (cons a b)");
        add_kid(l, read_datum(s));
    }
}

static node *wrap(S *s, const char *sym, node *d, int line) {
    node *l = mk(s, N_LIST, line), *q = mk(s, N_SYM, line);
    q->s = SDL_strdup(sym);
    add_kid(l, q);
    add_kid(l, d);
    return l;
}

static node *read_datum(S *s) {
    skip_space(s);
    int line = s->line;
    char c = *s->p;
    if (!c) fail_at(s, line, "The program ends too early");
    if (c == '(' || c == '[') { s->p++; return read_list(s, c == '(' ? ')' : ']'); }
    if (c == ')' || c == ']') fail_at(s, line, "There is a %c without its opening partner", c);
    if (c == '\'') { s->p++; return wrap(s, "quote", read_datum(s), line); }
    if (c == '`' || c == ',') fail_at(s, line, "Quasiquote (` and ,) is not supported in KITE Scheme");
    if (c == '"') {
        s->p++;
        char buf[512];
        int n = 0;
        while (*s->p && *s->p != '"') {
            char ch = *s->p++;
            if (ch == '\n') s->line++;
            if (ch == '\\' && *s->p) { ch = *s->p++; ch = ch == 'n' ? '\n' : ch == 't' ? '\t' : ch; }
            if (n < 511) buf[n++] = ch;
        }
        if (*s->p != '"') fail_at(s, line, "A text is missing its closing \"");
        s->p++;
        buf[n] = 0;
        node *d = mk(s, N_STR, line);
        d->s = SDL_strdup(buf);
        return d;
    }
    if (c == '#') {
        if (s->p[1] == ';') { s->p += 2; read_datum(s); return read_datum(s); }
        if (s->p[1] == '\\') {
            s->p += 2;
            if (!*s->p) fail_at(s, line, "#\\ needs a character after it");
            char buf[16];
            int n = 0;
            do { if (n < 15) buf[n++] = *s->p; s->p++; } while (!delim(*s->p));
            buf[n] = 0;
            node *d = mk(s, N_STR, line);
            d->s = SDL_strdup(!SDL_strcmp(buf, "space") ? " " : !SDL_strcmp(buf, "newline") ? "\n" : buf);
            if (n > 1 && SDL_strcmp(buf, "space") && SDL_strcmp(buf, "newline")) fail_at(s, line, "Unknown character #\\%s", buf);
            return d;
        }
        if (s->p[1] == '(') fail_at(s, line, "Write vectors as (vector 1 2 3)");
        const char *st = s->p;
        while (!delim(*s->p)) s->p++;
        int n = (int)(s->p - st);
        node *d = mk(s, N_BOOL, line);
        if ((n == 2 && st[1] == 't') || (n == 5 && !SDL_strncmp(st, "#true", 5))) d->i = 1;
        else if ((n == 2 && st[1] == 'f') || (n == 6 && !SDL_strncmp(st, "#false", 6))) d->i = 0;
        else fail_at(s, line, "I don't know %.*s", n, st);
        return d;
    }
    const char *st = s->p;
    while (!delim(*s->p)) s->p++;
    int n = (int)(s->p - st);
    char buf[64];
    if (n > 39) fail_at(s, line, "This name is too long");
    SDL_memcpy(buf, st, (size_t)n);
    buf[n] = 0;
    char *end;
    if ((SDL_isdigit(buf[0]) || ((buf[0] == '-' || buf[0] == '+' || buf[0] == '.') && (SDL_isdigit(buf[1]) || (buf[1] == '.' && SDL_isdigit(buf[2])))))) {
        double v = strtod(buf, &end);
        if (*end) fail_at(s, line, "'%s' is not a number", buf);
        int is_float = SDL_strchr(buf, '.') || SDL_strchr(buf, 'e') || SDL_strchr(buf, 'E');
        node *d = mk(s, is_float ? N_FLOAT : N_INT, line);
        if (is_float) d->f = v; else d->i = strtoll(buf, NULL, 10);
        return d;
    }
    node *d = mk(s, N_SYM, line);
    d->s = SDL_strdup(buf);
    return d;
}

/* ---------------- scope analysis ---------------- */
typedef struct env { bind *b[128]; int n; struct env *up; lam *owner; } env;

static int is_sym(node *n, const char *s) { return n && n->k == N_SYM && !SDL_strcmp(n->s, s); }
static int head_is(node *n, const char *s) { return n->k == N_LIST && n->n > 0 && is_sym(n->kid[0], s); }

static bind *new_bind(S *s, env *e, node *name) {
    if (name->k != N_SYM) fail_at(s, name->line, "Expected a name here");
    for (int i = 0; i < e->n; i++)
        if (!SDL_strcmp(e->b[i]->name, name->s)) return name->b = e->b[i]; /* same scope: reuse (redefine) */
    if (e->n == 128) fail_at(s, name->line, "Too many variables here");
    bind *b = SDL_calloc(1, sizeof(bind));
    SDL_strlcpy(b->name, name->s, sizeof b->name);
    b->owner = e->owner;
    b->next_all = s->binds;
    s->binds = b;
    e->b[e->n++] = b;
    name->b = b;
    return b;
}

static bind *lookup(env *e, const char *name) {
    for (; e; e = e->up)
        for (int i = e->n - 1; i >= 0; i--)
            if (!SDL_strcmp(e->b[i]->name, name)) return e->b[i];
    return NULL;
}

static void note_free(S *s, lam *l, bind *b) {
    for (lam *x = l; x && x != b->owner; x = x->parent) {
        int found = 0;
        for (int i = 0; i < x->nfree; i++) found |= x->free[i] == b;
        if (!found) {
            if (x->nfree == 64) fail_at(s, 0, "A function uses too many outside variables");
            x->free[x->nfree++] = b;
        }
    }
}

static void resolve(S *s, node *n, env *e);

static void resolve_body(S *s, node **forms, int count, env *e) {
    /* internal defines are visible in the whole body (letrec*) and assigned later: mutated */
    for (int i = 0; i < count; i++) {
        node *f = forms[i];
        if (head_is(f, "define") && f->n >= 2) {
            node *name = f->kid[1]->k == N_LIST && f->kid[1]->n ? f->kid[1]->kid[0] : f->kid[1];
            if (e->owner) new_bind(s, e, name)->mutated = 1;
        }
    }
    for (int i = 0; i < count; i++) resolve(s, forms[i], e);
}

static lam *new_lam(S *s, lam *parent) {
    if (s->nlams == 256) fail_at(s, 0, "Too many functions");
    lam *l = SDL_calloc(1, sizeof(lam));
    l->parent = parent;
    s->lams[s->nlams++] = l;
    return l;
}

static void resolve_lambda(S *s, node *n, node *params, node **body, int nbody, env *e) {
    lam *l = new_lam(s, e->owner);
    n->lam = l;
    env inner = {.up = e, .owner = l};
    if (params->k != N_LIST) fail_at(s, params->line, "Functions with any number of arguments (rest args) are not supported");
    for (int i = 0; i < params->n; i++) new_bind(s, &inner, params->kid[i]); /* (f . rest) never gets past the reader */
    if (nbody == 0) fail_at(s, n->line, "This function has no body");
    resolve_body(s, body, nbody, &inner);
}

static void resolve(S *s, node *n, env *e) {
    if (n->k == N_SYM) {
        bind *b = lookup(e, n->s);
        n->b = b;
        if (b && b->owner != e->owner) { b->captured = 1; note_free(s, e->owner, b); }
        return;
    }
    if (n->k != N_LIST) return;
    if (n->n == 0) fail_at(s, n->line, "() needs a quote: '()");
    node *h = n->kid[0];
    if (h->k == N_SYM && !lookup(e, h->s)) {
        if (!SDL_strcmp(h->s, "quote")) return;
        if (!SDL_strcmp(h->s, "define")) {
            if (n->n < 3) fail_at(s, n->line, "(define name value) needs a name and a value");
            if (n->kid[1]->k == N_LIST) { /* (define (f args) body) */
                node *sig = n->kid[1];
                if (!sig->n || sig->kid[0]->k != N_SYM) fail_at(s, n->line, "(define (name ...) ...) needs a name");
                resolve(s, sig->kid[0], e);
                node params = *sig;
                params.kid = sig->kid + 1;
                params.n = sig->n - 1;
                resolve_lambda(s, n, &params, n->kid + 2, n->n - 2, e);
            } else {
                if (n->kid[1]->k != N_SYM) fail_at(s, n->line, "(define name value) needs a name");
                if (n->n != 3) fail_at(s, n->line, "(define name value) takes one value");
                resolve(s, n->kid[1], e);
                resolve(s, n->kid[2], e);
            }
            return;
        }
        if (!SDL_strcmp(h->s, "lambda")) {
            if (n->n < 3) fail_at(s, n->line, "(lambda (args) body) needs arguments and a body");
            resolve_lambda(s, n, n->kid[1], n->kid + 2, n->n - 2, e);
            return;
        }
        if (!SDL_strcmp(h->s, "set!")) {
            if (n->n != 3 || n->kid[1]->k != N_SYM) fail_at(s, n->line, "(set! name value)");
            resolve(s, n->kid[1], e);
            if (n->kid[1]->b) n->kid[1]->b->mutated = 1;
            resolve(s, n->kid[2], e);
            return;
        }
        if (!SDL_strcmp(h->s, "let") || !SDL_strcmp(h->s, "let*") || !SDL_strcmp(h->s, "letrec") || !SDL_strcmp(h->s, "letrec*")) {
            int named = n->n >= 3 && n->kid[1]->k == N_SYM;
            node *binds = n->kid[named ? 2 : 1];
            if (n->n < (named ? 4 : 3) || binds->k != N_LIST) fail_at(s, n->line, "(let ((name value) ...) body)");
            for (int i = 0; i < binds->n; i++)
                if (binds->kid[i]->k != N_LIST || binds->kid[i]->n != 2 || binds->kid[i]->kid[0]->k != N_SYM)
                    fail_at(s, binds->line, "Each binding looks like (name value)");
            if (named) {
                /* (let loop ((x 1)) body) = loop is a local function, then called */
                env outer = {.up = e, .owner = e->owner};
                new_bind(s, &outer, n->kid[1])->mutated = 1;
                for (int i = 0; i < binds->n; i++) resolve(s, binds->kid[i]->kid[1], e);
                node params = {.k = N_LIST, .line = binds->line};
                node *pk[64];
                if (binds->n > 64) fail_at(s, n->line, "Too many loop variables");
                for (int i = 0; i < binds->n; i++) pk[i] = binds->kid[i]->kid[0];
                params.kid = pk;
                params.n = binds->n;
                resolve_lambda(s, n, &params, n->kid + 3, n->n - 3, &outer);
                return;
            }
            env inner = {.up = e, .owner = e->owner};
            int rec = !SDL_strncmp(h->s, "letrec", 6), seq = !SDL_strcmp(h->s, "let*");
            if (rec) for (int i = 0; i < binds->n; i++) new_bind(s, &inner, binds->kid[i]->kid[0])->mutated = 1;
            for (int i = 0; i < binds->n; i++) {
                resolve(s, binds->kid[i]->kid[1], rec || seq ? &inner : e);
                if (!rec) {
                    if (seq) new_bind(s, &inner, binds->kid[i]->kid[0]);
                }
            }
            if (!rec && !seq) for (int i = 0; i < binds->n; i++) new_bind(s, &inner, binds->kid[i]->kid[0]);
            /* let* allows the same name twice: each new_bind above reused the scope slot */
            resolve_body(s, n->kid + 2, n->n - 2, &inner);
            return;
        }
        if (!SDL_strcmp(h->s, "cond")) {
            for (int i = 1; i < n->n; i++) {
                node *cl = n->kid[i];
                if (cl->k != N_LIST || cl->n == 0) fail_at(s, cl->line, "Each cond clause looks like (test body...)");
                for (int j = is_sym(cl->kid[0], "else") ? 1 : 0; j < cl->n; j++) resolve(s, cl->kid[j], e);
            }
            return;
        }
        if (!SDL_strcmp(h->s, "case")) {
            if (n->n < 2) fail_at(s, n->line, "(case value clauses...)");
            resolve(s, n->kid[1], e);
            for (int i = 2; i < n->n; i++) {
                node *cl = n->kid[i];
                if (cl->k != N_LIST || cl->n < 2) fail_at(s, cl->line, "Each case clause looks like ((values...) body...)");
                for (int j = 1; j < cl->n; j++) resolve(s, cl->kid[j], e);
            }
            return;
        }
    }
    for (int i = 0; i < n->n; i++) resolve(s, n->kid[i], e);
}

/* ---------------- code generation ---------------- */
static int emit(S *s, uint32_t ins) { return kvm_emit(s->vm, s->proto, ins, s->at_line); }
static int here(S *s) { return s->vm->protos[s->proto].ncode; }
static void patch(S *s, int at, int target) {
    uint32_t *code = s->vm->protos[s->proto].code;
    code[at] = (code[at] & 0xFFFF) | (uint32_t)(target - (at + 1) + 32767) << 16;
}
static int jump(S *s, kop op, int reg) { return emit(s, K_ABX(op, reg, 32767)); }
static int alloc(S *s) {
    if (s->freereg >= 250) fail_at(s, s->at_line, "This function is too big (too many values at once)");
    int r = s->freereg++;
    if (s->freereg > s->maxreg) s->maxreg = s->freereg;
    return r;
}
static int kconst(S *s, kv v) {
    int k = kvm_const(s->vm, s->proto, v);
    if (k > 0xFFFF) fail_at(s, s->at_line, "This program has too many constants");
    return k;
}
static int kname(S *s, const char *n) { return kconst(s, kvm_str(s->vm, n)); }
static void loadk(S *s, int r, kv v) { emit(s, K_ABX(OP_LOADK, r, kconst(s, v))); }

/* Scheme names that are spelled differently in the KITE library. */
static const char *global_name(const char *n) {
    static const char *map[][2] = {{"list", "_slist"}, {"append", "_sappend"}, {"floor", "_sfloor"}, {"round", "_sround"},
                                   {"random", "_srandom"}, {"display", "print"}, {"write", "print"}, {NULL, NULL}};
    for (int i = 0; map[i][0]; i++) if (!SDL_strcmp(map[i][0], n)) return map[i][1];
    return n;
}

/* Position of b among the current function's captured variables (resolve() recorded it). */
static int upvalue_index(S *s, bind *b) {
    int i = 0;
    while (s->cur->free[i] != b) i++;
    return i;
}

/* The register or upvalue holding variable b (its box, if boxed) into dst. */
static void load_slot(S *s, bind *b, int dst) {
    if (b->owner == s->cur) { if (b->reg != dst) emit(s, K_ABC(OP_MOVE, dst, b->reg, 0)); }
    else emit(s, K_ABC(OP_GETUP, dst, upvalue_index(s, b), 0));
}

static void load_var(S *s, bind *b, int dst) {
    load_slot(s, b, dst);
    if (b->boxed) {
        int z = alloc(s);
        loadk(s, z, kv_int(0));
        emit(s, K_ABC(OP_GETI, dst, dst, z));
        s->freereg = z;
    }
}

static void store_var(S *s, bind *b, int src) {
    if (b->boxed) {
        int box = alloc(s), z = alloc(s);
        load_slot(s, b, box);
        loadk(s, z, kv_int(0));
        emit(s, K_ABC(OP_SETI, box, z, src));
        s->freereg = box;
    } else if (b->reg != src) { /* changed variables that are captured are always boxed */
        emit(s, K_ABC(OP_MOVE, b->reg, src, 0));
    }
}

/* A fresh local variable for binding b, initialised from register src (boxing if needed). */
static void bind_local(S *s, bind *b, int src) {
    b->boxed = b->captured && b->mutated;
    b->live = 1;
    b->reg = alloc(s);
    if (b->boxed) emit(s, K_ABC(OP_NEWLIST, b->reg, src, 1));
    else if (b->reg != src) emit(s, K_ABC(OP_MOVE, b->reg, src, 0));
}

static void ex(S *s, node *n, int dst, int tail);

static void quoted(S *s, node *d, int dst) {
    s->at_line = d->line;
    switch (d->k) {
    case N_INT: loadk(s, dst, kv_int(d->i)); break;
    case N_FLOAT: loadk(s, dst, kv_float(d->f)); break;
    case N_STR: case N_SYM: emit(s, K_ABX(OP_LOADK, dst, kname(s, d->s))); break;
    case N_BOOL: emit(s, K_ABC(OP_LOADBOOL, dst, (int)d->i, 0)); break;
    case N_LIST: {
        int base = alloc(s);
        emit(s, K_ABX(OP_GETG, base, kname(s, "_slist")));
        if (d->n > 200) fail_at(s, d->line, "This quoted list is too long");
        for (int i = 0; i < d->n; i++) quoted(s, d->kid[i], alloc(s));
        emit(s, K_ABC(OP_CALL, base, d->n, 0));
        emit(s, K_ABC(OP_MOVE, dst, base, 0));
        s->freereg = base;
        break;
    }
    }
}

static void body(S *s, node **forms, int count, int dst, int tail);

/* Compile a lambda (its scope info is in n->lam) into a closure in dst. */
static void lambda(S *s, node *n, const char *name, node **params, int nparams, node **forms, int nforms, int dst) {
    lam *l = n->lam;
    int proto = kvm_add_proto(s->vm, name);
    int sp = s->proto, sf = s->freereg, sm = s->maxreg;
    lam *sl = s->cur;
    s->proto = proto;
    s->cur = l;
    s->freereg = s->maxreg = nparams;
    s->vm->protos[proto].nparams = nparams;
    for (int i = 0; i < nparams; i++) {
        bind *b = params[i]->b;
        b->reg = i;
        b->live = 1;
        b->boxed = b->captured && b->mutated;
        if (i < 16) SDL_strlcpy(s->vm->protos[proto].regnames[i], b->name, 16);
    }
    for (int i = 0; i < nparams; i++)
        if (params[i]->b->boxed) emit(s, K_ABC(OP_NEWLIST, i, i, 1)); /* box in place */
    int r = alloc(s);
    body(s, forms, nforms, r, 1);
    emit(s, K_ABC(OP_RET, r, 1, 0));
    s->vm->protos[proto].nregs = s->maxreg + 1;
    s->proto = sp;
    s->cur = sl;
    s->freereg = sf;
    s->maxreg = sm;
    s->at_line = n->line;
    emit(s, K_ABX(OP_CLOSURE, dst, proto));
    for (int i = 0; i < l->nfree; i++) {
        int t = alloc(s);
        load_slot(s, l->free[i], t);
        emit(s, K_ABC(OP_CAPTURE, dst, t, 0));
        s->freereg = t;
    }
}

static void call(S *s, node *n, int dst, int tail) {
    int base = alloc(s);
    ex(s, n->kid[0], base, 0);
    if (n->n - 1 > 120) fail_at(s, n->line, "Too many arguments");
    for (int i = 1; i < n->n; i++) ex(s, n->kid[i], alloc(s), 0);
    s->at_line = n->line;
    if (tail && s->cur) {
        emit(s, K_ABC(OP_TAILCALL, base, n->n - 1, 0));
        emit(s, K_ABC(OP_RET, base, 1, 0));
    } else {
        emit(s, K_ABC(OP_CALL, base, n->n - 1, 0));
    }
    if (dst != base) emit(s, K_ABC(OP_MOVE, dst, base, 0));
    s->freereg = base;
}

/* (+ a b), (< a b)... with two arguments become single instructions. */
static int inline_op(S *s, node *n, int dst) {
    static const struct { const char *name; kop op; } ops[] = {
        {"+", OP_ADD}, {"-", OP_SUB}, {"*", OP_MUL}, {"/", OP_DIV}, {"<", OP_LT}, {">", OP_GT}, {"=", OP_EQ}, {"<=", OP_LE}, {">=", OP_GE}};
    node *h = n->kid[0];
    if (h->k != N_SYM || h->b) return 0;
    if (!SDL_strcmp(h->s, "not") && n->n == 2) {
        int t = alloc(s);
        ex(s, n->kid[1], t, 0);
        emit(s, K_ABC(OP_LOADBOOL, dst, 1, 0));
        int j = jump(s, OP_JF, t);
        emit(s, K_ABC(OP_LOADBOOL, dst, 0, 0));
        patch(s, j, here(s));
        s->freereg = t;
        return 1;
    }
    if (!SDL_strcmp(h->s, "-") && n->n == 2) {
        int t = alloc(s);
        ex(s, n->kid[1], t, 0);
        emit(s, K_ABC(OP_NEG, dst, t, 0));
        s->freereg = t;
        return 1;
    }
    if (n->n != 3) return 0;
    for (size_t i = 0; i < SDL_arraysize(ops); i++) {
        if (SDL_strcmp(h->s, ops[i].name)) continue;
        int a = alloc(s), b = alloc(s);
        ex(s, n->kid[1], a, 0);
        ex(s, n->kid[2], b, 0);
        s->at_line = n->line;
        emit(s, K_ABC(ops[i].op, dst, a, b));
        s->freereg = a;
        return 1;
    }
    return 0;
}

static void let_form(S *s, node *n, int dst, int tail) {
    const char *kw = n->kid[0]->s;
    int named = n->kid[1]->k == N_SYM;
    node *binds = n->kid[named ? 2 : 1];
    int mark = s->freereg;
    if (named) {
        /* the loop function lives in a local; then call it with the initial values */
        bind *self = n->kid[1]->b;
        int nil = alloc(s);
        emit(s, K_ABC(OP_LOADNIL, nil, 0, 0));
        bind_local(s, self, nil);
        node *pk[64];
        for (int i = 0; i < binds->n; i++) pk[i] = binds->kid[i]->kid[0];
        int f = alloc(s);
        lambda(s, n, self->name, pk, binds->n, n->kid + 3, n->n - 3, f);
        store_var(s, self, f);
        int base = alloc(s);
        emit(s, K_ABC(OP_MOVE, base, f, 0));
        for (int i = 0; i < binds->n; i++) ex(s, binds->kid[i]->kid[1], alloc(s), 0);
        emit(s, K_ABC(OP_CALL, base, binds->n, 0));
        emit(s, K_ABC(OP_MOVE, dst, base, 0));
        s->freereg = mark;
        return;
    }
    int rec = !SDL_strncmp(kw, "letrec", 6), seq = !SDL_strcmp(kw, "let*");
    if (rec) {
        int nil = alloc(s);
        emit(s, K_ABC(OP_LOADNIL, nil, 0, 0));
        for (int i = 0; i < binds->n; i++) bind_local(s, binds->kid[i]->kid[0]->b, nil);
        for (int i = 0; i < binds->n; i++) {
            int t = alloc(s);
            ex(s, binds->kid[i]->kid[1], t, 0);
            store_var(s, binds->kid[i]->kid[0]->b, t);
            s->freereg = t;
        }
    } else if (seq) {
        for (int i = 0; i < binds->n; i++) {
            int t = alloc(s);
            ex(s, binds->kid[i]->kid[1], t, 0);
            bind *b = binds->kid[i]->kid[0]->b;
            bind_local(s, b, t);
        }
    } else {
        int first = s->freereg;
        for (int i = 0; i < binds->n; i++) ex(s, binds->kid[i]->kid[1], alloc(s), 0);
        for (int i = 0; i < binds->n; i++) bind_local(s, binds->kid[i]->kid[0]->b, first + i);
    }
    int r = alloc(s);
    body(s, n->kid + 2, n->n - 2, r, tail);
    emit(s, K_ABC(OP_MOVE, dst, r, 0));
    s->freereg = mark;
}

static void cond_form(S *s, node *n, int dst, int tail) {
    int ends[128], nends = 0;
    int has_else = 0;
    for (int i = 1; i < n->n; i++) {
        node *cl = n->kid[i];
        if (is_sym(cl->kid[0], "else")) {
            if (i != n->n - 1) fail_at(s, cl->line, "else must be the last cond clause");
            body(s, cl->kid + 1, cl->n - 1, dst, tail);
            has_else = 1;
            break;
        }
        ex(s, cl->kid[0], dst, 0);
        int j = jump(s, OP_JF, dst);
        if (cl->n > 1) body(s, cl->kid + 1, cl->n - 1, dst, tail);
        if (nends == 128) fail_at(s, n->line, "Too many cond clauses");
        ends[nends++] = jump(s, OP_JMP, 0);
        patch(s, j, here(s));
    }
    if (!has_else) emit(s, K_ABC(OP_LOADNIL, dst, 0, 0));
    for (int i = 0; i < nends; i++) patch(s, ends[i], here(s));
}

static void case_form(S *s, node *n, int dst, int tail) {
    int key = alloc(s), t = alloc(s), k = alloc(s);
    ex(s, n->kid[1], key, 0);
    int ends[128], nends = 0, has_else = 0;
    for (int i = 2; i < n->n; i++) {
        node *cl = n->kid[i];
        if (is_sym(cl->kid[0], "else")) {
            body(s, cl->kid + 1, cl->n - 1, dst, tail);
            has_else = 1;
            break;
        }
        if (cl->kid[0]->k != N_LIST) fail_at(s, cl->line, "case values go in a list: ((1 2) ...)");
        int hits[64], nh = 0;
        for (int j = 0; j < cl->kid[0]->n && nh < 64; j++) {
            quoted(s, cl->kid[0]->kid[j], k);
            emit(s, K_ABC(OP_EQ, t, key, k));
            hits[nh++] = jump(s, OP_JNZ, t);
        }
        int skip = jump(s, OP_JMP, 0);
        for (int j = 0; j < nh; j++) patch(s, hits[j], here(s));
        body(s, cl->kid + 1, cl->n - 1, dst, tail);
        if (nends == 128) fail_at(s, n->line, "Too many case clauses");
        ends[nends++] = jump(s, OP_JMP, 0);
        patch(s, skip, here(s));
    }
    if (!has_else) emit(s, K_ABC(OP_LOADNIL, dst, 0, 0));
    for (int i = 0; i < nends; i++) patch(s, ends[i], here(s));
    s->freereg = key;
}

static void define_form(S *s, node *n, int dst) {
    node *target = n->kid[1];
    int t = alloc(s);
    const char *name;
    bind *b;
    if (target->k == N_LIST) {
        name = target->kid[0]->s;
        b = target->kid[0]->b;
        lambda(s, n, name, target->kid + 1, target->n - 1, n->kid + 2, n->n - 2, t);
    } else {
        name = target->s;
        b = target->b;
        ex(s, n->kid[2], t, 0);
    }
    s->at_line = n->line;
    if (b) store_var(s, b, t);
    else emit(s, K_ABX(OP_SETG, t, kname(s, global_name(name))));
    emit(s, K_ABC(OP_LOADNIL, dst, 0, 0));
    s->freereg = t;
}

static void ex(S *s, node *n, int dst, int tail) {
    s->at_line = n->line;
    switch (n->k) {
    case N_INT: case N_FLOAT: case N_STR: case N_BOOL: quoted(s, n, dst); return;
    case N_SYM:
        if (n->b) load_var(s, n->b, dst);
        else emit(s, K_ABX(OP_GETG, dst, kname(s, global_name(n->s))));
        return;
    case N_LIST: break;
    }
    node *h = n->kid[0];
    if (h->k == N_SYM && !h->b) {
        const char *k = h->s;
        if (!SDL_strcmp(k, "quote")) {
            if (n->n != 2) fail_at(s, n->line, "(quote x) takes one thing");
            quoted(s, n->kid[1], dst);
            return;
        }
        if (!SDL_strcmp(k, "if")) {
            if (n->n < 3 || n->n > 4) fail_at(s, n->line, "(if test then else)");
            ex(s, n->kid[1], dst, 0);
            int j = jump(s, OP_JF, dst);
            ex(s, n->kid[2], dst, tail);
            int out = jump(s, OP_JMP, 0);
            patch(s, j, here(s));
            if (n->n == 4) ex(s, n->kid[3], dst, tail);
            else emit(s, K_ABC(OP_LOADNIL, dst, 0, 0));
            patch(s, out, here(s));
            return;
        }
        if (!SDL_strcmp(k, "define")) {
            define_form(s, n, dst);
            return;
        }
        if (!SDL_strcmp(k, "set!")) {
            int t = alloc(s);
            ex(s, n->kid[2], t, 0);
            s->at_line = n->line;
            if (n->kid[1]->b) store_var(s, n->kid[1]->b, t);
            else emit(s, K_ABX(OP_SETG, t, kname(s, global_name(n->kid[1]->s))));
            emit(s, K_ABC(OP_LOADNIL, dst, 0, 0));
            s->freereg = t;
            return;
        }
        if (!SDL_strcmp(k, "lambda")) {
            lambda(s, n, "lambda", n->kid[1]->kid, n->kid[1]->n, n->kid + 2, n->n - 2, dst);
            return;
        }
        if (!SDL_strcmp(k, "begin")) {
            if (n->n == 1) { emit(s, K_ABC(OP_LOADNIL, dst, 0, 0)); return; }
            body(s, n->kid + 1, n->n - 1, dst, tail);
            return;
        }
        if (!SDL_strcmp(k, "let") || !SDL_strcmp(k, "let*") || !SDL_strcmp(k, "letrec") || !SDL_strcmp(k, "letrec*")) {
            let_form(s, n, dst, tail);
            return;
        }
        if (!SDL_strcmp(k, "cond")) { cond_form(s, n, dst, tail); return; }
        if (!SDL_strcmp(k, "case")) { case_form(s, n, dst, tail); return; }
        if (!SDL_strcmp(k, "and") || !SDL_strcmp(k, "or")) {
            int is_and = k[0] == 'a';
            if (n->n == 1) { emit(s, K_ABC(OP_LOADBOOL, dst, is_and, 0)); return; }
            int ends[64], ne = 0;
            for (int i = 1; i < n->n; i++) {
                ex(s, n->kid[i], dst, tail && i == n->n - 1);
                if (i < n->n - 1) {
                    if (ne == 64) fail_at(s, n->line, "Too many parts");
                    if (is_and) ends[ne++] = jump(s, OP_JF, dst);
                    else {
                        int skip = jump(s, OP_JF, dst);
                        ends[ne++] = jump(s, OP_JMP, 0);
                        patch(s, skip, here(s));
                    }
                }
            }
            for (int i = 0; i < ne; i++) patch(s, ends[i], here(s));
            return;
        }
        if (!SDL_strcmp(k, "when") || !SDL_strcmp(k, "unless")) {
            if (n->n < 3) fail_at(s, n->line, "(%s test body...)", k);
            ex(s, n->kid[1], dst, 0);
            int j;
            if (k[0] == 'w') j = jump(s, OP_JF, dst);
            else {
                int skip = jump(s, OP_JF, dst);
                j = jump(s, OP_JMP, 0);
                patch(s, skip, here(s));
            }
            body(s, n->kid + 2, n->n - 2, dst, tail);
            int out = jump(s, OP_JMP, 0);
            patch(s, j, here(s));
            emit(s, K_ABC(OP_LOADNIL, dst, 0, 0));
            patch(s, out, here(s));
            return;
        }
        static const char *unsupported[] = {"do", "call/cc", "call-with-current-continuation", "define-syntax", "let-syntax",
                                            "syntax-rules", "delay", "force", "dynamic-wind", "define-record-type", NULL};
        for (int i = 0; unsupported[i]; i++)
            if (!SDL_strcmp(k, unsupported[i])) fail_at(s, n->line, "%s is not supported in KITE Scheme", k);
        if (inline_op(s, n, dst)) return;
    }
    call(s, n, dst, tail);
}

static void body(S *s, node **forms, int count, int dst, int tail) {
    int mark = s->freereg;
    /* internal defines first get their (empty) slots */
    for (int i = 0; i < count; i++) {
        node *f = forms[i];
        if (s->cur && head_is(f, "define")) {
            bind *b = f->kid[1]->k == N_LIST ? f->kid[1]->kid[0]->b : f->kid[1]->b;
            if (b && b->owner == s->cur && !b->live) {
                int nil = alloc(s);
                emit(s, K_ABC(OP_LOADNIL, nil, 0, 0));
                bind_local(s, b, nil);
            }
        }
    }
    for (int i = 0; i < count; i++) {
        int last = i == count - 1;
        if (last) ex(s, forms[i], dst, tail);
        else {
            int t = alloc(s);
            ex(s, forms[i], t, 0);
            s->freereg = t;
        }
    }
    if (dst < mark) s->freereg = mark;
}

int kite_compile_scheme(kvm *vm, const char *src, char *err, int errsz, int *line) {
    S *s = SDL_calloc(1, sizeof(S));
    s->vm = vm;
    s->p = src;
    s->line = 1;
    s->err = err;
    s->errsz = errsz;
    s->errline = line;
    *line = 0;
    int rc = -1;
    node *top[1024];
    int ntop = 0;
    if (setjmp(s->jb) == 0) {
        for (;;) {
            skip_space(s);
            if (!*s->p) break;
            if (ntop == 1024) fail_at(s, s->line, "This program has too many top-level forms");
            top[ntop++] = read_datum(s);
        }
        env global = {0};
        resolve_body(s, top, ntop, &global);
        s->proto = kvm_add_proto(vm, "main");
        s->cur = NULL;
        for (int i = 0; i < ntop; i++) {
            int r = alloc(s);
            ex(s, top[i], r, 0);
            s->freereg = 0;
        }
        emit(s, K_ABC(OP_RET, 0, 0, 0));
        vm->protos[s->proto].nregs = s->maxreg + 1;
        rc = s->proto;
    }
    for (int i = 0; i < s->nall; i++) { SDL_free(s->all[i]->s); SDL_free(s->all[i]->kid); SDL_free(s->all[i]); }
    SDL_free(s->all);
    for (bind *b = s->binds; b;) { bind *nx = b->next_all; SDL_free(b); b = nx; }
    for (int i = 0; i < s->nlams; i++) SDL_free(s->lams[i]);
    SDL_free(s);
    return rc;
}
