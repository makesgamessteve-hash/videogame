#include "kite/builtins.h"
#include <SDL3/SDL.h>
#include <math.h>
#include <stdlib.h>

/* The KITE Scheme library: pairs and lists, vectors (KITE lists), numbers and text. The compiler
   maps Scheme names that clash with Python ones (list, length...) to these underscore names. */

#define ARGS(lo, hi, name) \
    if (n < (lo) || ((hi) >= 0 && n > (hi))) return arg_error(vm, name, lo, hi, n)

static int arg_error(kvm *vm, const char *name, int lo, int hi, int n) {
    if (hi < 0) return kvm_error(vm, "(%s) needs at least %d argument(s), got %d", name, lo, n);
    if (hi == lo) return kvm_error(vm, "(%s) needs %d argument(s), got %d", name, lo, n);
    return kvm_error(vm, "(%s) needs %d to %d arguments, got %d", name, lo, hi, n);
}

static int need_pair(kvm *vm, kv v, const char *fn) {
    if (v.t != KT_PAIR) return kvm_error(vm, "(%s) needs a pair or list, not %s", fn, v.t == KT_NIL ? "the empty list" : kv_type_name(v));
    return 0;
}
static int need_n(kvm *vm, kv v, const char *fn) {
    if (!kv_is_num(v)) return kvm_error(vm, "(%s) needs numbers, not %s", fn, kv_type_name(v));
    return 0;
}
static int need_int(kvm *vm, kv v, const char *fn) {
    if (v.t != KT_INT) return kvm_error(vm, "(%s) needs whole numbers, not %s", fn, kv_type_name(v));
    return 0;
}

static int s_cons(kvm *vm, kv *a, int n, kv *ret, void *ud) { ARGS(2, 2, "cons"); *ret = kpair_new(&vm->heap, a[0], a[1]); return 0; }
static int s_car(kvm *vm, kv *a, int n, kv *ret, void *ud) { ARGS(1, 1, "car"); if (need_pair(vm, a[0], "car")) return -1; *ret = KPAIR(a[0])->car; return 0; }
static int s_cdr(kvm *vm, kv *a, int n, kv *ret, void *ud) { ARGS(1, 1, "cdr"); if (need_pair(vm, a[0], "cdr")) return -1; *ret = KPAIR(a[0])->cdr; return 0; }
static int s_setcar(kvm *vm, kv *a, int n, kv *ret, void *ud) { ARGS(2, 2, "set-car!"); if (need_pair(vm, a[0], "set-car!")) return -1; KPAIR(a[0])->car = a[1]; *ret = KNIL; return 0; }
static int s_setcdr(kvm *vm, kv *a, int n, kv *ret, void *ud) { ARGS(2, 2, "set-cdr!"); if (need_pair(vm, a[0], "set-cdr!")) return -1; KPAIR(a[0])->cdr = a[1]; *ret = KNIL; return 0; }
static int s_pairp(kvm *vm, kv *a, int n, kv *ret, void *ud) { ARGS(1, 1, "pair?"); *ret = kv_bool(a[0].t == KT_PAIR); return 0; }
static int s_nullp(kvm *vm, kv *a, int n, kv *ret, void *ud) { ARGS(1, 1, "null?"); *ret = kv_bool(a[0].t == KT_NIL); return 0; }

static int s_list(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    kv l = KNIL;
    for (int i = n - 1; i >= 0; i--) l = kpair_new(&vm->heap, a[i], l);
    *ret = l;
    return 0;
}
static int s_listp(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "list?");
    kv x = a[0];
    while (x.t == KT_PAIR) x = KPAIR(x)->cdr;
    *ret = kv_bool(x.t == KT_NIL);
    return 0;
}
static int s_length(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "length");
    int64_t len = 0;
    kv x = a[0];
    while (x.t == KT_PAIR) { len++; x = KPAIR(x)->cdr; }
    if (x.t != KT_NIL) return kvm_error(vm, "(length) needs a list");
    *ret = kv_int(len);
    return 0;
}
static int s_append(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    if (n == 0) { *ret = KNIL; return 0; }
    kv out = a[n - 1];
    for (int i = n - 2; i >= 0; i--) {
        kv items[512];
        int k = 0;
        for (kv x = a[i]; x.t == KT_PAIR; x = KPAIR(x)->cdr) {
            if (k == 512) return kvm_error(vm, "(append) lists can have at most 512 items here");
            items[k++] = KPAIR(x)->car;
        }
        while (k--) out = kpair_new(&vm->heap, items[k], out);
    }
    *ret = out;
    return 0;
}
static int s_reverse(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "reverse");
    kv out = KNIL;
    for (kv x = a[0]; x.t == KT_PAIR; x = KPAIR(x)->cdr) out = kpair_new(&vm->heap, KPAIR(x)->car, out);
    *ret = out;
    return 0;
}
static int s_listref(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(2, 2, "list-ref");
    if (need_int(vm, a[1], "list-ref")) return -1;
    kv x = a[0];
    for (int64_t i = 0; i < a[1].u.i && x.t == KT_PAIR; i++) x = KPAIR(x)->cdr;
    if (x.t != KT_PAIR || a[1].u.i < 0) return kvm_error(vm, "(list-ref) position %lld is outside the list", (long long)a[1].u.i);
    *ret = KPAIR(x)->car;
    return 0;
}

