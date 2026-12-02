#include "kite/vm.h"
#include <SDL3/SDL.h>
#include <math.h>
#include <stdarg.h>

static const char *op_names[OP_COUNT] = {
    "NOP", "MOVE", "LOADK", "LOADNIL", "LOADBOOL", "GETG", "SETG",
    "ADD", "SUB", "MUL", "DIV", "IDIV", "MOD", "POW",
    "EQ", "NE", "LT", "LE", "GT", "GE", "NOT", "NEG", "LEN",
    "JMP", "JZ", "JNZ", "CALL", "RET", "NEWLIST", "NEWDICT", "GETI", "SETI",
    "GETATTR", "SETATTR", "ITER", "NEXT", "CLOSURE",
    "LOAD", "STORE", "PUSH", "POP", "JSR", "RTS", "FRAME", "HALT", "IN",
    "CAPTURE", "GETUP", "JF", "TAILCALL", "THUNK", "FORCE"};

const char *kop_name(kop op) { return op < OP_COUNT ? op_names[op] : "?"; }

int kop_from_name(const char *name) {
    for (int i = 0; i < OP_COUNT; i++)
        if (SDL_strcasecmp(op_names[i], name) == 0) return i;
    return -1;
}

int kbuiltin_method(kvm *vm, kv self, const char *name);                     /* builtins.c */
int kbuiltin_call_method(kvm *vm, kv self, int method, kv *args, int n, kv *ret);

void kvm_init(kvm *vm, size_t mem_limit) {
    SDL_zerop(vm);
    kheap_init(&vm->heap, mem_limit);
    vm->globals = kdict_new(&vm->heap, KT_DICT);
    vm->ram = SDL_calloc(KITE_RAM, sizeof(int64_t));
    vm->break_line = -1;
}

void kvm_free(kvm *vm) {
    for (int i = 0; i < vm->nprotos; i++) {
        SDL_free(vm->protos[i].code);
        SDL_free(vm->protos[i].lines);
        SDL_free(vm->protos[i].k);
        SDL_free(vm->protos[i].regnames);
    }
    SDL_free(vm->protos);
    SDL_free(vm->natives);
    SDL_free(vm->ram);
    kheap_free(&vm->heap);
    SDL_zerop(vm);
}

int kvm_add_proto(kvm *vm, const char *name) {
    if (vm->nprotos == vm->pcap) {
        vm->pcap = vm->pcap ? vm->pcap * 2 : 8;
        vm->protos = SDL_realloc(vm->protos, sizeof(kproto) * (size_t)vm->pcap);
    }
    kproto *p = &vm->protos[vm->nprotos];
    SDL_zerop(p);
    SDL_strlcpy(p->name, name, sizeof p->name);
    p->regnames = SDL_calloc(256, sizeof *p->regnames);
    return vm->nprotos++;
}

int kvm_const(kvm *vm, int pi, kv v) {
    kproto *p = &vm->protos[pi];
    for (int i = 0; i < p->nk; i++)
        if (p->k[i].t == v.t && kv_equal(p->k[i], v)) return i;
    if (p->nk == p->kcap) {
        p->kcap = p->kcap ? p->kcap * 2 : 16;
        p->k = SDL_realloc(p->k, sizeof(kv) * (size_t)p->kcap);
    }
    p->k[p->nk] = v;
    return p->nk++;
}

int kvm_emit(kvm *vm, int pi, uint32_t ins, int line) {
    kproto *p = &vm->protos[pi];
    if (p->ncode == p->ccap) {
        p->ccap = p->ccap ? p->ccap * 2 : 64;
        p->code = SDL_realloc(p->code, sizeof(uint32_t) * (size_t)p->ccap);
        p->lines = SDL_realloc(p->lines, sizeof(int) * (size_t)p->ccap);
    }
    p->code[p->ncode] = ins;
    p->lines[p->ncode] = line;
    return p->ncode++;
}

kv kvm_str(kvm *vm, const char *s) { return kstr_new(&vm->heap, s, -1); }

void kvm_set_global(kvm *vm, const char *name, kv v) { kdict_set(&vm->heap, KDICT(vm->globals), kvm_str(vm, name), v); }

