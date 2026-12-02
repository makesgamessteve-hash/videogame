#include "kite/builtins.h"
#include <SDL3/SDL.h>
#include <math.h>

/* KITE Haskell runtime: deep forcing, show, equality and ordering of Haskell values.
   Representation: Int/Double/Bool are KITE numbers/bools, Char is a 1-letter text, lists are pairs
   ending in None, data values are KITE lists [tag, field...] (tag = constructor number, -1 = tuple).
   The global _hcnames lists every constructor's name by number (for show). */

static int deep(kvm *vm, kv *v, int depth) {
    if (depth > 200) return kvm_error(vm, "This value is nested too deeply");
    if (kvm_force(vm, v)) return -1;
    while (v->t == KT_PAIR) { /* lists: walk the spine without recursion */
        kpair *p = KPAIR(*v);
        if (deep(vm, &p->car, depth + 1)) return -1;
        if (kvm_force(vm, &p->cdr)) return -1;
        v = &p->cdr;
    }
    if (v->t == KT_LIST)
        for (int i = 1; i < KLIST(*v)->len; i++)
            if (deep(vm, &KLIST(*v)->a[i], depth + 1)) return -1;
    return 0;
}

static int h_force(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    if (n != 1) return kvm_error(vm, "_hforce needs 1 argument");
    if (deep(vm, &a[0], 0)) return -1;
    *ret = a[0];
    return 0;
}

static int h_list(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    if (n != 1 || deep(vm, &a[0], 0)) return n != 1 ? kvm_error(vm, "_hlist needs 1 argument") : -1;
    *ret = klist_new(&vm->heap, 4);
    for (kv x = a[0]; x.t == KT_PAIR; x = KPAIR(x)->cdr) klist_push(&vm->heap, KLIST(*ret), KPAIR(x)->car);
    return 0;
}

static int h_str(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    if (n != 1 || deep(vm, &a[0], 0)) return n != 1 ? kvm_error(vm, "_hstr needs 1 argument") : -1;
    if (a[0].t == KT_STR) { *ret = a[0]; return 0; }
    char buf[1024];
    int len = 0;
    for (kv x = a[0]; x.t == KT_PAIR && len < 1023; x = KPAIR(x)->cdr)
        if (KPAIR(x)->car.t == KT_STR && KSTR(KPAIR(x)->car)->len) buf[len++] = KSTR(KPAIR(x)->car)->s[0];
    *ret = kstr_new(&vm->heap, buf, len);
    return 0;
}

/* _hl(list): a KITE list as a Haskell list (the glue hands buttons to Haskell this way). */
static int h_l(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    if (n != 1 || a[0].t != KT_LIST) return kvm_error(vm, "_hl needs a list");
    kv out = KNIL;
    for (int i = KLIST(a[0])->len - 1; i >= 0; i--) out = kpair_new(&vm->heap, KLIST(a[0])->a[i], out);
    *ret = out;
    return 0;
}

static kv chars(kvm *vm, const char *s, int len) {
    kv out = KNIL;
    for (int i = len - 1; i >= 0; i--) out = kpair_new(&vm->heap, kstr_new(&vm->heap, s + i, 1), out);
    return out;
}

static int h_s(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    if (n != 1 || a[0].t != KT_STR) return kvm_error(vm, "_hs needs a text");
    *ret = chars(vm, KSTR(a[0])->s, KSTR(a[0])->len);
    return 0;
}

static int is_string(kv v) {
    if (v.t != KT_PAIR) return 0;
    for (; v.t == KT_PAIR; v = KPAIR(v)->cdr)
        if (KPAIR(v)->car.t != KT_STR || KSTR(KPAIR(v)->car)->len != 1) return 0;
    return 1;
}

static void put(char *buf, size_t size, const char *s) { SDL_strlcat(buf, s, size); }

