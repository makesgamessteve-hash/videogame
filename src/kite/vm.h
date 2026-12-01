#ifndef KITE_VM_H
#define KITE_VM_H
#include "kite/value.h"
/* The KITE-16 virtual CPU. Instructions are 32 bits: op(8) A(8) B(8) C(8), or op A Bx(16).
   Its text form is KITE Assembler; every language compiles to it. */
typedef enum {
    OP_NOP, OP_MOVE, OP_LOADK, OP_LOADNIL, OP_LOADBOOL, OP_GETG, OP_SETG,
    OP_ADD, OP_SUB, OP_MUL, OP_DIV, OP_IDIV, OP_MOD, OP_POW,
    OP_EQ, OP_NE, OP_LT, OP_LE, OP_GT, OP_GE, OP_NOT, OP_NEG, OP_LEN,
    OP_JMP, OP_JZ, OP_JNZ, OP_CALL, OP_RET, OP_NEWLIST, OP_NEWDICT, OP_GETI, OP_SETI,
    OP_GETATTR, OP_SETATTR, OP_ITER, OP_NEXT, OP_CLOSURE,
    OP_LOAD, OP_STORE, OP_PUSH, OP_POP, OP_JSR, OP_RTS, OP_FRAME, OP_HALT, OP_IN,
    OP_CAPTURE, OP_GETUP, /* closures: add R[B] to the function in R[A]; R[A] = captured value B */
    OP_JF,                /* jump if R[A] is exactly False (Scheme: everything else is true) */
    OP_TAILCALL,          /* CALL that replaces the current function (Scheme loops); always followed by RET */
    OP_THUNK,             /* R[A] = a lazy value that runs the function in R[A] the first time it is needed */
    OP_FORCE,             /* if R[A] is a lazy value, compute it (once) and put the result in R[A] */
    OP_COUNT
} kop;

#define K_A(i) ((int)((i) >> 8 & 0xFF))
#define K_B(i) ((int)((i) >> 16 & 0xFF))
#define K_C(i) ((int)((i) >> 24 & 0xFF))
#define K_BX(i) ((int)((i) >> 16 & 0xFFFF))
#define K_SBX(i) (K_BX(i) - 32767)
#define K_OP(i) ((kop)((i) & 0xFF))
#define K_ABC(op, a, b, c) ((uint32_t)(op) | ((uint32_t)(a) & 0xFF) << 8 | ((uint32_t)(b) & 0xFF) << 16 | ((uint32_t)(c) & 0xFF) << 24)
#define K_ABX(op, a, bx) ((uint32_t)(op) | ((uint32_t)(a) & 0xFF) << 8 | ((uint32_t)(bx) & 0xFFFF) << 16)

#define KITE_RAM 131072
#define KITE_STACK 16384
#define KITE_FRAMES 200
#define KITE_PSTACK 256

typedef struct {
    char name[32];
    uint32_t *code;
    int *lines;
    int ncode, ccap;
    kv *k;
    int nk, kcap;
    int nparams, nregs;
    int strict;           /* C: no negative list positions */
    char (*regnames)[16]; /* debug names of registers (locals), nregs entries */
} kproto;

typedef struct kvm kvm;
/* Native function: args in args[0..nargs-1]; write the result to *ret. Return 0, or KITE_YIELD
   to pause until the next frame, or -1 after calling kvm_error. */
typedef int (*knative_fn)(kvm *vm, kv *args, int nargs, kv *ret, void *ud);
#define KITE_YIELD 1

typedef struct { const char *name; knative_fn fn; void *ud; } knative;

typedef enum { KVM_READY, KVM_RUNNING, KVM_YIELDED, KVM_DONE, KVM_ERROR } kvm_state;

typedef struct { int proto, pc, base, ret_reg; kclos *clos; kthunk *update; } kframe;

struct kvm {
    kheap heap;
    kproto *protos;
    int nprotos, pcap;
    knative *natives;
    int nnatives, ncap;
    kv globals;            /* KT_DICT */
    kv stack[KITE_STACK];
    kframe frames[KITE_FRAMES];
    int nframes, host_depth;
    kv pstack[KITE_PSTACK];
    int npstack, rstack[KITE_PSTACK], nrstack;
    int64_t *ram;
    void (*on_poke)(kvm *vm, int addr, int64_t value, void *ud);
    void *poke_ud;
    void (*on_print)(kvm *vm, const char *text, void *ud);
    void *print_ud;
    long budget, steps;
    kvm_state state;
    char error[256];
    int error_line;
    int break_line, stepping, last_line; /* debugger: pause at line / when the line changes */
    int paused;
};

void kvm_init(kvm *vm, size_t mem_limit);
void kvm_free(kvm *vm);
int  kvm_add_proto(kvm *vm, const char *name);
int  kvm_const(kvm *vm, int proto, kv v);              /* index of (deduplicated) constant */
int  kvm_emit(kvm *vm, int proto, uint32_t ins, int line);
int  kvm_native(kvm *vm, const char *name, knative_fn fn, void *ud); /* also sets the global */
void kvm_set_global(kvm *vm, const char *name, kv v);
kv   kvm_get_global(kvm *vm, const char *name);
kv   kvm_str(kvm *vm, const char *s);
/* Error helpers for natives; always return -1. */
int  kvm_error(kvm *vm, const char *fmt, ...);
/* Start proto 0 (the program). Then run with a step budget; returns the new state. */
void kvm_start(kvm *vm);                /* = kvm_start_proto(vm, 0) */
void kvm_start_proto(kvm *vm, int proto);
kvm_state kvm_run(kvm *vm, long budget);
/* Call a function value synchronously (used for update/draw). 0 ok, -1 error, 1 yielded. */
int  kvm_call(kvm *vm, kv fn, kv *args, int nargs, kv *ret, long budget);
void kvm_gc(kvm *vm);
/* Compute a lazy value (from a native); *v becomes the result. 0 ok, -1 error. */
int  kvm_force(kvm *vm, kv *v);
int  kvm_current_line(const kvm *vm);
const char *kop_name(kop op);
int  kop_from_name(const char *name); /* -1 if unknown */
/* Format a value as str() would, into a new KITE string. */
kv   kvm_tostr(kvm *vm, kv v);
#endif