kv kvm_get_global(kvm *vm, const char *name) {
    kv key = kvm_str(vm, name);
    kv *v = kdict_get(KDICT(vm->globals), key);
    return v ? *v : KNIL;
}

int kvm_native(kvm *vm, const char *name, knative_fn fn, void *ud) {
    if (vm->nnatives == vm->ncap) {
        vm->ncap = vm->ncap ? vm->ncap * 2 : 64;
        vm->natives = SDL_realloc(vm->natives, sizeof(knative) * (size_t)vm->ncap);
    }
    vm->natives[vm->nnatives] = (knative){name, fn, ud};
    kv v;
    v.t = KT_NATIVE;
    v.u.i = vm->nnatives;
    kvm_set_global(vm, name, v);
    return vm->nnatives++;
}

int kvm_current_line(const kvm *vm) {
    if (!vm->nframes) return 0;
    const kframe *f = &vm->frames[vm->nframes - 1];
    const kproto *p = &vm->protos[f->proto];
    int pc = f->pc > 0 ? f->pc - 1 : 0;
    return pc < p->ncode ? p->lines[pc] : 0;
}

int kvm_error(kvm *vm, const char *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    SDL_vsnprintf(vm->error, sizeof vm->error, fmt, ap);
    va_end(ap);
    vm->error_line = kvm_current_line(vm);
    vm->state = KVM_ERROR;
    return -1;
}

kv kvm_tostr(kvm *vm, kv v) {
    if (v.t == KT_STR) return v;
    char buf[512] = "";
    kv_format(v, buf, sizeof buf, 0);
    return kvm_str(vm, buf);
}

void kvm_gc(kvm *vm) {
    kv_mark(vm->globals);
    int top = 0;
    for (int i = 0; i < vm->nframes; i++) {
        int t = vm->frames[i].base + vm->protos[vm->frames[i].proto].nregs;
        if (t > top) top = t;
    }
    for (int i = 0; i < top && i < KITE_STACK; i++) kv_mark(vm->stack[i]);
    for (int i = 0; i < vm->npstack; i++) kv_mark(vm->pstack[i]);
    for (int i = 0; i < vm->nframes; i++)
        if (vm->frames[i].clos) kv_mark(kv_obj(KT_CLOS, vm->frames[i].clos));
    for (int p = 0; p < vm->nprotos; p++)
        for (int i = 0; i < vm->protos[p].nk; i++) kv_mark(vm->protos[p].k[i]);
    kheap_sweep(&vm->heap);
}

static int push_frame(kvm *vm, int proto, int base, int ret_reg) {
    if (vm->nframes == KITE_FRAMES || base + vm->protos[proto].nregs >= KITE_STACK)
        return kvm_error(vm, "Too many functions inside each other (endless recursion?)");
    for (int i = vm->protos[proto].nparams; i < vm->protos[proto].nregs; i++) vm->stack[base + i] = KNIL;
    vm->frames[vm->nframes++] = (kframe){proto, 0, base, ret_reg, NULL, NULL};
    return 0;
}

void kvm_start_proto(kvm *vm, int proto) {
    vm->nframes = vm->npstack = vm->nrstack = vm->host_depth = 0;
    vm->state = KVM_RUNNING;
    vm->error[0] = 0;
    push_frame(vm, proto, 0, -1);
}

void kvm_start(kvm *vm) { kvm_start_proto(vm, 0); }

