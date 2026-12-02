#include "kite/builtins.h"
#include <SDL3/SDL.h>
#include <math.h>
#include <stdlib.h>

#define NARGS(lo, hi, name) \
    if (n < (lo) || n > (hi)) return kvm_error(vm, "%s() needs %d to %d argument(s), got %d", name, lo, hi, n)

static unsigned g_seed = 1;
static double rnd01(void) {
    g_seed = g_seed * 1664525u + 1013904223u;
    return (double)(g_seed >> 8) / 16777216.0;
}

static int need_num(kvm *vm, kv v, const char *fn) {
    if (!kv_is_num(v)) return kvm_error(vm, "%s() needs a number, not %s", fn, kv_type_name(v));
    return 0;
}

static int b_print(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    char buf[1024] = "";
    for (int i = 0; i < n; i++) {
        if (i) SDL_strlcat(buf, " ", sizeof buf);
        kv_format(a[i], buf, sizeof buf, 0);
    }
    if (vm->on_print) vm->on_print(vm, buf, vm->print_ud);
    *ret = KNIL;
    return 0;
}

static int b_len(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    NARGS(1, 1, "len");
    if (a[0].t == KT_STR) *ret = kv_int(KSTR(a[0])->len);
    else if (a[0].t == KT_LIST) *ret = kv_int(KLIST(a[0])->len);
    else if (a[0].t == KT_DICT) *ret = kv_int(KDICT(a[0])->count);
    else return kvm_error(vm, "%s has no length", kv_type_name(a[0]));
    return 0;
}

static int b_range(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    NARGS(1, 3, "range");
    for (int i = 0; i < n; i++)
        if (a[i].t != KT_INT && a[i].t != KT_BOOL) return kvm_error(vm, "range() needs whole numbers");
    int64_t start = n > 1 ? a[0].u.i : 0, end = n > 1 ? a[1].u.i : a[0].u.i, step = n > 2 ? a[2].u.i : 1;
    if (step == 0) return kvm_error(vm, "range() step can't be zero");
    *ret = kiter_new(&vm->heap, KNIL, start, end, step);
    return 0;
}

static int b_str(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    NARGS(0, 1, "str");
    *ret = n ? kvm_tostr(vm, a[0]) : kvm_str(vm, "");
    return 0;
}

static int b_int(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    NARGS(1, 1, "int");
    if (a[0].t == KT_STR) {
        char *end;
        long long v = strtoll(KSTR(a[0])->s, &end, 10);
        if (end == KSTR(a[0])->s || *end) return kvm_error(vm, "'%s' is not a whole number", KSTR(a[0])->s);
        *ret = kv_int(v);
        return 0;
    }
    if (need_num(vm, a[0], "int")) return -1;
    *ret = kv_int(a[0].t == KT_FLOAT ? (int64_t)a[0].u.f : a[0].u.i);
    return 0;
}

static int b_float(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    NARGS(1, 1, "float");
    if (a[0].t == KT_STR) {
        char *end;
        double v = SDL_strtod(KSTR(a[0])->s, &end);
        if (end == KSTR(a[0])->s || *end) return kvm_error(vm, "'%s' is not a number", KSTR(a[0])->s);
        *ret = kv_float(v);
        return 0;
    }
    if (need_num(vm, a[0], "float")) return -1;
    *ret = kv_float(kv_num(a[0]));
    return 0;
}

static int b_bool(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    NARGS(1, 1, "bool");
    *ret = kv_bool(kv_truthy(a[0]));
    return 0;
}

static int b_abs(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    NARGS(1, 1, "abs");
    if (need_num(vm, a[0], "abs")) return -1;
    *ret = a[0].t == KT_FLOAT ? kv_float(fabs(a[0].u.f)) : kv_int(a[0].u.i < 0 ? -a[0].u.i : a[0].u.i);
    return 0;
}