/* vectors are KITE lists */
static int s_vector(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    *ret = klist_new(&vm->heap, n);
    for (int i = 0; i < n; i++) klist_push(&vm->heap, KLIST(*ret), a[i]);
    return 0;
}
static int s_make_vector(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 2, "make-vector");
    if (need_int(vm, a[0], "make-vector")) return -1;
    if (a[0].u.i < 0 || a[0].u.i > 65536) return kvm_error(vm, "(make-vector) size must be 0..65536");
    *ret = klist_new(&vm->heap, (int)a[0].u.i);
    for (int64_t i = 0; i < a[0].u.i; i++) klist_push(&vm->heap, KLIST(*ret), n > 1 ? a[1] : kv_int(0));
    return 0;
}
static int vec_index(kvm *vm, kv v, kv i, const char *fn) {
    if (v.t != KT_LIST) return kvm_error(vm, "(%s) needs a vector", fn);
    if (need_int(vm, i, fn)) return -1;
    if (i.u.i < 0 || i.u.i >= KLIST(v)->len) return kvm_error(vm, "(%s) position %lld is outside the vector", fn, (long long)i.u.i);
    return 0;
}
static int s_vref(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(2, 2, "vector-ref");
    if (vec_index(vm, a[0], a[1], "vector-ref")) return -1;
    *ret = KLIST(a[0])->a[a[1].u.i];
    return 0;
}
static int s_vset(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(3, 3, "vector-set!");
    if (vec_index(vm, a[0], a[1], "vector-set!")) return -1;
    KLIST(a[0])->a[a[1].u.i] = a[2];
    *ret = KNIL;
    return 0;
}
static int s_vlen(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "vector-length");
    if (a[0].t != KT_LIST) return kvm_error(vm, "(vector-length) needs a vector");
    *ret = kv_int(KLIST(a[0])->len);
    return 0;
}

/* numbers */
static int fold(kvm *vm, kv *a, int n, kv *ret, char op, const char *name) {
    if (op == '-' || op == '/') ARGS(1, -1, name);
    for (int i = 0; i < n; i++) if (need_n(vm, a[i], name)) return -1;
    int flt = op == '/';
    for (int i = 0; i < n; i++) if (a[i].t == KT_FLOAT) flt = 1;
    if (n == 1 && (op == '-' || op == '/')) {
        if (op == '-') { *ret = flt ? kv_float(-kv_num(a[0])) : kv_int(-a[0].u.i); return 0; }
        if (kv_num(a[0]) == 0) return kvm_error(vm, "Division by zero");
        *ret = kv_float(1.0 / kv_num(a[0]));
        return 0;
    }
    double f = n ? kv_num(a[0]) : (op == '*');
    int64_t i64 = n ? a[0].u.i : (op == '*');
    for (int i = 1; i < n; i++) {
        double y = kv_num(a[i]);
        if (op == '+') { f += y; i64 += a[i].u.i; }
        else if (op == '-') { f -= y; i64 -= a[i].u.i; }
        else if (op == '*') { f *= y; i64 *= a[i].u.i; }
        else { if (y == 0) return kvm_error(vm, "Division by zero"); f /= y; }
    }
    *ret = flt ? kv_float(f) : kv_int(i64);
    return 0;
}
static int s_add(kvm *vm, kv *a, int n, kv *ret, void *ud) { return fold(vm, a, n, ret, '+', "+"); }
static int s_sub(kvm *vm, kv *a, int n, kv *ret, void *ud) { return fold(vm, a, n, ret, '-', "-"); }
static int s_mul(kvm *vm, kv *a, int n, kv *ret, void *ud) { return fold(vm, a, n, ret, '*', "*"); }
static int s_div(kvm *vm, kv *a, int n, kv *ret, void *ud) { return fold(vm, a, n, ret, '/', "/"); }