static int arith(kvm *vm, kop op, kv a, kv b, kv *out) {
    if (op == OP_ADD && a.t == KT_STR && b.t == KT_STR) { *out = kstr_cat(&vm->heap, a, b); return 0; }
    if (op == OP_ADD && a.t == KT_LIST && b.t == KT_LIST) {
        *out = klist_new(&vm->heap, KLIST(a)->len + KLIST(b)->len);
        for (int i = 0; i < KLIST(a)->len; i++) klist_push(&vm->heap, KLIST(*out), KLIST(a)->a[i]);
        for (int i = 0; i < KLIST(b)->len; i++) klist_push(&vm->heap, KLIST(*out), KLIST(b)->a[i]);
        return 0;
    }
    if (op == OP_MUL && ((a.t == KT_STR && b.t == KT_INT) || (a.t == KT_INT && b.t == KT_STR))) {
        kv s = a.t == KT_STR ? a : b;
        int64_t n = a.t == KT_INT ? a.u.i : b.u.i;
        if (n < 0) n = 0;
        if (n * KSTR(s)->len > 1 << 20) return kvm_error(vm, "That text would be too long");
        char *buf = SDL_malloc((size_t)(n * KSTR(s)->len) + 1);
        for (int64_t i = 0; i < n; i++) SDL_memcpy(buf + i * KSTR(s)->len, KSTR(s)->s, (size_t)KSTR(s)->len);
        *out = kstr_new(&vm->heap, buf, (int)(n * KSTR(s)->len));
        SDL_free(buf);
        return 0;
    }
    if (!kv_is_num(a) || !kv_is_num(b))
        return kvm_error(vm, "Can't do %s with %s and %s", kop_name(op), kv_type_name(a), kv_type_name(b));
    int ints = a.t != KT_FLOAT && b.t != KT_FLOAT;
    double x = kv_num(a), y = kv_num(b);
    switch (op) {
    case OP_ADD: *out = ints ? kv_int(a.u.i + b.u.i) : kv_float(x + y); break;
    case OP_SUB: *out = ints ? kv_int(a.u.i - b.u.i) : kv_float(x - y); break;
    case OP_MUL: *out = ints ? kv_int(a.u.i * b.u.i) : kv_float(x * y); break;
    case OP_DIV:
        if (y == 0) return kvm_error(vm, "Division by zero");
        *out = kv_float(x / y);
        break;
    case OP_IDIV:
    case OP_MOD:
        if (y == 0) return kvm_error(vm, "Division by zero");
        if (ints) {
            int64_t q = a.u.i / b.u.i, r = a.u.i % b.u.i;
            if (r != 0 && ((r < 0) != (b.u.i < 0))) { q--; r += b.u.i; } /* floor semantics like Python */
            *out = kv_int(op == OP_IDIV ? q : r);
        } else {
            double q = floor(x / y);
            *out = kv_float(op == OP_IDIV ? q : x - q * y);
        }
        break;
    default: { /* POW */
        if (ints && b.u.i >= 0) {
            int64_t r = 1, base = a.u.i, e = b.u.i;
            while (e) { if (e & 1) r *= base; base *= base; e >>= 1; }
            *out = kv_int(r);
        } else {
            *out = kv_float(pow(x, y));
        }
    }
    }
    return 0;
}

static int compare(kvm *vm, kop op, kv a, kv b, kv *out) {
    if (op == OP_EQ || op == OP_NE) { *out = kv_bool(kv_equal(a, b) == (op == OP_EQ)); return 0; }
    int c;
    if (kv_is_num(a) && kv_is_num(b)) {
        double x = kv_num(a), y = kv_num(b);
        c = x < y ? -1 : x > y;
    } else if (a.t == KT_STR && b.t == KT_STR) {
        c = SDL_strcmp(KSTR(a)->s, KSTR(b)->s);
    } else {
        return kvm_error(vm, "Can't compare %s with %s", kv_type_name(a), kv_type_name(b));
    }
    int r = op == OP_LT ? c < 0 : op == OP_LE ? c <= 0 : op == OP_GT ? c > 0 : c >= 0;
    *out = kv_bool(r);
    return 0;
}

static int index_of(kvm *vm, int64_t len, kv idx, int64_t *out) {
    if (idx.t != KT_INT && idx.t != KT_BOOL) return kvm_error(vm, "List positions must be whole numbers, not %s", kv_type_name(idx));
    int strict = vm->nframes && vm->protos[vm->frames[vm->nframes - 1].proto].strict;
    int64_t i = idx.u.i < 0 && !strict ? idx.u.i + len : idx.u.i;
    if (i < 0 || i >= len) return kvm_error(vm, "Position %lld is outside the list (length %lld)", (long long)idx.u.i, (long long)len);
    *out = i;
    return 0;
}