static int minmax(kvm *vm, kv *a, int n, kv *ret, int want_max, const char *name) {
    kv *items = a;
    int count = n;
    if (n == 1 && a[0].t == KT_LIST) { items = KLIST(a[0])->a; count = KLIST(a[0])->len; }
    if (!count) return kvm_error(vm, "%s() needs at least one value", name);
    kv best = items[0];
    for (int i = 0; i < count; i++) {
        if (need_num(vm, items[i], name)) return -1;
        if (want_max ? kv_num(items[i]) > kv_num(best) : kv_num(items[i]) < kv_num(best)) best = items[i];
    }
    *ret = best;
    return 0;
}
static int b_min(kvm *vm, kv *a, int n, kv *ret, void *ud) { return minmax(vm, a, n, ret, 0, "min"); }
static int b_max(kvm *vm, kv *a, int n, kv *ret, void *ud) { return minmax(vm, a, n, ret, 1, "max"); }

static int b_round(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    NARGS(1, 2, "round");
    if (need_num(vm, a[0], "round")) return -1;
    if (n == 2) {
        double m = pow(10, kv_num(a[1]));
        *ret = kv_float(round(kv_num(a[0]) * m) / m);
    } else {
        double x = kv_num(a[0]), r = round(x);
        if (fabs(x - trunc(x)) == 0.5) r = 2 * round(x / 2); /* banker's rounding like Python */
        *ret = kv_int((int64_t)r);
    }
    return 0;
}

static int b_list(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    NARGS(0, 1, "list");
    *ret = klist_new(&vm->heap, 4);
    if (!n) return 0;
    if (a[0].t == KT_LIST) {
        for (int i = 0; i < KLIST(a[0])->len; i++) klist_push(&vm->heap, KLIST(*ret), KLIST(a[0])->a[i]);
        return 0;
    }
    if (a[0].t == KT_ITER && ((kiter *)a[0].u.o)->src.t == KT_NIL) {
        kiter *it = (kiter *)a[0].u.o;
        for (int64_t i = it->pos; (it->step > 0 ? i < it->end : i > it->end); i += it->step) {
            if (KLIST(*ret)->len > 100000) return kvm_error(vm, "That list would be too long");
            klist_push(&vm->heap, KLIST(*ret), kv_int(i));
        }
        return 0;
    }
    return kvm_error(vm, "list() can't copy %s", kv_type_name(a[0]));
}

static int b_obj(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    *ret = kdict_new(&vm->heap, KT_OBJ);
    return 0;
}

static int b_type(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    NARGS(1, 1, "type");
    *ret = kvm_str(vm, kv_type_name(a[0]));
    return 0;
}

static int b_randint(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    NARGS(2, 2, "randint");
    if (a[0].t != KT_INT || a[1].t != KT_INT || a[1].u.i < a[0].u.i) return kvm_error(vm, "randint(a, b) needs whole numbers with a <= b");
    *ret = kv_int(a[0].u.i + (int64_t)(rnd01() * (double)(a[1].u.i - a[0].u.i + 1)));
    return 0;
}

static int b_random(kvm *vm, kv *a, int n, kv *ret, void *ud) { *ret = kv_float(rnd01()); return 0; }

static int b_choice(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    NARGS(1, 1, "choice");
    if (a[0].t != KT_LIST || !KLIST(a[0])->len) return kvm_error(vm, "choice() needs a list with something in it");
    *ret = KLIST(a[0])->a[(int)(rnd01() * KLIST(a[0])->len)];
    return 0;
}

