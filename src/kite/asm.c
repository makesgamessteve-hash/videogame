#include "kite/asm.h"
#include <SDL3/SDL.h>
#include <stdlib.h>

#define SCRATCH 40
#define MAX_LABELS 512
#define MAX_FIX 2048

typedef enum { A_NONE, A_REG, A_NUM, A_STR, A_NAME } akind;
typedef struct { akind k; int reg; double num; int is_float; char s[64]; } arg;

typedef struct {
    kvm *vm;
    int line, proto;
    char labels[MAX_LABELS][32];
    int label_pc[MAX_LABELS], nlabels;
    struct { int at, line; char name[32]; } fix[MAX_FIX];
    int nfix;
    char *err;
    int errsz, *errline;
} A;

static int aerr(A *a, const char *fmt, const char *x) {
    SDL_snprintf(a->err, (size_t)a->errsz, fmt, x);
    *a->errline = a->line;
    return -1;
}

static int emit(A *a, uint32_t ins) { return kvm_emit(a->vm, a->proto, ins, a->line); }

static int parse_arg(A *a, const char **pp, arg *out) {
    const char *p = *pp;
    SDL_zerop(out);
    while (*p == ' ' || *p == '\t') p++;
    if (!*p || *p == ';') return 0;
    if ((*p == 'R' || *p == 'r') && SDL_isdigit(p[1])) {
        out->k = A_REG;
        long r = strtol(p + 1, (char **)&p, 10);
        if (r < 0 || r > 31) return aerr(a, "Registers go from R0 to R31, not %s", "that");
        out->reg = (int)r;
    } else if (*p == '"') {
        const char *e = SDL_strchr(p + 1, '"');
        if (!e) return aerr(a, "A text is missing its closing %s", "\"");
        int n = (int)(e - p - 1);
        if (n > 63) n = 63;
        SDL_memcpy(out->s, p + 1, (size_t)n);
        out->k = A_STR;
        p = e + 1;
    } else if (SDL_isdigit(*p) || *p == '-' || *p == '.') {
        char *e;
        out->k = A_NUM;
        if (p[0] == '0' && (p[1] == 'x' || p[1] == 'X')) out->num = (double)strtoll(p + 2, &e, 16);
        else out->num = SDL_strtod(p, &e);
        for (const char *q = p; q < e; q++) if (*q == '.') out->is_float = 1;
        if (e == p) return aerr(a, "'%s' is not a number", p);
        p = e;
    } else if (SDL_isalpha(*p) || *p == '_') {
        int n = 0;
        out->k = A_NAME;
        while ((SDL_isalnum(*p) || *p == '_') && n < 31) out->s[n++] = *p++;
    } else {
        char c[2] = {*p, 0};
        return aerr(a, "I don't understand '%s'", c);
    }
    while (*p == ' ' || *p == '\t') p++;
    if (*p == ',') p++;
    *pp = p;
    return 1;
}

static int konst(A *a, const arg *x) {
    kv v = x->k == A_STR ? kvm_str(a->vm, x->s) : x->is_float ? kv_float(x->num) : kv_int((int64_t)x->num);
    return kvm_const(a->vm, a->proto, v);
}

/* Get any operand into a register (immediates and names use a scratch register). */
static int value_reg(A *a, const arg *x, int scratch) {
    if (x->k == A_REG) return x->reg;
    if (x->k == A_NAME) emit(a, K_ABX(OP_GETG, scratch, kvm_const(a->vm, a->proto, kvm_str(a->vm, x->s))));
    else emit(a, K_ABX(OP_LOADK, scratch, konst(a, x)));
    return scratch;
}

static int jump_to(A *a, kop op, int reg, const arg *label) {
    if (label->k != A_NAME) return aerr(a, "Expected a label to jump to%s", "");
    if (a->nfix == MAX_FIX) return aerr(a, "Too many jumps%s", "");
    int at = emit(a, K_ABX(op, reg, 0));
    a->fix[a->nfix].at = at;
    a->fix[a->nfix].line = a->line;
    SDL_strlcpy(a->fix[a->nfix++].name, label->s, 32);
    return 0;
}