/* One character the way Haskell's show writes it inside quotes q. */
static void put_char(char *buf, size_t size, char c, char q) {
    char tmp[3] = {c, 0, 0};
    if (c == '\n') put(buf, size, "\\n");
    else if (c == '\t') put(buf, size, "\\t");
    else if (c == '\\') put(buf, size, "\\\\");
    else if (c == q) { tmp[0] = '\\'; tmp[1] = c; put(buf, size, tmp); }
    else put(buf, size, tmp);
}

/* Haskell's show for Double: the shortest digits that read back the same; 0.1 <= |x| < 10^7 plain. */
static void put_double(char *buf, size_t size, double x) {
    char digits[40];
    if (x != x) { put(buf, size, "NaN"); return; }
    if (x == HUGE_VAL || x == -HUGE_VAL) { put(buf, size, x < 0 ? "-Infinity" : "Infinity"); return; }
    if (x == 0) { put(buf, size, signbit(x) ? "-0.0" : "0.0"); return; }
    int prec = 1;
    for (; prec < 17; prec++) {
        SDL_snprintf(digits, sizeof digits, "%.*e", prec - 1, x);
        if (SDL_strtod(digits, NULL) == x) break;
    }
    SDL_snprintf(digits, sizeof digits, "%.*e", prec - 1, x);
    char *e = SDL_strchr(digits, 'e');
    int exp10 = SDL_atoi(e + 1);
    *e = 0;
    char mant[24];
    int n = 0;
    for (char *p = digits; *p; p++) if (SDL_isdigit(*p)) mant[n++] = *p;
    mant[n] = 0;
    char out[64] = "";
    if (x < 0) SDL_strlcat(out, "-", sizeof out);
    double ax = x < 0 ? -x : x;
    if (ax >= 0.1 && ax < 1e7) {
        if (exp10 >= 0) {
            for (int i = 0; i <= exp10; i++) { char d[2] = {i < n ? mant[i] : '0', 0}; SDL_strlcat(out, d, sizeof out); }
            SDL_strlcat(out, ".", sizeof out);
            if (exp10 + 1 >= n) SDL_strlcat(out, "0", sizeof out);
            else SDL_strlcat(out, mant + exp10 + 1, sizeof out);
        } else { /* 0.1 <= x < 1 */
            SDL_strlcat(out, "0.", sizeof out);
            SDL_strlcat(out, mant, sizeof out);
        }
    } else {
        char d[2] = {mant[0], 0}, ex[16];
        SDL_strlcat(out, d, sizeof out);
        SDL_strlcat(out, ".", sizeof out);
        SDL_strlcat(out, n > 1 ? mant + 1 : "0", sizeof out);
        SDL_snprintf(ex, sizeof ex, "e%d", exp10);
        SDL_strlcat(out, ex, sizeof out);
    }
    put(buf, size, out);
}