static int get_index(kvm *vm, kv o, kv idx, kv *out) {
    int64_t i;
    if (o.t == KT_PAIR && idx.t == KT_INT && (idx.u.i == 0 || idx.u.i == 1)) { /* head / tail */
        *out = idx.u.i ? KPAIR(o)->cdr : KPAIR(o)->car;
        return 0;
    }
    if (o.t == KT_LIST) {
        if (index_of(vm, KLIST(o)->len, idx, &i)) return -1;
        *out = KLIST(o)->a[i];
    } else if (o.t == KT_STR) {
        if (index_of(vm, KSTR(o)->len, idx, &i)) return -1;
        *out = kstr_new(&vm->heap, KSTR(o)->s + i, 1);
    } else if (o.t == KT_DICT) {
        kv *v = kdict_get(KDICT(o), idx);
        if (!v) {
            char k[64] = "";
            kv_format(idx, k, sizeof k, 1);
            return kvm_error(vm, "The key %s is not in the dictionary", k);
        }
        *out = *v;
    } else {
        return kvm_error(vm, "Can't use [] on %s", kv_type_name(o));
    }
    return 0;
}

static int set_index(kvm *vm, kv o, kv idx, kv val) {
    int64_t i;
    if (o.t == KT_LIST) {
        if (index_of(vm, KLIST(o)->len, idx, &i)) return -1;
        KLIST(o)->a[i] = val;
    } else if (o.t == KT_DICT) {
        kdict_set(&vm->heap, KDICT(o), idx, val);
    } else {
        return kvm_error(vm, "Can't change items of %s", kv_type_name(o));
    }
    return 0;
}

static int make_iter(kvm *vm, kv src, kv *out) {
    switch (src.t) {
    case KT_ITER: *out = src; return 0;
    case KT_LIST: *out = kiter_new(&vm->heap, src, 0, -1, 1); return 0;
    case KT_STR: *out = kiter_new(&vm->heap, src, 0, KSTR(src)->len, 1); return 0;
    case KT_DICT: *out = kiter_new(&vm->heap, src, 0, KDICT(src)->cap, 1); return 0;
    default: return kvm_error(vm, "Can't loop over %s", kv_type_name(src));
    }
}

/* Next value of an iterator; returns 0 when exhausted. */
static int iter_next(kvm *vm, kiter *it, kv *out) {
    switch (it->src.t) {
    case KT_NIL: /* range */
        if ((it->step > 0 && it->pos >= it->end) || (it->step < 0 && it->pos <= it->end)) return 0;
        *out = kv_int(it->pos);
        it->pos += it->step;
        return 1;
    case KT_LIST:
        if (it->pos >= KLIST(it->src)->len) return 0;
        *out = KLIST(it->src)->a[it->pos++];
        return 1;
    case KT_STR:
        if (it->pos >= it->end) return 0;
        *out = kstr_new(&vm->heap, KSTR(it->src)->s + it->pos++, 1);
        return 1;
    default: { /* dict keys */
        kdict *d = KDICT(it->src);
        while (it->pos < d->cap && (d->keys[it->pos].t == KT_NIL || (d->keys[it->pos].t == KT_BOOL && d->keys[it->pos].u.i == 2)))
            it->pos++;
        if (it->pos >= d->cap) return 0;
        *out = d->keys[it->pos++];
        return 1;
    }
    }
}

static int get_attr(kvm *vm, kv o, kv name, kv *out) {
    if (o.t == KT_OBJ) {
        kv *v = kdict_get(KDICT(o), name);
        if (!v) return kvm_error(vm, "This object has no '%s'", KSTR(name)->s);
        *out = *v;
        return 0;
    }
    if (o.t == KT_DICT && KSTR(name)->s[0] != '_') { /* module dicts like math.sqrt */
        kv *v = kdict_get(KDICT(o), name);
        if (v && (v->t == KT_NATIVE || v->t == KT_FUNC || kv_is_num(*v))) { *out = *v; return 0; }
    }
    int m = kbuiltin_method(vm, o, KSTR(name)->s);
    if (m < 0) return kvm_error(vm, "%s has no '%s'", kv_type_name(o), KSTR(name)->s);
    *out = kbound_new(&vm->heap, o, m);
    return 0;
}