static int need(A *a, int got, int want, const char *op) {
    if (got != want) {
        char msg[96];
        SDL_snprintf(msg, sizeof msg, "%s needs %d operand(s)", op, want);
        return aerr(a, "%s", msg);
    }
    return 0;
}

static int need_reg(A *a, const arg *x, const char *op) {
    if (x->k != A_REG) return aerr(a, "%s needs a register like R0 here", op);
    return 0;
}

static int instruction(A *a, const char *op, arg *x, int n) {
    static const struct { const char *name; kop op; } arith[] = {
        {"ADD", OP_ADD}, {"SUB", OP_SUB}, {"MUL", OP_MUL}, {"DIV", OP_DIV}, {"IDIV", OP_IDIV}, {"MOD", OP_MOD},
        {"POW", OP_POW}, {"EQ", OP_EQ}, {"NE", OP_NE}, {"LT", OP_LT}, {"LE", OP_LE}, {"GT", OP_GT}, {"GE", OP_GE}, {"IN", OP_IN}};
    static const struct { const char *name; kop op; } cj[] = {
        {"JEQ", OP_EQ}, {"JNE", OP_NE}, {"JLT", OP_LT}, {"JLE", OP_LE}, {"JGT", OP_GT}, {"JGE", OP_GE}};
    for (size_t i = 0; i < SDL_arraysize(arith); i++)
        if (!SDL_strcasecmp(op, arith[i].name)) {
            if (need(a, n, 3, op) || need_reg(a, &x[0], op)) return -1;
            emit(a, K_ABC(arith[i].op, x[0].reg, value_reg(a, &x[1], SCRATCH), value_reg(a, &x[2], SCRATCH + 1)));
            return 0;
        }
    for (size_t i = 0; i < SDL_arraysize(cj); i++)
        if (!SDL_strcasecmp(op, cj[i].name)) {
            if (need(a, n, 3, op)) return -1;
            emit(a, K_ABC(cj[i].op, SCRATCH + 2, value_reg(a, &x[0], SCRATCH), value_reg(a, &x[1], SCRATCH + 1)));
            return jump_to(a, OP_JNZ, SCRATCH + 2, &x[2]);
        }
    if (!SDL_strcasecmp(op, "MOV") || !SDL_strcasecmp(op, "MOVE")) {
        if (need(a, n, 2, op)) return -1;
        if (x[0].k == A_NAME) { /* store into a named variable */
            emit(a, K_ABX(OP_SETG, value_reg(a, &x[1], SCRATCH), kvm_const(a->vm, a->proto, kvm_str(a->vm, x[0].s))));
            return 0;
        }
        if (need_reg(a, &x[0], op)) return -1;
        if (x[1].k == A_REG) emit(a, K_ABC(OP_MOVE, x[0].reg, x[1].reg, 0));
        else value_reg(a, &x[1], x[0].reg);
        return 0;
    }
    if (!SDL_strcasecmp(op, "LOADK")) {
        if (need(a, n, 2, op) || need_reg(a, &x[0], op)) return -1;
        value_reg(a, &x[1], x[0].reg);
        return 0;
    }
    if (!SDL_strcasecmp(op, "NOT") || !SDL_strcasecmp(op, "NEG") || !SDL_strcasecmp(op, "LEN")) {
        if (need(a, n, 2, op) || need_reg(a, &x[0], op)) return -1;
        kop o = !SDL_strcasecmp(op, "NOT") ? OP_NOT : !SDL_strcasecmp(op, "NEG") ? OP_NEG : OP_LEN;
        emit(a, K_ABC(o, x[0].reg, value_reg(a, &x[1], SCRATCH), 0));
        return 0;
    }
    if (!SDL_strcasecmp(op, "JMP") || !SDL_strcasecmp(op, "JSR")) {
        if (need(a, n, 1, op)) return -1;
        return jump_to(a, !SDL_strcasecmp(op, "JMP") ? OP_JMP : OP_JSR, 0, &x[0]);
    }
    if (!SDL_strcasecmp(op, "JZ") || !SDL_strcasecmp(op, "JNZ")) {
        if (need(a, n, 2, op)) return -1;
        return jump_to(a, !SDL_strcasecmp(op, "JZ") ? OP_JZ : OP_JNZ, value_reg(a, &x[0], SCRATCH), &x[1]);
    }
    if (!SDL_strcasecmp(op, "SYS") || !SDL_strcasecmp(op, "CALL")) {
        /* SYS name, args...        -> call, ignore the result
           CALL Rd, name, args...   -> call, result into Rd */
        int with_result = !SDL_strcasecmp(op, "CALL"), f = with_result;
        if (with_result && (n < 2 || x[0].k != A_REG)) return aerr(a, "CALL needs a result register first, like CALL R1, %s", "name");
        if (n <= f || x[f].k != A_NAME) return aerr(a, "%s needs the name of a function", op);
        if (n - f - 1 > 8) return aerr(a, "%s can pass at most 8 values", op); /* sspr takes 8 */
        emit(a, K_ABX(OP_GETG, SCRATCH, kvm_const(a->vm, a->proto, kvm_str(a->vm, x[f].s))));
        for (int i = f + 1; i < n; i++) {
            int dst = SCRATCH + i - f;
            if (x[i].k == A_REG) emit(a, K_ABC(OP_MOVE, dst, x[i].reg, 0));
            else value_reg(a, &x[i], dst);
        }
        emit(a, K_ABC(OP_CALL, SCRATCH, n - f - 1, 0));
        if (with_result) emit(a, K_ABC(OP_MOVE, x[0].reg, SCRATCH, 0));
        return 0;
    }
    if (!SDL_strcasecmp(op, "LOAD")) {
        if (need(a, n, 2, op) || need_reg(a, &x[0], op)) return -1;
        emit(a, K_ABC(OP_LOAD, x[0].reg, value_reg(a, &x[1], SCRATCH), 0));
        return 0;
    }
    if (!SDL_strcasecmp(op, "STORE")) {
        if (need(a, n, 2, op)) return -1;
        emit(a, K_ABC(OP_STORE, value_reg(a, &x[0], SCRATCH), value_reg(a, &x[1], SCRATCH + 1), 0));
        return 0;
    }
    if (!SDL_strcasecmp(op, "PUSH")) {
        if (need(a, n, 1, op)) return -1;
        emit(a, K_ABC(OP_PUSH, value_reg(a, &x[0], SCRATCH), 0, 0));
        return 0;
    }
    if (!SDL_strcasecmp(op, "POP")) {
        if (need(a, n, 1, op) || need_reg(a, &x[0], op)) return -1;
        emit(a, K_ABC(OP_POP, x[0].reg, 0, 0));
        return 0;
    }
    if (!SDL_strcasecmp(op, "GETI")) {
        if (need(a, n, 3, op) || need_reg(a, &x[0], op)) return -1;
        emit(a, K_ABC(OP_GETI, x[0].reg, value_reg(a, &x[1], SCRATCH), value_reg(a, &x[2], SCRATCH + 1)));
        return 0;
    }
    if (!SDL_strcasecmp(op, "SETI")) {
        if (need(a, n, 3, op)) return -1;
        emit(a, K_ABC(OP_SETI, value_reg(a, &x[0], SCRATCH), value_reg(a, &x[1], SCRATCH + 1), value_reg(a, &x[2], SCRATCH + 2)));
        return 0;
    }
    if (!SDL_strcasecmp(op, "NEWLIST")) {
        if (need(a, n, 3, op) || need_reg(a, &x[0], op) || need_reg(a, &x[1], op) || x[2].k != A_NUM)
            return aerr(a, "NEWLIST needs: register, first register, count%s", "");
        emit(a, K_ABC(OP_NEWLIST, x[0].reg, x[1].reg, (int)x[2].num));
        return 0;
    }
    static const struct { const char *name; kop op; } plain[] = {{"RTS", OP_RTS}, {"FRAME", OP_FRAME}, {"HALT", OP_HALT}, {"NOP", OP_NOP}};
    for (size_t i = 0; i < SDL_arraysize(plain); i++)
        if (!SDL_strcasecmp(op, plain[i].name)) {
            if (need(a, n, 0, op)) return -1;
            emit(a, K_ABC(plain[i].op, 0, 0, 0));
            return 0;
        }
    return aerr(a, "I don't know the instruction '%s'", op);
}

