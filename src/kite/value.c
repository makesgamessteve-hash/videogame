#include "kite/value.h"
#include <SDL3/SDL.h>
#include <math.h>

static void *alloc(kheap *h, int type, size_t size) {
    kobj *o = SDL_calloc(1, size);
    o->type = (uint8_t)type;
    o->next = h->objects;
    h->objects = o;
    h->bytes += size;
    h->count++;
    return o;
}

void kheap_init(kheap *h, size_t limit) {
    SDL_zerop(h);
    h->limit = limit;
    h->next_gc = 256 * 1024;
}

static size_t obj_free(kobj *o) {
    size_t n = 0;
    switch (o->type) {
    case KT_STR: n = sizeof(kstr) + (size_t)((kstr *)o)->len + 1; break;
    case KT_LIST: n = sizeof(klist) + sizeof(kv) * (size_t)((klist *)o)->cap; SDL_free(((klist *)o)->a); break;
    case KT_DICT:
    case KT_OBJ:
        n = sizeof(kdict) + 2 * sizeof(kv) * (size_t)((kdict *)o)->cap;
        SDL_free(((kdict *)o)->keys);
        SDL_free(((kdict *)o)->vals);
        break;
    case KT_BOUND: n = sizeof(kbound); break;
    case KT_PAIR: n = sizeof(kpair); break;
    case KT_THUNK: n = sizeof(kthunk); break;
    case KT_CLOS: n = sizeof(kclos) + sizeof(kv) * (size_t)((kclos *)o)->cap; SDL_free(((kclos *)o)->env); break;
    default: n = sizeof(kiter); break;
    }
    SDL_free(o);
    return n;
}

void kheap_free(kheap *h) {
    while (h->objects) {
        kobj *n = h->objects->next;
        obj_free(h->objects);
        h->objects = n;
    }
    h->bytes = 0;
    h->count = 0;
}

static uint32_t hash_bytes(const char *s, int len) {
    uint32_t x = 2166136261u;
    for (int i = 0; i < len; i++) x = (x ^ (unsigned char)s[i]) * 16777619u;
    return x;
}

kv kstr_new(kheap *h, const char *s, int len) {
    if (len < 0) len = (int)SDL_strlen(s);
    kstr *o = alloc(h, KT_STR, sizeof(kstr) + (size_t)len + 1);
    SDL_memcpy(o->s, s, (size_t)len);
    o->s[len] = 0;
    o->len = len;
    o->hash = hash_bytes(s, len);
    return kv_obj(KT_STR, o);
}

kv kstr_cat(kheap *h, kv a, kv b) {
    kstr *x = KSTR(a), *y = KSTR(b);
    kstr *o = alloc(h, KT_STR, sizeof(kstr) + (size_t)x->len + (size_t)y->len + 1);
    SDL_memcpy(o->s, x->s, (size_t)x->len);
    SDL_memcpy(o->s + x->len, y->s, (size_t)y->len + 1);
    o->len = x->len + y->len;
    o->hash = hash_bytes(o->s, o->len);
    return kv_obj(KT_STR, o);
}

kv klist_new(kheap *h, int cap) {
    klist *l = alloc(h, KT_LIST, sizeof(klist));
    l->cap = cap > 0 ? cap : 4;
    l->a = SDL_calloc((size_t)l->cap, sizeof(kv));
    h->bytes += sizeof(kv) * (size_t)l->cap;
    return kv_obj(KT_LIST, l);
}

void klist_push(kheap *h, klist *l, kv v) {
    if (l->len == l->cap) {
        h->bytes += sizeof(kv) * (size_t)l->cap;
        l->cap *= 2;
        l->a = SDL_realloc(l->a, sizeof(kv) * (size_t)l->cap);
    }
    l->a[l->len++] = v;
}

kv kdict_new(kheap *h, int type) {
    kdict *d = alloc(h, type, sizeof(kdict));
    d->cap = 8;
    d->keys = SDL_calloc(8, sizeof(kv));
    d->vals = SDL_calloc(8, sizeof(kv));
    h->bytes += 16 * sizeof(kv);
    return kv_obj(type, d);
}

/* Open addressing; deleted slots keep key KT_BOOL "tombstone" with u.i == 2. */
static int is_tomb(kv k) { return k.t == KT_BOOL && k.u.i == 2; }

static int find(kdict *d, kv key) {
    uint32_t i = kv_hash(key) & (uint32_t)(d->cap - 1);
    for (int n = 0; n < d->cap; n++, i = (i + 1) & (uint32_t)(d->cap - 1)) {
        if (d->keys[i].t == KT_NIL) return -1;
        if (!is_tomb(d->keys[i]) && kv_equal(d->keys[i], key)) return (int)i;
    }
    return -1;
}

kv *kdict_get(kdict *d, kv key) {
    int i = find(d, key);
    return i < 0 ? NULL : &d->vals[i];
}

