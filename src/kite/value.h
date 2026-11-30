#ifndef KITE_VALUE_H
#define KITE_VALUE_H
#include <stdint.h>
#include <stddef.h>
/* KITE-16 values: small tagged unions; heap objects are tracked for mark & sweep GC. */
typedef enum { KT_NIL, KT_BOOL, KT_INT, KT_FLOAT, KT_STR, KT_LIST, KT_DICT, KT_OBJ, KT_FUNC, KT_NATIVE,
               KT_BOUND, KT_ITER, KT_CLOS, KT_PAIR, KT_THUNK } kt_type;

typedef struct kobj { uint8_t type, marked; struct kobj *next; } kobj;
typedef struct { uint8_t t; union { int64_t i; double f; kobj *o; } u; } kv;

typedef struct { kobj h; int len; uint32_t hash; char s[]; } kstr;
typedef struct { kobj h; int len, cap; kv *a; } klist;
typedef struct { kobj h; int count, cap; kv *keys, *vals; } kdict;   /* also KT_OBJ (attribute bag) */
typedef struct { kobj h; kv self; int method; } kbound;                /* builtin method bound to a value */
typedef struct { kobj h; kv src; int64_t pos, end, step; } kiter;      /* range / list / dict-key / str */
typedef struct { kobj h; int proto, n, cap; kv *env; } kclos;          /* function + captured values */
typedef struct { kobj h; kv car, cdr; } kpair;                         /* Scheme cons cell; '() is None */
#define KPAIR(v) ((kpair *)(v).u.o)
/* Haskell's lazy values: state 0 = not yet (v is a function to run), 1 = running, 2 = done (v is the value) */
typedef struct { kobj h; int state; kv v; } kthunk;
#define KTHUNK(v) ((kthunk *)(v).u.o)

typedef struct kheap {
    kobj *objects;
    size_t bytes, limit, next_gc;
    int count;
} kheap;

#define KNIL ((kv){KT_NIL, {0}})
static inline kv kv_int(int64_t i) { kv v; v.t = KT_INT; v.u.i = i; return v; }
static inline kv kv_float(double f) { kv v; v.t = KT_FLOAT; v.u.f = f; return v; }
static inline kv kv_bool(int b) { kv v; v.t = KT_BOOL; v.u.i = b != 0; return v; }
static inline kv kv_obj(int type, void *o) { kv v; v.t = (uint8_t)type; v.u.o = o; return v; }
#define KSTR(v) ((kstr *)(v).u.o)
#define KLIST(v) ((klist *)(v).u.o)
#define KDICT(v) ((kdict *)(v).u.o)

void   kheap_init(kheap *h, size_t limit);
void   kheap_free(kheap *h);
kv     kstr_new(kheap *h, const char *s, int len);
kv     kstr_cat(kheap *h, kv a, kv b);
kv     klist_new(kheap *h, int cap);
void   klist_push(kheap *h, klist *l, kv v);
kv     kdict_new(kheap *h, int type);              /* KT_DICT or KT_OBJ */
kv    *kdict_get(kdict *d, kv key);                /* NULL if missing */
void   kdict_set(kheap *h, kdict *d, kv key, kv val);
int    kdict_del(kdict *d, kv key);                /* 1 if removed */
kv     kbound_new(kheap *h, kv self, int method);
kv     kiter_new(kheap *h, kv src, int64_t pos, int64_t end, int64_t step);
kv     kclos_new(kheap *h, int proto);
kv     kpair_new(kheap *h, kv car, kv cdr);
kv     kthunk_new(kheap *h, kv fn);
void   kclos_push(kclos *c, kv v);

int      kv_truthy(kv v);
int      kv_equal(kv a, kv b);
uint32_t kv_hash(kv v);
int      kv_is_num(kv v);
double   kv_num(kv v);
const char *kv_type_name(kv v);
/* Append a printable form (like Python's str(); repr inside containers) to buf. */
void   kv_format(kv v, char *buf, size_t size, int repr);
/* Mark phase helpers; sweep frees everything unmarked. */
void   kv_mark(kv v);
void   kheap_sweep(kheap *h);
#endif