static void show(kvm *vm, kv v, char *buf, size_t size, int prec) {
    char tmp[64];
    if (SDL_strlen(buf) >= size - 1) return;
    switch (v.t) {
    case KT_INT:
        SDL_snprintf(tmp, sizeof tmp, prec > 10 && v.u.i < 0 ? "(%lld)" : "%lld", (long long)v.u.i);
        put(buf, size, tmp);
        return;
    case KT_FLOAT:
        if (prec > 10 && v.u.f < 0) put(buf, size, "(");
        put_double(buf, size, v.u.f);
        if (prec > 10 && v.u.f < 0) put(buf, size, ")");
        return;
    case KT_BOOL: put(buf, size, v.u.i ? "True" : "False"); return;
    case KT_STR: put(buf, size, "'"); put_char(buf, size, KSTR(v)->s[0], '\''); put(buf, size, "'"); return;
    case KT_NIL: put(buf, size, "[]"); return;
    case KT_PAIR:
        if (is_string(v)) {
            put(buf, size, "\"");
            for (; v.t == KT_PAIR; v = KPAIR(v)->cdr) put_char(buf, size, KSTR(KPAIR(v)->car)->s[0], '"');
            put(buf, size, "\"");
            return;
        }
        put(buf, size, "[");
        for (int first = 1; v.t == KT_PAIR; v = KPAIR(v)->cdr, first = 0) {
            if (!first) put(buf, size, ",");
            show(vm, KPAIR(v)->car, buf, size, 0);
        }
        put(buf, size, "]");
        return;
    case KT_LIST: {
        klist *l = KLIST(v);
        if (!l->len || l->a[0].t != KT_INT) break;
        if (l->a[0].u.i == -4) { /* an array, as GHC shows it: array (lo,hi) [(lo,x),...] */
            SDL_snprintf(tmp, sizeof tmp, "%sarray (%lld,%lld) [", prec > 10 ? "(" : "", (long long)l->a[1].u.i, (long long)l->a[2].u.i);
            put(buf, size, tmp);
            for (int i = 3; i < l->len; i++) {
                SDL_snprintf(tmp, sizeof tmp, "%s(%lld,", i > 3 ? "," : "", (long long)(l->a[1].u.i + i - 3));
                put(buf, size, tmp);
                show(vm, l->a[i], buf, size, 0);
                put(buf, size, ")");
            }
            put(buf, size, prec > 10 ? "])" : "]");
            return;
        }
        if (l->a[0].u.i < 0) { /* tuple */
            put(buf, size, "(");
            for (int i = 1; i < l->len; i++) { if (i > 1) put(buf, size, ","); show(vm, l->a[i], buf, size, 0); }
            put(buf, size, ")");
            return;
        }
        kv names = kvm_get_global(vm, "_hcnames");
        const char *name = names.t == KT_LIST && l->a[0].u.i < KLIST(names)->len && KLIST(names)->a[l->a[0].u.i].t == KT_STR
                               ? KSTR(KLIST(names)->a[l->a[0].u.i])->s : "?";
        int paren = prec > 10 && l->len > 1;
        if (paren) put(buf, size, "(");
        put(buf, size, name);
        for (int i = 1; i < l->len; i++) { put(buf, size, " "); show(vm, l->a[i], buf, size, 11); }
        if (paren) put(buf, size, ")");
        return;
    }
    default: break;
    }
    put(buf, size, "<function>");
}

static int h_show(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    if (n != 1) return kvm_error(vm, "show needs 1 argument");
    if (deep(vm, &a[0], 0)) return -1;
    char buf[1024] = "";
    show(vm, a[0], buf, sizeof buf, 0);
    *ret = chars(vm, buf, (int)SDL_strlen(buf));
    return 0;
}

static int h_eq(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    if (n != 2) return kvm_error(vm, "== needs 2 arguments");
    if (deep(vm, &a[0], 0) || deep(vm, &a[1], 0)) return -1;
    *ret = kv_bool(kv_equal(a[0], a[1]));
    return 0;
}

/* -1, 0 or 1; values are already deeply forced */
static int cmp(kv a, kv b) {
    if (kv_is_num(a) && kv_is_num(b)) { double x = kv_num(a), y = kv_num(b); return x < y ? -1 : x > y; }
    if (a.t == KT_STR && b.t == KT_STR) { int c = SDL_strcmp(KSTR(a)->s, KSTR(b)->s); return c < 0 ? -1 : c > 0; }
    if ((a.t == KT_NIL || a.t == KT_PAIR) && (b.t == KT_NIL || b.t == KT_PAIR)) {
        for (;;) {
            if (a.t == KT_NIL || b.t == KT_NIL) return a.t == KT_NIL ? (b.t == KT_NIL ? 0 : -1) : 1;
            int c = cmp(KPAIR(a)->car, KPAIR(b)->car);
            if (c) return c;
            a = KPAIR(a)->cdr;
            b = KPAIR(b)->cdr;
        }
    }
    if (a.t == KT_LIST && b.t == KT_LIST) {
        klist *x = KLIST(a), *y = KLIST(b);
        int c = cmp(x->a[0], y->a[0]);
        for (int i = 1; !c && i < x->len && i < y->len; i++) c = cmp(x->a[i], y->a[i]);
        return c;
    }
    return 0;
}