static void insert(kdict *d, kv key, kv val) {
    uint32_t i = kv_hash(key) & (uint32_t)(d->cap - 1);
    while (d->keys[i].t != KT_NIL && !is_tomb(d->keys[i])) i = (i + 1) & (uint32_t)(d->cap - 1);
    d->keys[i] = key;
    d->vals[i] = val;
    d->count++;
}

void kdict_set(kheap *h, kdict *d, kv key, kv val) {
    int i = find(d, key);
    if (i >= 0) { d->vals[i] = val; return; }
    if ((d->count + 1) * 4 > d->cap * 3) {
        kv *ok = d->keys, *ov = d->vals;
        int oc = d->cap;
        h->bytes += 2 * sizeof(kv) * (size_t)d->cap;
        d->cap *= 2;
        d->keys = SDL_calloc((size_t)d->cap, sizeof(kv));
        d->vals = SDL_calloc((size_t)d->cap, sizeof(kv));
        d->count = 0;
        for (int j = 0; j < oc; j++)
            if (ok[j].t != KT_NIL && !is_tomb(ok[j])) insert(d, ok[j], ov[j]);
        SDL_free(ok);
        SDL_free(ov);
    }
    insert(d, key, val);
}

int kdict_del(kdict *d, kv key) {
    int i = find(d, key);
    if (i < 0) return 0;
    d->keys[i].t = KT_BOOL;
    d->keys[i].u.i = 2;
    d->vals[i] = KNIL;
    d->count--; /* tombstone still occupies the slot for probing */
    return 1;
}

kv kbound_new(kheap *h, kv self, int method) {
    kbound *b = alloc(h, KT_BOUND, sizeof(kbound));
    b->self = self;
    b->method = method;
    return kv_obj(KT_BOUND, b);
}

kv kiter_new(kheap *h, kv src, int64_t pos, int64_t end, int64_t step) {
    kiter *it = alloc(h, KT_ITER, sizeof(kiter));
    it->src = src;
    it->pos = pos;
    it->end = end;
    it->step = step;
    return kv_obj(KT_ITER, it);
}

kv kpair_new(kheap *h, kv car, kv cdr) {
    kpair *p = alloc(h, KT_PAIR, sizeof(kpair));
    p->car = car;
    p->cdr = cdr;
    return kv_obj(KT_PAIR, p);
}

kv kthunk_new(kheap *h, kv fn) {
    kthunk *t = alloc(h, KT_THUNK, sizeof(kthunk));
    t->v = fn;
    return kv_obj(KT_THUNK, t);
}

kv kclos_new(kheap *h, int proto) {
    kclos *c = alloc(h, KT_CLOS, sizeof(kclos));
    c->proto = proto;
    return kv_obj(KT_CLOS, c);
}

void kclos_push(kclos *c, kv v) {
    if (c->n == c->cap) {
        c->cap = c->cap ? c->cap * 2 : 4;
        c->env = SDL_realloc(c->env, sizeof(kv) * (size_t)c->cap);
    }
    c->env[c->n++] = v;
}

int kv_truthy(kv v) {
    switch (v.t) {
    case KT_NIL: return 0;
    case KT_BOOL: case KT_INT: return v.u.i != 0;
    case KT_FLOAT: return v.u.f != 0;
    case KT_STR: return KSTR(v)->len > 0;
    case KT_LIST: return KLIST(v)->len > 0;
    case KT_DICT: return KDICT(v)->count > 0;
    default: return 1;
    }
}

int kv_is_num(kv v) { return v.t == KT_INT || v.t == KT_FLOAT || v.t == KT_BOOL; }
double kv_num(kv v) { return v.t == KT_FLOAT ? v.u.f : (double)v.u.i; }

int kv_equal(kv a, kv b) {
    if (kv_is_num(a) && kv_is_num(b)) {
        if (a.t != KT_FLOAT && b.t != KT_FLOAT) return a.u.i == b.u.i;
        return kv_num(a) == kv_num(b);
    }
    if (a.t != b.t) return 0;
    switch (a.t) {
    case KT_NIL: return 1;
    case KT_STR: return KSTR(a)->len == KSTR(b)->len && SDL_memcmp(KSTR(a)->s, KSTR(b)->s, (size_t)KSTR(a)->len) == 0;
    case KT_LIST: {
        klist *x = KLIST(a), *y = KLIST(b);
        if (x == y) return 1;
        if (x->len != y->len) return 0;
        for (int i = 0; i < x->len; i++)
            if (!kv_equal(x->a[i], y->a[i])) return 0;
        return 1;
    }
    case KT_FUNC: case KT_NATIVE: return a.u.i == b.u.i;
    case KT_PAIR: return a.u.o == b.u.o || (kv_equal(KPAIR(a)->car, KPAIR(b)->car) && kv_equal(KPAIR(a)->cdr, KPAIR(b)->cdr));
    default: return a.u.o == b.u.o;
    }
}