static int chain(kvm *vm, kv *a, int n, kv *ret, int op, const char *name) {
    ARGS(1, -1, name);
    for (int i = 0; i < n; i++) if (need_n(vm, a[i], name)) return -1;
    int ok = 1;
    for (int i = 0; i + 1 < n && ok; i++) {
        double x = kv_num(a[i]), y = kv_num(a[i + 1]);
        ok = op == '<' ? x < y : op == '>' ? x > y : op == '=' ? x == y : op == 'l' ? x <= y : x >= y;
    }
    *ret = kv_bool(ok);
    return 0;
}
static int s_lt(kvm *vm, kv *a, int n, kv *ret, void *ud) { return chain(vm, a, n, ret, '<', "<"); }
static int s_gt(kvm *vm, kv *a, int n, kv *ret, void *ud) { return chain(vm, a, n, ret, '>', ">"); }
static int s_eq(kvm *vm, kv *a, int n, kv *ret, void *ud) { return chain(vm, a, n, ret, '=', "="); }
static int s_le(kvm *vm, kv *a, int n, kv *ret, void *ud) { return chain(vm, a, n, ret, 'l', "<="); }
static int s_ge(kvm *vm, kv *a, int n, kv *ret, void *ud) { return chain(vm, a, n, ret, 'g', ">="); }

static int int2(kvm *vm, kv *a, int n, const char *name) {
    ARGS(2, 2, name);
    if (need_int(vm, a[0], name) || need_int(vm, a[1], name)) return -1;
    if (a[1].u.i == 0) return kvm_error(vm, "Division by zero");
    return 0;
}
static int s_quotient(kvm *vm, kv *a, int n, kv *ret, void *ud) { if (int2(vm, a, n, "quotient")) return -1; *ret = kv_int(a[0].u.i / a[1].u.i); return 0; }
static int s_remainder(kvm *vm, kv *a, int n, kv *ret, void *ud) { if (int2(vm, a, n, "remainder")) return -1; *ret = kv_int(a[0].u.i % a[1].u.i); return 0; }
static int s_modulo(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    if (int2(vm, a, n, "modulo")) return -1;
    int64_t m = a[0].u.i % a[1].u.i;
    if (m && ((m < 0) != (a[1].u.i < 0))) m += a[1].u.i;
    *ret = kv_int(m);
    return 0;
}
static int s_expt(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(2, 2, "expt");
    if (need_n(vm, a[0], "expt") || need_n(vm, a[1], "expt")) return -1;
    double r = pow(kv_num(a[0]), kv_num(a[1]));
    *ret = a[0].t == KT_INT && a[1].t == KT_INT && a[1].u.i >= 0 && fabs(r) < 9e15 ? kv_int((int64_t)r) : kv_float(r);
    return 0;
}
static int s_round_like(kvm *vm, kv *a, int n, kv *ret, int mode, const char *name) {
    ARGS(1, 1, name);
    if (need_n(vm, a[0], name)) return -1;
    if (a[0].t != KT_FLOAT) { *ret = a[0]; return 0; }
    double x = a[0].u.f;
    *ret = kv_float(mode == 0 ? floor(x) : mode == 1 ? ceil(x) : mode == 2 ? trunc(x) : nearbyint(x));
    return 0;
}
static int s_floor(kvm *vm, kv *a, int n, kv *ret, void *ud) { return s_round_like(vm, a, n, ret, 0, "floor"); }
static int s_ceiling(kvm *vm, kv *a, int n, kv *ret, void *ud) { return s_round_like(vm, a, n, ret, 1, "ceiling"); }
static int s_truncate(kvm *vm, kv *a, int n, kv *ret, void *ud) { return s_round_like(vm, a, n, ret, 2, "truncate"); }
static int s_round(kvm *vm, kv *a, int n, kv *ret, void *ud) { return s_round_like(vm, a, n, ret, 3, "round"); }
static int s_exact(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "exact");
    if (need_n(vm, a[0], "exact")) return -1;
    *ret = kv_int(a[0].t == KT_FLOAT ? (int64_t)nearbyint(a[0].u.f) : a[0].u.i);
    return 0;
}
static int s_inexact(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "inexact");
    if (need_n(vm, a[0], "inexact")) return -1;
    *ret = kv_float(kv_num(a[0]));
    return 0;
}
static int s_pred(kvm *vm, kv *a, int n, kv *ret, int which, const char *name) {
    ARGS(1, 1, name);
    if (which < 5 && need_n(vm, a[0], name)) return -1;
    double x = kv_is_num(a[0]) ? kv_num(a[0]) : 0;
    switch (which) {
    case 0: *ret = kv_bool(x == 0); break;
    case 1: *ret = kv_bool(x > 0); break;
    case 2: *ret = kv_bool(x < 0); break;
    case 3: if (need_int(vm, a[0], name)) return -1; *ret = kv_bool(a[0].u.i % 2 == 0); break;
    case 4: if (need_int(vm, a[0], name)) return -1; *ret = kv_bool(a[0].u.i % 2 != 0); break;
    case 5: *ret = kv_bool(a[0].t == KT_INT || a[0].t == KT_FLOAT); break;
    case 6: *ret = kv_bool(a[0].t == KT_STR); break;
    case 7: *ret = kv_bool(a[0].t == KT_FUNC || a[0].t == KT_CLOS || a[0].t == KT_NATIVE || a[0].t == KT_BOUND); break;
    case 8: *ret = kv_bool(a[0].t == KT_BOOL); break;
    default: *ret = kv_bool(a[0].t == KT_LIST); break;
    }
    return 0;
}
static int s_zero(kvm *vm, kv *a, int n, kv *ret, void *ud) { return s_pred(vm, a, n, ret, 0, "zero?"); }
static int s_pos(kvm *vm, kv *a, int n, kv *ret, void *ud) { return s_pred(vm, a, n, ret, 1, "positive?"); }
static int s_neg(kvm *vm, kv *a, int n, kv *ret, void *ud) { return s_pred(vm, a, n, ret, 2, "negative?"); }
static int s_even(kvm *vm, kv *a, int n, kv *ret, void *ud) { return s_pred(vm, a, n, ret, 3, "even?"); }
static int s_odd(kvm *vm, kv *a, int n, kv *ret, void *ud) { return s_pred(vm, a, n, ret, 4, "odd?"); }
static int s_nump(kvm *vm, kv *a, int n, kv *ret, void *ud) { return s_pred(vm, a, n, ret, 5, "number?"); }
static int s_strp(kvm *vm, kv *a, int n, kv *ret, void *ud) { return s_pred(vm, a, n, ret, 6, "string?"); }
static int s_procp(kvm *vm, kv *a, int n, kv *ret, void *ud) { return s_pred(vm, a, n, ret, 7, "procedure?"); }
static int s_boolp(kvm *vm, kv *a, int n, kv *ret, void *ud) { return s_pred(vm, a, n, ret, 8, "boolean?"); }
static int s_vecp(kvm *vm, kv *a, int n, kv *ret, void *ud) { return s_pred(vm, a, n, ret, 9, "vector?"); }