static int h_cmp(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    if (n != 2) return kvm_error(vm, "compare needs 2 arguments");
    if (deep(vm, &a[0], 0) || deep(vm, &a[1], 0)) return -1;
    *ret = kv_int(cmp(a[0], a[1]));
    return 0;
}

static int h_error(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    kv s = KNIL;
    if (n == 1 && (h_str(vm, a, 1, &s, ud) || s.t != KT_STR)) return -1;
    return kvm_error(vm, "%s", n == 1 ? KSTR(s)->s : "error");
}

static int h_round(kvm *vm, kv *a, int n, kv *ret, int up) {
    if (n != 1 || !kv_is_num(a[0])) return kvm_error(vm, "%s needs a number", up ? "ceiling" : "floor");
    *ret = kv_int((int64_t)(up ? ceil(kv_num(a[0])) : floor(kv_num(a[0]))));
    return 0;
}
static int h_floor(kvm *vm, kv *a, int n, kv *ret, void *ud) { return h_round(vm, a, n, ret, 0); }
static int h_ceil(kvm *vm, kv *a, int n, kv *ret, void *ud) { return h_round(vm, a, n, ret, 1); }

/* ---- Data.Array with Int indices: a KITE list [-4, lo, hi, elements...] (tag -4 marks an array) ---- */
static int arr_int(kvm *vm, kv *v, const char *what) {
    if (kvm_force(vm, v)) return -1;
    return v->t == KT_INT ? 0 : kvm_error(vm, "%s needs whole numbers", what);
}

static int is_arr(kv v) { return v.t == KT_LIST && KLIST(v)->len >= 3 && KLIST(v)->a[0].t == KT_INT && KLIST(v)->a[0].u.i == -4; }

/* a Haskell tuple of two */
static int is_pair(kv v) { return v.t == KT_LIST && KLIST(v)->len == 3 && KLIST(v)->a[0].t == KT_INT && KLIST(v)->a[0].u.i == -1; }

/* the first argument, forced: 0 when it is an array */
static int arr_arg(kvm *vm, kv *a, int n, int want, const char *what) {
    if (n != want) return kvm_error(vm, "%s needs %d arguments", what, want);
    if (kvm_force(vm, &a[0])) return -1;
    return is_arr(a[0]) ? 0 : kvm_error(vm, "%s needs an array", what);
}

/* listArray (lo, hi) xs: the elements stay lazy */
static int h_listarray(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    if (n != 2) return kvm_error(vm, "listArray needs 2 arguments");
    if (kvm_force(vm, &a[0])) return -1;
    if (!is_pair(a[0])) return kvm_error(vm, "listArray needs (first, last)");
    klist *b = KLIST(a[0]);
    if (arr_int(vm, &b->a[1], "listArray") || arr_int(vm, &b->a[2], "listArray")) return -1;
    int64_t lo = b->a[1].u.i, size = b->a[2].u.i - lo + 1;
    if (size < 0) size = 0;
    if (size > 1000000) return kvm_error(vm, "This array is too big");
    int64_t have = 0; /* force the spine first: running Haskell code may collect garbage */
    for (kv *x = &a[1]; have < size; x = &KPAIR(*x)->cdr, have++) {
        if (kvm_force(vm, x)) return -1;
        if (x->t != KT_PAIR) break;
    }
    if (have < size) return kvm_error(vm, "listArray needs %lld elements but got %lld", (long long)size, (long long)have);
    *ret = klist_new(&vm->heap, (int)size + 3);
    klist *l = KLIST(*ret);
    klist_push(&vm->heap, l, kv_int(-4));
    klist_push(&vm->heap, l, kv_int(lo));
    klist_push(&vm->heap, l, kv_int(lo + size - 1));
    kv x = a[1];
    for (int64_t i = 0; i < size; i++) {
        klist_push(&vm->heap, l, KPAIR(x)->car);
        x = KPAIR(x)->cdr;
    }
    return 0;
}