/* Call value fn whose arguments are at stack[base+1..]; result goes to stack[ret_abs] (or frame). */
static int call_value(kvm *vm, kv fn, int abs_a, int nargs) {
    kv *args = &vm->stack[abs_a + 1], ret = KNIL;
    if (fn.t == KT_FUNC || fn.t == KT_CLOS) {
        int proto = fn.t == KT_FUNC ? (int)fn.u.i : ((kclos *)fn.u.o)->proto;
        kproto *p = &vm->protos[proto];
        if (nargs != p->nparams)
            return kvm_error(vm, "%s() needs %d argument(s) but got %d", p->name, p->nparams, nargs);
        int caller_base = vm->nframes ? vm->frames[vm->nframes - 1].base : 0;
        if (push_frame(vm, proto, abs_a + 1, abs_a - caller_base) != 0) return -1;
        vm->frames[vm->nframes - 1].clos = fn.t == KT_CLOS ? (kclos *)fn.u.o : NULL;
        return 0;
    }
    int rc;
    if (fn.t == KT_NATIVE) {
        knative *n = &vm->natives[fn.u.i];
        rc = n->fn(vm, args, nargs, &ret, n->ud);
    } else if (fn.t == KT_BOUND) {
        kbound *b = (kbound *)fn.u.o;
        rc = kbuiltin_call_method(vm, b->self, b->method, args, nargs, &ret);
    } else {
        return kvm_error(vm, "%s is not a function", kv_type_name(fn));
    }
    if (rc < 0) {
        if (vm->state != KVM_ERROR) kvm_error(vm, "error in function");
        return -1;
    }
    vm->stack[abs_a] = ret;
    if (rc == KITE_YIELD) vm->state = KVM_YIELDED;
    return 0;
}

static void do_ret(kvm *vm, kframe *f, kv r) {
    int ret_reg = f->ret_reg;
    if (f->update) { f->update->v = r; f->update->state = 2; }
    vm->nframes--;
    if (vm->nframes > vm->host_depth && ret_reg >= 0) vm->stack[vm->frames[vm->nframes - 1].base + ret_reg] = r;
    else vm->stack[f->base - 1 >= 0 ? f->base - 1 : 0] = r;
}