int kite_assemble(kvm *vm, const char *src, char *err, int errsz, int *line) {
    A *a = SDL_calloc(1, sizeof *a);
    a->vm = vm;
    a->err = err;
    a->errsz = errsz;
    a->errline = line;
    *line = 0;
    a->proto = kvm_add_proto(vm, "main");
    int rc = 0;
    const char *p = src;
    while (*p && rc == 0) {
        a->line++;
        const char *eol = SDL_strchr(p, '\n');
        if (!eol) eol = p + SDL_strlen(p);
        char buf[256];
        size_t len = (size_t)(eol - p) < sizeof buf - 1 ? (size_t)(eol - p) : sizeof buf - 1;
        SDL_memcpy(buf, p, len);
        buf[len] = 0;
        p = *eol ? eol + 1 : eol;
        char *s = buf;
        for (char *cr = s; *cr; cr++) if (*cr == '\r') *cr = ' '; /* files saved with Windows line ends */
        char *semi = SDL_strchr(s, ';');
        if (semi) *semi = 0;
        while (*s == ' ' || *s == '\t') s++;
        char *colon = SDL_strchr(s, ':');
        if (colon) { /* label */
            *colon = 0;
            if (a->nlabels == MAX_LABELS) { rc = aerr(a, "Too many labels%s", ""); break; }
            for (int i = 0; i < a->nlabels; i++)
                if (!SDL_strcmp(a->labels[i], s)) { rc = aerr(a, "The label '%s' is used twice", s); break; }
            if (rc) break;
            SDL_strlcpy(a->labels[a->nlabels], s, 32);
            a->label_pc[a->nlabels++] = vm->protos[a->proto].ncode;
            s = colon + 1;
            while (*s == ' ' || *s == '\t') s++;
        }
        if (!*s || *s == '\r') continue;
        char op[16] = {0};
        int n = 0;
        while ((SDL_isalpha(*s)) && n < 15) op[n++] = *s++;
        arg x[10]; /* CALL Rd, name and 8 values */
        int na = 0, r;
        while (na < 10 && (r = parse_arg(a, (const char **)&s, &x[na])) > 0) na++;
        if (r < 0) { rc = -1; break; }
        arg extra;
        if (na == 10 && parse_arg(a, (const char **)&s, &extra) > 0) { rc = aerr(a, "Too many operands%s", ""); break; }
        rc = instruction(a, op, x, na);
    }
    for (int i = 0; i < a->nfix && rc == 0; i++) {
        int target = -1;
        for (int l = 0; l < a->nlabels; l++) if (!SDL_strcmp(a->labels[l], a->fix[i].name)) target = a->label_pc[l];
        if (target < 0) {
            a->line = a->fix[i].line;
            rc = aerr(a, "There is no label called '%s'", a->fix[i].name);
            break;
        }
        uint32_t *ins = &vm->protos[a->proto].code[a->fix[i].at];
        *ins = (*ins & 0xFFFF) | (uint32_t)(target - (a->fix[i].at + 1) + 32767) << 16;
    }
    if (rc == 0) {
        kvm_emit(vm, a->proto, K_ABC(OP_HALT, 0, 0, 0), a->line);
        vm->protos[a->proto].nregs = SCRATCH + 9;
        rc = a->proto;
    }
    SDL_free(a);
    return rc;
}