uint32_t kv_hash(kv v) {
    switch (v.t) {
    case KT_STR: return KSTR(v)->hash;
    case KT_BOOL: case KT_INT: return (uint32_t)(v.u.i * 2654435761u);
    case KT_FLOAT:
        if (v.u.f == floor(v.u.f) && fabs(v.u.f) < 9e15) return (uint32_t)((int64_t)v.u.f * 2654435761u);
        return (uint32_t)(v.u.f * 1000003.0);
    default: return (uint32_t)(uintptr_t)v.u.o;
    }
}

const char *kv_type_name(kv v) {
    static const char *names[] = {"None", "bool", "int", "float", "str", "list", "dict", "object",
                                  "function", "function", "method", "iterator", "function", "pair", "lazy value"};
    return names[v.t];
}

static void put(char *buf, size_t size, const char *s) { SDL_strlcat(buf, s, size); }

void kv_format(kv v, char *buf, size_t size, int repr) {
    char tmp[64];
    switch (v.t) {
    case KT_NIL: put(buf, size, "None"); break;
    case KT_BOOL: put(buf, size, v.u.i ? "True" : "False"); break;
    case KT_INT: SDL_snprintf(tmp, sizeof tmp, "%lld", (long long)v.u.i); put(buf, size, tmp); break;
    case KT_FLOAT:
        if (v.u.f == floor(v.u.f) && fabs(v.u.f) < 1e15) SDL_snprintf(tmp, sizeof tmp, "%.1f", v.u.f);
        else SDL_snprintf(tmp, sizeof tmp, "%.10g", v.u.f);
        put(buf, size, tmp);
        break;
    case KT_STR:
        if (repr) put(buf, size, "'");
        put(buf, size, KSTR(v)->s);
        if (repr) put(buf, size, "'");
        break;
    case KT_LIST: {
        put(buf, size, "[");
        for (int i = 0; i < KLIST(v)->len && SDL_strlen(buf) < size - 1; i++) {
            if (i) put(buf, size, ", ");
            kv_format(KLIST(v)->a[i], buf, size, 1);
        }
        put(buf, size, "]");
        break;
    }
    case KT_PAIR: {
        put(buf, size, "(");
        for (kv x = v; SDL_strlen(buf) < size - 1;) {
            kv_format(KPAIR(x)->car, buf, size, 1);
            x = KPAIR(x)->cdr;
            if (x.t == KT_NIL) break;
            if (x.t != KT_PAIR) { put(buf, size, " . "); kv_format(x, buf, size, 1); break; }
            put(buf, size, " ");
        }
        put(buf, size, ")");
        break;
    }
    case KT_DICT: case KT_OBJ: {
        kdict *d = KDICT(v);
        int first = 1;
        put(buf, size, v.t == KT_DICT ? "{" : "object(");
        for (int i = 0; i < d->cap && SDL_strlen(buf) < size - 1; i++) {
            if (d->keys[i].t == KT_NIL || is_tomb(d->keys[i])) continue;
            if (!first) put(buf, size, ", ");
            first = 0;
            kv_format(d->keys[i], buf, size, v.t == KT_DICT);
            put(buf, size, v.t == KT_DICT ? ": " : "=");
            kv_format(d->vals[i], buf, size, 1);
        }
        put(buf, size, v.t == KT_DICT ? "}" : ")");
        break;
    }
    default:
        SDL_snprintf(tmp, sizeof tmp, "<%s>", kv_type_name(v));
        put(buf, size, tmp);
        break;
    }
}

void kv_mark(kv v) {
    if (v.t < KT_STR || v.t == KT_FUNC || v.t == KT_NATIVE) return;
    kobj *o = v.u.o;
    if (o->marked) return;
    o->marked = 1;
    switch (v.t) {
    case KT_LIST: for (int i = 0; i < KLIST(v)->len; i++) kv_mark(KLIST(v)->a[i]); break;
    case KT_DICT: case KT_OBJ:
        for (int i = 0; i < KDICT(v)->cap; i++) { kv_mark(KDICT(v)->keys[i]); kv_mark(KDICT(v)->vals[i]); }
        break;
    case KT_BOUND: kv_mark(((kbound *)o)->self); break;
    case KT_ITER: kv_mark(((kiter *)o)->src); break;
    case KT_CLOS: for (int i = 0; i < ((kclos *)o)->n; i++) kv_mark(((kclos *)o)->env[i]); break;
    case KT_PAIR: kv_mark(((kpair *)o)->car); kv_mark(((kpair *)o)->cdr); break;
    case KT_THUNK: kv_mark(((kthunk *)o)->v); break;
    default: break;
    }
}

void kheap_sweep(kheap *h) {
    kobj **p = &h->objects;
    while (*p) {
        kobj *o = *p;
        if (o->marked) {
            o->marked = 0;
            p = &o->next;
        } else {
            *p = o->next;
            size_t n = obj_free(o);
            h->bytes = h->bytes > n ? h->bytes - n : 0;
            h->count--;
        }
    }
    h->next_gc = h->bytes * 2 > 256 * 1024 ? h->bytes * 2 : 256 * 1024;
}