#define MATH1(fname, expr) \
    static int m_##fname(kvm *vm, kv *a, int n, kv *ret, void *ud) { \
        NARGS(1, 1, #fname); \
        if (need_num(vm, a[0], #fname)) return -1; \
        double x = kv_num(a[0]); \
        *ret = expr; \
        return 0; \
    }
MATH1(sqrt, x < 0 ? (kvm_error(vm, "sqrt() of a negative number"), KNIL) : kv_float(sqrt(x)))
MATH1(sin, kv_float(sin(x)))
MATH1(cos, kv_float(cos(x)))
MATH1(floor, kv_int((int64_t)floor(x)))
MATH1(ceil, kv_int((int64_t)ceil(x)))

static int m_atan2(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    NARGS(2, 2, "atan2");
    if (need_num(vm, a[0], "atan2") || need_num(vm, a[1], "atan2")) return -1;
    *ret = kv_float(atan2(kv_num(a[0]), kv_num(a[1])));
    return 0;
}

static int m_sqrt_guard(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    int rc = m_sqrt(vm, a, n, ret, ud);
    return vm->state == KVM_ERROR ? -1 : rc;
}

/* ---- methods ---- */
enum { M_APPEND, M_POP, M_INSERT, M_REMOVE, M_INDEX, M_GET, M_KEYS, M_VALUES, M_ITEMS, M_UPPER, M_LOWER,
       M_JOIN, M_SPLIT, M_STARTSWITH, M_DPOP, M_COUNT };
static const struct { const char *name; int type; } methods[M_COUNT] = {
    {"append", KT_LIST}, {"pop", KT_LIST}, {"insert", KT_LIST}, {"remove", KT_LIST}, {"index", KT_LIST},
    {"get", KT_DICT}, {"keys", KT_DICT}, {"values", KT_DICT}, {"items", KT_DICT},
    {"upper", KT_STR}, {"lower", KT_STR}, {"join", KT_STR}, {"split", KT_STR}, {"startswith", KT_STR},
    {"pop", KT_DICT}};

int kbuiltin_method(kvm *vm, kv self, const char *name) {
    for (int i = 0; i < M_COUNT; i++)
        if (methods[i].type == self.t && SDL_strcmp(methods[i].name, name) == 0) return i;
    return -1;
}

static int find_in(klist *l, kv v) {
    for (int i = 0; i < l->len; i++)
        if (kv_equal(l->a[i], v)) return i;
    return -1;
}

int kbuiltin_call_method(kvm *vm, kv self, int m, kv *a, int n, kv *ret) {
    kheap *h = &vm->heap;
    *ret = KNIL;
    switch (m) {
    case M_APPEND: NARGS(1, 1, "append"); klist_push(h, KLIST(self), a[0]); return 0;
    case M_POP: {
        NARGS(0, 1, "pop");
        klist *l = KLIST(self);
        int64_t i = n ? (a[0].t == KT_INT ? a[0].u.i : -1000000000) : l->len - 1;
        if (i < 0) i += l->len;
        if (i < 0 || i >= l->len) return kvm_error(vm, "pop() from an empty list or bad position");
        *ret = l->a[i];
        SDL_memmove(&l->a[i], &l->a[i + 1], sizeof(kv) * (size_t)(l->len - i - 1));
        l->len--;
        return 0;
    }
    case M_INSERT: {
        NARGS(2, 2, "insert");
        klist *l = KLIST(self);
        if (a[0].t != KT_INT) return kvm_error(vm, "insert() position must be a whole number");
        int64_t i = a[0].u.i < 0 ? a[0].u.i + l->len : a[0].u.i;
        i = i < 0 ? 0 : i > l->len ? l->len : i;
        klist_push(h, l, KNIL);
        SDL_memmove(&l->a[i + 1], &l->a[i], sizeof(kv) * (size_t)(l->len - 1 - i));
        l->a[i] = a[1];
        return 0;
    }
    case M_REMOVE: case M_INDEX: {
        NARGS(1, 1, methods[m].name);
        klist *l = KLIST(self);
        int i = find_in(l, a[0]);
        if (i < 0) return kvm_error(vm, "That value is not in the list");
        if (m == M_INDEX) { *ret = kv_int(i); return 0; }
        SDL_memmove(&l->a[i], &l->a[i + 1], sizeof(kv) * (size_t)(l->len - i - 1));
        l->len--;
        return 0;
    }
    case M_DPOP: { /* d.pop(key[, default]) */
        NARGS(1, 2, "pop");
        kv *v = kdict_get(KDICT(self), a[0]);
        if (!v) {
            if (n > 1) { *ret = a[1]; return 0; }
            char k[64] = "";
            kv_format(a[0], k, sizeof k, 1);
            return kvm_error(vm, "The key %s is not in the dictionary", k);
        }
        *ret = *v;
        kdict_del(KDICT(self), a[0]);
        return 0;
    }
    case M_GET: {
        NARGS(1, 2, "get");
        kv *v = kdict_get(KDICT(self), a[0]);
        *ret = v ? *v : (n > 1 ? a[1] : KNIL);
        return 0;
    }
    case M_KEYS: case M_VALUES: case M_ITEMS: {
        kdict *d = KDICT(self);
        *ret = klist_new(h, d->count);
        for (int i = 0; i < d->cap; i++) {
            if (d->keys[i].t == KT_NIL || (d->keys[i].t == KT_BOOL && d->keys[i].u.i == 2)) continue;
            kv item = m == M_KEYS ? d->keys[i] : d->vals[i];
            if (m == M_ITEMS) {
                item = klist_new(h, 2);
                klist_push(h, KLIST(item), d->keys[i]);
                klist_push(h, KLIST(item), d->vals[i]);
            }
            klist_push(h, KLIST(*ret), item);
        }
        return 0;
    }
    case M_UPPER: case M_LOWER: {
        *ret = kstr_new(h, KSTR(self)->s, KSTR(self)->len);
        for (char *c = KSTR(*ret)->s; *c; c++) *c = (char)(m == M_UPPER ? SDL_toupper(*c) : SDL_tolower(*c));
        return 0;
    }
    case M_JOIN: {
        NARGS(1, 1, "join");
        if (a[0].t != KT_LIST) return kvm_error(vm, "join() needs a list of texts");
        *ret = kvm_str(vm, "");
        for (int i = 0; i < KLIST(a[0])->len; i++) {
            if (KLIST(a[0])->a[i].t != KT_STR) return kvm_error(vm, "join() needs a list of texts");
            if (i) *ret = kstr_cat(h, *ret, self);
            *ret = kstr_cat(h, *ret, KLIST(a[0])->a[i]);
        }
        return 0;
    }
    case M_SPLIT: {
        NARGS(0, 1, "split");
        const char *s = KSTR(self)->s, *sep = n && a[0].t == KT_STR ? KSTR(a[0])->s : NULL;
        *ret = klist_new(h, 4);
        if (sep && !*sep) return kvm_error(vm, "split() separator can't be empty");
        while (*s) {
            const char *e;
            if (sep) {
                e = SDL_strstr(s, sep);
                if (!e) e = s + SDL_strlen(s);
            } else {
                while (*s == ' ') s++;
                if (!*s) break;
                for (e = s; *e && *e != ' '; e++) {}
            }
            klist_push(h, KLIST(*ret), kstr_new(h, s, (int)(e - s)));
            if (!*e) break;
            s = e + (sep ? SDL_strlen(sep) : 0);
        }
        return 0;
    }
    default: /* startswith */
        NARGS(1, 1, "startswith");
        if (a[0].t != KT_STR) return kvm_error(vm, "startswith() needs a text");
        *ret = kv_bool(SDL_strncmp(KSTR(self)->s, KSTR(a[0])->s, (size_t)KSTR(a[0])->len) == 0);
        return 0;
    }
}

static void module(kvm *vm, const char *name, const char **names, knative_fn *fns, int n) {
    kv mod = kdict_new(&vm->heap, KT_DICT);
    for (int i = 0; i < n; i++) {
        int id = kvm_native(vm, names[i], fns[i], NULL);
        kv f;
        f.t = KT_NATIVE;
        f.u.i = id;
        kdict_set(&vm->heap, KDICT(mod), kvm_str(vm, names[i]), f);
    }
    kvm_set_global(vm, name, mod);
}

/* C integer division and remainder: truncate toward zero (Python floors). */
static int c_int_args(kvm *vm, kv *a, int n, const char *op) {
    if (n != 2 || (a[0].t != KT_INT && a[0].t != KT_BOOL) || (a[1].t != KT_INT && a[1].t != KT_BOOL))
        return kvm_error(vm, "%s needs two whole numbers", op);
    if (a[1].u.i == 0) return kvm_error(vm, "Division by zero");
    return 0;
}
static int b_cdiv(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    if (c_int_args(vm, a, n, "/")) return -1;
    *ret = kv_int(a[0].u.i / a[1].u.i);
    return 0;
}
static int b_cmod(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    if (c_int_args(vm, a, n, "%")) return -1;
    *ret = kv_int(a[0].u.i % a[1].u.i);
    return 0;
}

/* Deep copy of lists and objects (for C arrays and structs, which are values). */
static kv deep_copy(kvm *vm, kv v) {
    if (v.t == KT_LIST) {
        kv out = klist_new(&vm->heap, KLIST(v)->len);
        for (int i = 0; i < KLIST(v)->len; i++) klist_push(&vm->heap, KLIST(out), deep_copy(vm, KLIST(v)->a[i]));
        return out;
    }
    if (v.t == KT_OBJ) {
        kv out = kdict_new(&vm->heap, KT_OBJ);
        for (int i = 0; i < KDICT(v)->cap; i++)
            if (KDICT(v)->keys[i].t != KT_NIL && KDICT(v)->keys[i].t != KT_BOOL) kdict_set(&vm->heap, KDICT(out), KDICT(v)->keys[i], deep_copy(vm, KDICT(v)->vals[i]));
        return out;
    }
    return v;
}

/* _charat(s, i): the character code at i (KITE C's s[i]); 0 past the end. */
static int b_charat(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    if (n != 2 || a[0].t != KT_STR || a[1].t != KT_INT) return kvm_error(vm, "_charat() needs a text and a position");
    int64_t i = a[1].u.i;
    if (i < 0) return kvm_error(vm, "Position %lld is outside the text", (long long)i);
    *ret = kv_int(i < KSTR(a[0])->len ? (unsigned char)KSTR(a[0])->s[i] : 0);
    return 0;
}

/* _array(n, template): a list of n independent copies of template. */
static int b_array(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    if (n != 2 || a[0].t != KT_INT || a[0].u.i < 0 || a[0].u.i > 65536) return kvm_error(vm, "Array size must be 0..65536");
    *ret = klist_new(&vm->heap, (int)a[0].u.i);
    for (int64_t i = 0; i < a[0].u.i; i++) klist_push(&vm->heap, KLIST(*ret), deep_copy(vm, a[1]));
    return 0;
}

void kbuiltins_register(kvm *vm, unsigned seed) {
    g_seed = seed ? seed : 1;
    static const struct { const char *n; knative_fn f; } core[] = {
        {"print", b_print}, {"len", b_len}, {"range", b_range}, {"str", b_str}, {"int", b_int},
        {"float", b_float}, {"bool", b_bool}, {"abs", b_abs}, {"min", b_min}, {"max", b_max},
        {"round", b_round}, {"list", b_list}, {"obj", b_obj}, {"type", b_type},
        {"_cdiv", b_cdiv}, {"_cmod", b_cmod}, {"_array", b_array},
        {"_charat", b_charat}};
    for (size_t i = 0; i < SDL_arraysize(core); i++) kvm_native(vm, core[i].n, core[i].f, NULL);
    const char *rn[] = {"randint", "random", "choice"};
    knative_fn rf[] = {b_randint, b_random, b_choice};
    module(vm, "random", rn, rf, 3);
    const char *mn[] = {"sqrt", "sin", "cos", "floor", "ceil", "atan2"};
    knative_fn mf[] = {m_sqrt_guard, m_sin, m_cos, m_floor, m_ceil, m_atan2};
    module(vm, "math", mn, mf, 6);
    kdict_set(&vm->heap, KDICT(kvm_get_global(vm, "math")), kvm_str(vm, "pi"), kv_float(3.141592653589793));
    kscheme_register(vm);
    khaskell_register(vm);
}