static int arr_slot(kvm *vm, kv arr, kv *i, int64_t *slot) {
    if (arr_int(vm, i, "!")) return -1;
    klist *l = KLIST(arr);
    if (i->u.i < l->a[1].u.i || i->u.i > l->a[2].u.i)
        return kvm_error(vm, "Array index %lld is outside %lld..%lld", (long long)i->u.i, (long long)l->a[1].u.i, (long long)l->a[2].u.i);
    *slot = 3 + i->u.i - l->a[1].u.i;
    return 0;
}

static int h_index(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    int64_t slot;
    if (arr_arg(vm, a, n, 2, "!")) return -1;
    if (arr_slot(vm, a[0], &a[1], &slot)) return -1;
    if (kvm_force(vm, &KLIST(a[0])->a[slot])) return -1;
    *ret = KLIST(a[0])->a[slot];
    return 0;
}

/* arr // [(i, v)]: a new array, the old one stays as it was; unlike GHC the new values are evaluated */
static int h_update(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    if (arr_arg(vm, a, n, 2, "//")) return -1;
    for (kv *x = &a[1];; x = &KPAIR(*x)->cdr) {
        if (kvm_force(vm, x)) return -1;
        if (x->t != KT_PAIR) break;
        if (kvm_force(vm, &KPAIR(*x)->car)) return -1;
        if (!is_pair(KPAIR(*x)->car)) return kvm_error(vm, "// needs a list of (place, value)");
        int64_t slot; /* the new values are computed now, so long chains of updates never nest too deeply */
        if (arr_slot(vm, a[0], &KLIST(KPAIR(*x)->car)->a[1], &slot) || kvm_force(vm, &KLIST(KPAIR(*x)->car)->a[2])) return -1;
    }
    klist *old = KLIST(a[0]);
    *ret = klist_new(&vm->heap, old->len);
    klist *l = KLIST(*ret);
    for (int i = 0; i < old->len; i++) klist_push(&vm->heap, l, old->a[i]);
    for (kv x = a[1]; x.t == KT_PAIR; x = KPAIR(x)->cdr) {
        klist *p = KLIST(KPAIR(x)->car);
        l->a[3 + p->a[1].u.i - l->a[1].u.i] = p->a[2];
    }
    return 0;
}

static int h_bounds(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    if (arr_arg(vm, a, n, 1, "bounds")) return -1;
    *ret = klist_new(&vm->heap, 3);
    klist_push(&vm->heap, KLIST(*ret), kv_int(-1));
    klist_push(&vm->heap, KLIST(*ret), KLIST(a[0])->a[1]);
    klist_push(&vm->heap, KLIST(*ret), KLIST(a[0])->a[2]);
    return 0;
}

static int h_elems(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    if (arr_arg(vm, a, n, 1, "elems")) return -1;
    kv out = KNIL;
    for (int i = KLIST(a[0])->len - 1; i >= 3; i--) out = kpair_new(&vm->heap, KLIST(a[0])->a[i], out);
    *ret = out;
    return 0;
}

void khaskell_register(kvm *vm) {
    static const struct { const char *n; knative_fn f; } fns[] = {
        {"_hforce", h_force}, {"_hlist", h_list}, {"_hl", h_l}, {"_hstr", h_str}, {"_hs", h_s}, {"_hshow", h_show},
        {"_heq", h_eq}, {"_hcmp", h_cmp}, {"_herror", h_error}, {"_hfloor", h_floor}, {"_hceil", h_ceil},
        {"_hlistarray", h_listarray}, {"_hindex", h_index}, {"_hupdate", h_update}, {"_hbounds", h_bounds}, {"_helems", h_elems}};
    for (size_t i = 0; i < SDL_arraysize(fns); i++) kvm_native(vm, fns[i].n, fns[i].f, NULL);
}