static int s_eqp(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(2, 2, "eq?");
    int same = a[0].t == a[1].t && (a[0].t < KT_STR ? (a[0].t == KT_FLOAT ? a[0].u.f == a[1].u.f : a[0].u.i == a[1].u.i)
                                    : a[0].t == KT_STR || a[0].t == KT_FUNC || a[0].t == KT_NATIVE ? kv_equal(a[0], a[1]) : a[0].u.o == a[1].u.o);
    *ret = kv_bool(same);
    return 0;
}
static int s_equalp(kvm *vm, kv *a, int n, kv *ret, void *ud) { ARGS(2, 2, "equal?"); *ret = kv_bool(a[0].t == a[1].t && kv_equal(a[0], a[1])); return 0; }

/* text */
static int s_string_append(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    kv out = kstr_new(&vm->heap, "", 0);
    for (int i = 0; i < n; i++) {
        if (a[i].t != KT_STR) return kvm_error(vm, "(string-append) needs texts, not %s", kv_type_name(a[i]));
        out = kstr_cat(&vm->heap, out, a[i]);
    }
    *ret = out;
    return 0;
}
static int s_number_to_string(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "number->string");
    if (need_n(vm, a[0], "number->string")) return -1;
    *ret = kvm_tostr(vm, a[0]);
    return 0;
}
static int s_string_to_number(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "string->number");
    if (a[0].t != KT_STR) return kvm_error(vm, "(string->number) needs a text");
    char *end;
    double d = strtod(KSTR(a[0])->s, &end);
    if (end == KSTR(a[0])->s || *end) { *ret = kv_bool(0); return 0; }
    *ret = d == floor(d) && !SDL_strchr(KSTR(a[0])->s, '.') && fabs(d) < 9e15 ? kv_int((int64_t)d) : kv_float(d);
    return 0;
}
static int s_string_length(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "string-length");
    if (a[0].t != KT_STR) return kvm_error(vm, "(string-length) needs a text");
    *ret = kv_int(KSTR(a[0])->len);
    return 0;
}
static int s_substring(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(3, 3, "substring");
    if (a[0].t != KT_STR || need_int(vm, a[1], "substring") || need_int(vm, a[2], "substring")) return a[0].t != KT_STR ? kvm_error(vm, "(substring) needs a text") : -1;
    int64_t s = a[1].u.i, e = a[2].u.i, len = KSTR(a[0])->len;
    if (s < 0 || e < s || e > len) return kvm_error(vm, "(substring) positions %lld..%lld don't fit a text of length %lld", (long long)s, (long long)e, (long long)len);
    *ret = kstr_new(&vm->heap, KSTR(a[0])->s + s, (int)(e - s));
    return 0;
}
static int s_string_eq(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(2, 2, "string=?");
    if (a[0].t != KT_STR || a[1].t != KT_STR) return kvm_error(vm, "(string=?) needs texts");
    *ret = kv_bool(kv_equal(a[0], a[1]));
    return 0;
}
static int s_newline(kvm *vm, kv *a, int n, kv *ret, void *ud) { ARGS(0, 0, "newline"); *ret = KNIL; return 0; }
static int s_random(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "random");
    if (need_int(vm, a[0], "random")) return -1;
    if (a[0].u.i <= 0) return kvm_error(vm, "(random n) needs n > 0");
    static unsigned seed = 12345;
    seed = seed * 1103515245u + 12345u;
    *ret = kv_int((int64_t)((seed >> 8) % (unsigned)a[0].u.i));
    return 0;
}
/* objects from the Game Kit: (get player 'speed) and (put! player 'speed 2) */
static int s_get(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(2, 2, "get");
    if (a[0].t != KT_OBJ || a[1].t != KT_STR) return kvm_error(vm, "(get thing 'field) needs a thing and a name");
    kv *v = kdict_get(KDICT(a[0]), a[1]);
    if (!v) return kvm_error(vm, "(get) this thing has no '%s'", KSTR(a[1])->s);
    *ret = *v;
    return 0;
}
static int s_put(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(3, 3, "put!");
    if (a[0].t != KT_OBJ || a[1].t != KT_STR) return kvm_error(vm, "(put! thing 'field value) needs a thing and a name");
    kdict_set(&vm->heap, KDICT(a[0]), a[1], a[2]);
    *ret = KNIL;
    return 0;
}