kvm_state kvm_run(kvm *vm, long budget) {
    if (vm->state == KVM_YIELDED || vm->paused) vm->state = KVM_RUNNING;
    vm->paused = 0;
    vm->steps = 0;
    vm->budget = budget;
    while (vm->state == KVM_RUNNING) {
        if (vm->nframes <= vm->host_depth) { vm->state = KVM_DONE; break; }
        kframe *f = &vm->frames[vm->nframes - 1];
        kproto *p = &vm->protos[f->proto];
        if (f->pc >= p->ncode) { /* fell off the end: return None */
            kv none = KNIL;
            vm->nframes--;
            if (vm->nframes > vm->host_depth && f->ret_reg >= 0) vm->stack[vm->frames[vm->nframes - 1].base + f->ret_reg] = none;
            continue;
        }
        int line = p->lines[f->pc];
        if ((vm->break_line == line || (vm->stepping && line != vm->last_line)) && !vm->paused && vm->steps > 0) {
            vm->last_line = line;
            vm->paused = 1;
            vm->state = KVM_YIELDED;
            break;
        }
        vm->last_line = line;
        if (++vm->steps > budget) {
            kvm_error(vm, "Your program is taking too long (an endless loop without frame()?)");
            break;
        }
        uint32_t ins = p->code[f->pc++];
        kv *R = &vm->stack[f->base];
        kop op = K_OP(ins);
        if ((op == OP_LOADK || op == OP_GETG || op == OP_SETG) && K_BX(ins) >= p->nk) { /* defence in depth */
            kvm_error(vm, "Broken program (bad constant)");
            break;
        }
        int a = K_A(ins), b = K_B(ins), c = K_C(ins);
        kv tmp;
        switch (K_OP(ins)) {
        case OP_NOP: break;
        case OP_MOVE: R[a] = R[b]; break;
        case OP_LOADK: R[a] = p->k[K_BX(ins)]; break;
        case OP_LOADNIL: R[a] = KNIL; break;
        case OP_LOADBOOL: R[a] = kv_bool(b); break;
        case OP_GETG: {
            kv *g = kdict_get(KDICT(vm->globals), p->k[K_BX(ins)]);
            if (!g) { kvm_error(vm, "I don't know '%s' yet", KSTR(p->k[K_BX(ins)])->s); break; }
            R[a] = *g;
            break;
        }
        case OP_SETG: kdict_set(&vm->heap, KDICT(vm->globals), p->k[K_BX(ins)], R[a]); break;
        case OP_ADD: case OP_SUB: case OP_MUL: case OP_DIV: case OP_IDIV: case OP_MOD: case OP_POW:
            if (arith(vm, K_OP(ins), R[b], R[c], &tmp) == 0) R[a] = tmp;
            break;
        case OP_EQ: case OP_NE: case OP_LT: case OP_LE: case OP_GT: case OP_GE:
            if (compare(vm, K_OP(ins), R[b], R[c], &tmp) == 0) R[a] = tmp;
            break;
        case OP_NOT: R[a] = kv_bool(!kv_truthy(R[b])); break;
        case OP_NEG:
            if (R[b].t == KT_INT || R[b].t == KT_BOOL) R[a] = kv_int(-R[b].u.i);
            else if (R[b].t == KT_FLOAT) R[a] = kv_float(-R[b].u.f);
            else kvm_error(vm, "Can't make %s negative", kv_type_name(R[b]));
            break;
        case OP_LEN:
            if (R[b].t == KT_STR) R[a] = kv_int(KSTR(R[b])->len);
            else if (R[b].t == KT_LIST) R[a] = kv_int(KLIST(R[b])->len);
            else if (R[b].t == KT_DICT) R[a] = kv_int(KDICT(R[b])->count);
            else kvm_error(vm, "%s has no length", kv_type_name(R[b]));
            break;
        case OP_JMP: f->pc += K_SBX(ins); break;
        case OP_JZ: if (!kv_truthy(R[a])) f->pc += K_SBX(ins); break;
        case OP_JNZ: if (kv_truthy(R[a])) f->pc += K_SBX(ins); break;
        case OP_CALL: call_value(vm, R[a], f->base + a, b); break;
        case OP_RET: do_ret(vm, f, b ? R[a] : KNIL); break;
        case OP_JF: if (R[a].t == KT_BOOL && !R[a].u.i) f->pc += K_SBX(ins); break;
        case OP_THUNK:
            if (R[a].t != KT_FUNC && R[a].t != KT_CLOS) { kvm_error(vm, "THUNK needs a function"); break; }
            R[a] = kthunk_new(&vm->heap, R[a]);
            break;
        case OP_FORCE: {
            while (R[a].t == KT_THUNK && KTHUNK(R[a])->state == 2) R[a] = KTHUNK(R[a])->v;
            if (R[a].t != KT_THUNK) break;
            kthunk *th = KTHUNK(R[a]);
            if (th->state == 1) { kvm_error(vm, "This value needs itself to be computed (an endless loop)"); break; }
            kv fn = th->v;
            int proto = fn.t == KT_FUNC ? (int)fn.u.i : ((kclos *)fn.u.o)->proto;
            th->state = 1;
            /* run it above our registers (the slot between is cleared for the collector); the result comes back into R[a] */
            if (f->base + p->nregs < KITE_STACK) vm->stack[f->base + p->nregs] = KNIL;
            if (push_frame(vm, proto, f->base + p->nregs + 1, a) != 0) break;
            vm->frames[vm->nframes - 1].clos = fn.t == KT_CLOS ? (kclos *)fn.u.o : NULL;
            vm->frames[vm->nframes - 1].update = th;
            f->pc--; /* FORCE again after the return: the result may be lazy too */
            break;
        }
        case OP_TAILCALL: {
            kv fn = R[a];
            if ((fn.t == KT_FUNC || fn.t == KT_CLOS) && f->base > 0 && vm->nframes > vm->host_depth) {
                int proto = fn.t == KT_FUNC ? (int)fn.u.i : ((kclos *)fn.u.o)->proto;
                kproto *np = &vm->protos[proto];
                if (b != np->nparams) { kvm_error(vm, "%s() needs %d argument(s) but got %d", np->name, np->nparams, b); break; }
                if (f->base + np->nregs >= KITE_STACK) { kvm_error(vm, "Out of stack"); break; }
                kv *dst = &vm->stack[f->base - 1];
                for (int i = 0; i <= b; i++) dst[i] = R[a + i];
                for (int i = np->nparams; i < np->nregs; i++) R[i] = KNIL;
                f->proto = proto;
                f->pc = 0;
                f->clos = fn.t == KT_CLOS ? (kclos *)fn.u.o : NULL;
            } else {
                call_value(vm, fn, f->base + a, b); /* natives: a plain call; the RET after it returns */
            }
            break;
        }
        case OP_NEWLIST:
            tmp = klist_new(&vm->heap, c);
            for (int i = 0; i < c; i++) klist_push(&vm->heap, KLIST(tmp), R[b + i]);
            R[a] = tmp;
            break;
        case OP_NEWDICT:
            tmp = kdict_new(&vm->heap, KT_DICT);
            for (int i = 0; i < c; i++) kdict_set(&vm->heap, KDICT(tmp), R[b + 2 * i], R[b + 2 * i + 1]);
            R[a] = tmp;
            break;
        case OP_GETI: if (get_index(vm, R[b], R[c], &tmp) == 0) R[a] = tmp; break;
        case OP_SETI: set_index(vm, R[a], R[b], R[c]); break;
        case OP_GETATTR: if (get_attr(vm, R[b], p->k[c], &tmp) == 0) R[a] = tmp; break;
        case OP_SETATTR:
            if (R[a].t != KT_OBJ) kvm_error(vm, "Can't set '%s' on %s", KSTR(p->k[b])->s, kv_type_name(R[a]));
            else kdict_set(&vm->heap, KDICT(R[a]), p->k[b], R[c]);
            break;
        case OP_ITER: if (make_iter(vm, R[b], &tmp) == 0) R[a] = tmp; break;
        case OP_NEXT: {
            int more = iter_next(vm, (kiter *)R[b].u.o, &tmp);
            if (more) R[a] = tmp;
            R[c] = kv_bool(more);
            break;
        }
        case OP_CLOSURE: R[a].t = KT_FUNC; R[a].u.i = K_BX(ins); break;
        case OP_CAPTURE:
            if (R[a].t == KT_FUNC) R[a] = kclos_new(&vm->heap, (int)R[a].u.i);
            if (R[a].t != KT_CLOS) { kvm_error(vm, "CAPTURE needs a function"); break; }
            kclos_push((kclos *)R[a].u.o, R[b]);
            break;
        case OP_GETUP:
            if (!f->clos || b >= f->clos->n) { kvm_error(vm, "GETUP %d: no such captured value", b); break; }
            R[a] = f->clos->env[b];
            break;
        case OP_LOAD: case OP_STORE: {
            kv addr = K_OP(ins) == OP_LOAD ? R[b] : R[a];
            if (addr.t != KT_INT || addr.u.i < 0 || addr.u.i >= KITE_RAM) {
                kvm_error(vm, "Memory address must be 0..%d", KITE_RAM - 1);
                break;
            }
            if (K_OP(ins) == OP_LOAD) {
                R[a] = kv_int(vm->ram[addr.u.i]);
            } else if (!kv_is_num(R[b])) {
                kvm_error(vm, "Memory can only hold numbers");
            } else {
                vm->ram[addr.u.i] = (int64_t)kv_num(R[b]);
                if (vm->on_poke) vm->on_poke(vm, (int)addr.u.i, vm->ram[addr.u.i], vm->poke_ud);
            }
            break;
        }
        case OP_PUSH:
            if (vm->npstack == KITE_PSTACK) kvm_error(vm, "Stack overflow (too many PUSH)");
            else vm->pstack[vm->npstack++] = R[a];
            break;
        case OP_POP:
            if (!vm->npstack) kvm_error(vm, "POP with an empty stack");
            else R[a] = vm->pstack[--vm->npstack];
            break;
        case OP_JSR:
            if (vm->nrstack == KITE_PSTACK) kvm_error(vm, "Too many JSR without RTS");
            else { vm->rstack[vm->nrstack++] = f->pc; f->pc += K_SBX(ins); }
            break;
        case OP_RTS:
            if (!vm->nrstack) kvm_error(vm, "RTS without JSR");
            else f->pc = vm->rstack[--vm->nrstack];
            break;
        case OP_FRAME: vm->state = KVM_YIELDED; break;
        case OP_HALT: vm->nframes = vm->host_depth; vm->state = KVM_DONE; break;
        case OP_IN:
            if (R[c].t == KT_LIST) {
                int found = 0;
                for (int i = 0; i < KLIST(R[c])->len && !found; i++) found = kv_equal(KLIST(R[c])->a[i], R[b]);
                R[a] = kv_bool(found);
            } else if (R[c].t == KT_DICT || R[c].t == KT_OBJ) {
                R[a] = kv_bool(kdict_get(KDICT(R[c]), R[b]) != NULL);
            } else if (R[c].t == KT_STR && R[b].t == KT_STR) {
                R[a] = kv_bool(SDL_strstr(KSTR(R[c])->s, KSTR(R[b])->s) != NULL);
            } else {
                kvm_error(vm, "Can't look for %s inside %s", kv_type_name(R[b]), kv_type_name(R[c]));
            }
            break;
        default: kvm_error(vm, "Unknown instruction %d", (int)K_OP(ins)); break;
        }
        if (vm->heap.bytes > vm->heap.next_gc) {
            kvm_gc(vm);
            if (vm->heap.bytes > vm->heap.limit) kvm_error(vm, "Out of memory");
        }
    }
    return vm->state;
}