static void konst_text(const kv *v, char *buf, size_t n) {
    buf[0] = 0;
    kv_format(*v, buf, n, 1);
}

char *kite_disassemble(const kvm *vm, int pi) {
    const kproto *p = &vm->protos[pi];
    size_t cap = 256 + (size_t)p->ncode * 96;
    char *out = SDL_malloc(cap), *targets = SDL_calloc((size_t)p->ncode + 1, 1);
    out[0] = 0;
    for (int i = 0; i < p->ncode; i++) {
        kop op = K_OP(p->code[i]);
        if (op == OP_JMP || op == OP_JZ || op == OP_JNZ || op == OP_JSR) {
            int t = i + 1 + K_SBX(p->code[i]);
            if (t >= 0 && t <= p->ncode) targets[t] = 1;
        }
    }
    char line[160];
    SDL_snprintf(line, sizeof line, "; function %s (%d parameter(s))\n", p->name, p->nparams);
    SDL_strlcat(out, line, cap);
    int last_line = -1;
    for (int i = 0; i < p->ncode; i++) {
        uint32_t ins = p->code[i];
        kop op = K_OP(ins);
        int a = K_A(ins), b = K_B(ins), c = K_C(ins);
        char kt[64];
        if (targets[i]) { SDL_snprintf(line, sizeof line, "L%d:\n", i); SDL_strlcat(out, line, cap); }
        switch (op) {
        case OP_LOADK: konst_text(&p->k[K_BX(ins)], kt, sizeof kt); SDL_snprintf(line, sizeof line, "    LOADK R%d, %s", a, kt); break;
        case OP_GETG: SDL_snprintf(line, sizeof line, "    GETG R%d, %s", a, KSTR(p->k[K_BX(ins)])->s); break;
        case OP_SETG: SDL_snprintf(line, sizeof line, "    SETG %s, R%d", KSTR(p->k[K_BX(ins)])->s, a); break;
        case OP_GETATTR: SDL_snprintf(line, sizeof line, "    GETATTR R%d, R%d.%s", a, b, KSTR(p->k[c])->s); break;
        case OP_SETATTR: SDL_snprintf(line, sizeof line, "    SETATTR R%d.%s, R%d", a, KSTR(p->k[b])->s, c); break;
        case OP_JMP: case OP_JSR: SDL_snprintf(line, sizeof line, "    %s L%d", kop_name(op), i + 1 + K_SBX(ins)); break;
        case OP_JZ: case OP_JNZ: case OP_JF: SDL_snprintf(line, sizeof line, "    %s R%d, L%d", kop_name(op), a, i + 1 + K_SBX(ins)); break;
        case OP_CLOSURE: SDL_snprintf(line, sizeof line, "    CLOSURE R%d, %s", a, vm->protos[K_BX(ins)].name); break;
        case OP_CALL: case OP_TAILCALL: SDL_snprintf(line, sizeof line, "    %s R%d, %d", kop_name(op), a, b); break;
        case OP_RET: SDL_snprintf(line, sizeof line, b ? "    RET R%d" : "    RET", a); break;
        case OP_LOADBOOL: SDL_snprintf(line, sizeof line, "    LOADBOOL R%d, %s", a, b ? "True" : "False"); break;
        case OP_NEWLIST: case OP_NEWDICT: SDL_snprintf(line, sizeof line, "    %s R%d, R%d, %d", kop_name(op), a, b, c); break;
        case OP_NOP: case OP_RTS: case OP_FRAME: case OP_HALT: SDL_snprintf(line, sizeof line, "    %s", kop_name(op)); break;
        case OP_LOADNIL: case OP_PUSH: case OP_POP: case OP_THUNK: case OP_FORCE: SDL_snprintf(line, sizeof line, "    %s R%d", kop_name(op), a); break;
        case OP_GETUP: SDL_snprintf(line, sizeof line, "    GETUP R%d, %d", a, b); break;
        case OP_MOVE: case OP_NOT: case OP_NEG: case OP_LEN: case OP_ITER: case OP_LOAD: case OP_STORE: case OP_CAPTURE:
            SDL_snprintf(line, sizeof line, "    %s R%d, R%d", kop_name(op), a, b);
            break;
        default: SDL_snprintf(line, sizeof line, "    %s R%d, R%d, R%d", kop_name(op), a, b, c); break;
        }
        SDL_strlcat(out, line, cap);
        if (p->lines[i] != last_line) {
            SDL_snprintf(line, sizeof line, "%*s; line %d", (int)(28 - SDL_strlen(line) > 0 ? 28 - SDL_strlen(line) : 1), "", p->lines[i]);
            SDL_strlcat(out, line, cap);
            last_line = p->lines[i];
        }
        SDL_strlcat(out, "\n", cap);
    }
    SDL_free(targets);
    return out;
}