void kscheme_register(kvm *vm) {
    static const struct { const char *n; knative_fn f; } fns[] = {
        {"cons", s_cons}, {"car", s_car}, {"cdr", s_cdr}, {"set-car!", s_setcar}, {"set-cdr!", s_setcdr},
        {"pair?", s_pairp}, {"null?", s_nullp}, {"_slist", s_list}, {"list?", s_listp}, {"length", s_length},
        {"_sappend", s_append}, {"reverse", s_reverse}, {"list-ref", s_listref},
        {"vector", s_vector}, {"make-vector", s_make_vector}, {"vector-ref", s_vref}, {"vector-set!", s_vset},
        {"vector-length", s_vlen}, {"vector?", s_vecp},
        {"+", s_add}, {"-", s_sub}, {"*", s_mul}, {"/", s_div}, {"<", s_lt}, {">", s_gt}, {"=", s_eq}, {"<=", s_le}, {">=", s_ge},
        {"quotient", s_quotient}, {"remainder", s_remainder}, {"modulo", s_modulo}, {"expt", s_expt},
        {"_sfloor", s_floor}, {"ceiling", s_ceiling}, {"truncate", s_truncate}, {"_sround", s_round},
        {"exact", s_exact}, {"inexact", s_inexact}, {"exact->inexact", s_inexact}, {"inexact->exact", s_exact},
        {"zero?", s_zero}, {"positive?", s_pos}, {"negative?", s_neg}, {"even?", s_even}, {"odd?", s_odd},
        {"number?", s_nump}, {"string?", s_strp}, {"symbol?", s_strp}, {"procedure?", s_procp}, {"boolean?", s_boolp},
        {"eq?", s_eqp}, {"eqv?", s_eqp}, {"equal?", s_equalp},
        {"string-append", s_string_append}, {"number->string", s_number_to_string}, {"string->number", s_string_to_number},
        {"string-length", s_string_length}, {"substring", s_substring}, {"string=?", s_string_eq},
        {"newline", s_newline}, {"_srandom", s_random}, {"get", s_get}, {"put!", s_put}};
    for (size_t i = 0; i < SDL_arraysize(fns); i++) kvm_native(vm, fns[i].n, fns[i].f, NULL);
}