int kvm_force(kvm *vm, kv *v) {
    while (v->t == KT_THUNK) {
        kthunk *th = KTHUNK(*v);
        if (th->state == 2) { *v = th->v; continue; }
        if (th->state == 1) return kvm_error(vm, "This value needs itself to be computed (an endless loop)");
        th->state = 1;
        kvm_state saved = vm->state;
        long steps = vm->steps, budget = vm->budget;
        kv r;
        int rc = kvm_call(vm, th->v, NULL, 0, &r, budget - steps);
        vm->steps += steps;
        vm->budget = budget;
        if (rc != 0) return -1;
        vm->state = saved;
        th->v = r;
        th->state = 2;
        *v = r;
    }
    return 0;
}

int kvm_call(kvm *vm, kv fn, kv *args, int nargs, kv *ret, long budget) {
    if (fn.t != KT_FUNC && fn.t != KT_CLOS) {
        kvm_error(vm, "%s is not a function", kv_type_name(fn));
        return -1;
    }
    int saved_depth = vm->host_depth;
    /* place the call above every live frame */
    int base = 0;
    for (int i = 0; i < vm->nframes; i++) {
        int t = vm->frames[i].base + vm->protos[vm->frames[i].proto].nregs;
        if (t > base) base = t;
    }
    if (base + nargs + 1 >= KITE_STACK) { kvm_error(vm, "Out of stack"); return -1; }
    vm->stack[base] = KNIL; /* the result's slot: the collector must not see an old value there */
    for (int i = 0; i < nargs; i++) vm->stack[base + 1 + i] = args[i];
    vm->host_depth = vm->nframes;
    vm->state = KVM_RUNNING;
    if (call_value(vm, fn, base, nargs) != 0) { vm->host_depth = saved_depth; return -1; }
    vm->frames[vm->nframes - 1].ret_reg = -1;
    kvm_state st = kvm_run(vm, budget);
    if (st == KVM_YIELDED) {
        /* callbacks can't pause: drop the frames */
        vm->nframes = vm->host_depth;
        vm->state = KVM_DONE;
    }
    vm->host_depth = saved_depth;
    if (st == KVM_ERROR) return -1;
    if (ret) *ret = vm->stack[base];
    vm->state = KVM_DONE;
    return 0;
}
