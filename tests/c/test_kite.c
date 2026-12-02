#include "utest.h"
#include "kite/vm.h"
#include "kite/builtins.h"
#include "kite/python.h"
#include "kite/asm.h"
#include <SDL3/SDL.h>
#include <string.h>

static char out[4096];
static void on_print(kvm *vm, const char *t, void *ud) { SDL_strlcat(out, t, sizeof out); SDL_strlcat(out, "\n", sizeof out); }

/* Compile and run; returns 0 ok, 1 compile error, 2 runtime error. Error text in err. */
static int run_lang(int lang, const char *src, char *err, long budget) {
    kvm *vm = SDL_malloc(sizeof *vm);
    kvm_init(vm, 4 << 20);
    kbuiltins_register(vm, 42);
    vm->on_print = on_print;
    out[0] = 0;
    int line;
    int rc = lang ? kite_assemble(vm, src, err, 200, &line) : kite_compile_python(vm, src, err, 200, &line);
    if (rc < 0) { kvm_free(vm); SDL_free(vm); return 1; }
    kvm_start(vm);
    kvm_state st;
    do st = kvm_run(vm, budget); while (st == KVM_YIELDED);
    if (st == KVM_ERROR) SDL_strlcpy(err, vm->error, 200);
    kvm_free(vm);
    SDL_free(vm);
    return st == KVM_ERROR ? 2 : 0;
}

static int py(const char *src, char *err) { return run_lang(0, src, err, 1000000); }

#define PY_OUT(src, expected) do { char e[200] = ""; int r_ = py(src, e); if (r_) SDL_Log("%s", e); ASSERT_EQ(0, r_); ASSERT_STREQ(expected, out); } while (0)
#define PY_ERR(src, code, needle) do { char e[200] = ""; ASSERT_EQ(code, py(src, e)); if (!strstr(e, needle)) SDL_Log("got: %s", e); ASSERT_TRUE(strstr(e, needle) != NULL); } while (0)

UTEST(python, arithmetic_and_print) {
    PY_OUT("print(1 + 2 * 3, 7 // 2, -7 // 2, 7 % 3, -7 % 3, 2 ** 10, 7 / 2)", "7 3 -4 1 2 1024 3.5\n");
    PY_OUT("print(1.5 * 2, 2 ** -1, 7.5 // 2, 7.5 % 2, -(3), +4, 0x10)", "3.0 0.5 3.0 1.5 -3 4 16\n");
    PY_OUT("print('ab' + 'cd', 'ab' * 3, 3 * 'x', [1] + [2])", "abcd ababab xxx [1, 2]\n");
    PY_OUT("x = 5\nx += 2\nx -= 1\nx *= 3\nx //= 4\nx %= 3\nx **= 3\nprint(x)\ny = 1.0\ny /= 4\nprint(y)", "1\n0.25\n");
}

UTEST(python, control_flow) {
    PY_OUT("for i in range(3):\n    if i == 0:\n        print('zero')\n    elif i == 1:\n        print('one')\n    else:\n        print('many')",
           "zero\none\nmany\n");
    PY_OUT("i = 0\nwhile True:\n    i += 1\n    if i < 3:\n        continue\n    break\nprint(i)", "3\n");
    PY_OUT("for i in range(10, 0, -3): print(i)", "10\n7\n4\n1\n");
    PY_OUT("t = 0\nfor c in 'abc': t += 1\nprint(t)", "3\n");
    PY_OUT("for k in {'a': 1}: print(k)", "a\n");
    PY_OUT("for a, b in [[1, 2], [3, 4]]: print(a + b)", "3\n7\n");
    PY_OUT("if 1 < 2 < 3: print('chain')\nif not (1 < 3 < 2): print('no')", "chain\nno\n");
    PY_OUT("print(1 if True else 2, 1 if False else 2)", "1 2\n");
    PY_OUT("n = 0\nprint(10 // n if n > 0 else 5, (1 if n else 2) if n == 0 and True else 3, [n] if n else [])", "5 2 []\n");
    PY_OUT("print(0 or 5, 3 and 4, None or 'x', 0 and 1)", "5 4 x 0\n");
    PY_OUT("print(2 in [1, 2], 'a' in {'a': 1}, 'b' not in 'abc', 3 is None, 3 is not None)", "True True False False True\n");
    PY_OUT("x = 1; y = 2; print(x + y)", "3\n");
    PY_OUT("if True:\n    pass\nprint('ok')", "ok\n");
}

UTEST(python, functions_and_scope) {
    PY_OUT("def add(a, b):\n    return a + b\nprint(add(2, 3))", "5\n");
    PY_OUT("def fact(n):\n    if n <= 1:\n        return 1\n    return n * fact(n - 1)\nprint(fact(10))", "3628800\n");
    PY_OUT("score = 0\ndef win():\n    global score\n    score += 10\nwin()\nwin()\nprint(score)", "20\n");
    PY_OUT("x = 'global'\ndef f():\n    x = 'local'\n    return x\nprint(f(), x)", "local global\n");
    PY_OUT("def f():\n    for i in range(3):\n        if i > 0:\n            print(x)\n        x = i\nf()", "0\n1\n");
    PY_OUT("def nothing():\n    return\nprint(nothing())", "None\n");
    PY_OUT("def g(a, b):\n    a, b = b, a\n    return [a, b]\nprint(g(1, 2))", "[2, 1]\n");
    PY_OUT("def f():\n    \"\"\"docstring\"\"\"\n    return 1\nprint(f())", "1\n");
}

UTEST(python, data_structures) {
    PY_OUT("l = [3, 1, 2]\nl.append(5)\nl.insert(0, 9)\nprint(l, len(l), l[0], l[-1], l.pop(), l.pop(0), l.index(1))", "[3, 1, 2] 5 9 5 5 9 1\n");
    PY_OUT("l = [1, 2, 3]\nl.remove(2)\nl[0] = 7\nl.insert(-1, 0)\nl.insert(99, 8)\nprint(l)", "[7, 0, 3, 8]\n");
    PY_OUT("d = {'a': 1, 'b': 2}\nd['c'] = 3\nprint(len(d), d['c'], d.get('z'), d.get('z', 0), d.get('a'))", "3 3 None 0 1\n");
    PY_OUT("d = {}\nd[1] = 'x'\nprint(d, d.keys(), d.values(), d.items())", "{1: 'x'} [1] ['x'] [[1, 'x']]\n");
    PY_OUT("a, b = [1, 2]\nprint(a, b)\nc = 1, 2\nprint(c, (), (5,))", "1 2\n[1, 2] [] [5]\n");
    PY_OUT("s = 'Hello World'\nprint(s.upper(), s.lower(), s[0], len(s), s.split(), 'a,b'.split(','), '-'.join(['x', 'y']), s.startswith('He'))",
           "HELLO WORLD hello world H 11 ['Hello', 'World'] ['a', 'b'] x-y True\n");
    PY_OUT("e = obj()\ne.x = 3\ne.x += 1\nprint(e.x, e, type(e), [1, 2] == [1, 2], [1] == [2], {'a': 1})", "4 object(x=4) object True False {'a': 1}\n");
    PY_OUT("print(list(range(3)), list([1]), list(), list(range(3, 0, -1)), str(), str(None), str(1.0), str(True))", "[0, 1, 2] [1] [] [3, 2, 1]  None 1.0 True\n");
    PY_OUT("print('x' 'y', f'a{1 + 1}b{{}}', f'{\"q\"}')", "xy a2b{} q\n");
}

UTEST(python, builtins) {
    PY_OUT("print(abs(-3), abs(-2.5), min(3, 1, 2), max([4, 9]), round(2.5), round(3.5), round(2.567, 2))", "3 2.5 1 9 2 4 2.57\n");
    PY_OUT("print(int('42'), int(3.9), float('2.5'), float(2), bool(0), bool([1]), len('abc'), len({1: 2}))", "42 3 2.5 2.0 False True 3 1\n");
    PY_OUT("import math\nimport random\nfrom kite import *\nprint(math.floor(2.7), math.ceil(2.1), math.sqrt(16), round(math.sin(0)), round(math.cos(0)), math.pi > 3, round(math.atan2(0, 1)))",
           "2 3 4.0 0 1 True 0\n");
    PY_OUT("import random\nx = random.randint(1, 6)\nprint(1 <= x <= 6, 0 <= random.random() < 1, random.choice([7]))", "True True 7\n");
}

UTEST(python, runtime_errors) {
    PY_ERR("print(1 / 0)", 2, "Division by zero");
    PY_ERR("print(1 // 0)", 2, "Division by zero");
    PY_ERR("print(1.0 % 0)", 2, "Division by zero");
    PY_ERR("print(undefined_name)", 2, "I don't know 'undefined_name'");
    PY_ERR("print([1][5])", 2, "outside the list");
    PY_ERR("print({}['k'])", 2, "not in the dictionary");
    PY_ERR("print(1 + 'a')", 2, "Can't do ADD");
    PY_ERR("print(1 < 'a')", 2, "Can't compare");
    PY_ERR("def f(a):\n    return a\nf()", 2, "needs 1 argument");
    PY_ERR("def f():\n    return f()\nf()", 2, "endless recursion");
    PY_ERR("while True:\n    pass", 2, "taking too long");
    PY_ERR("x = 5\nx()", 2, "not a function");
    PY_ERR("print(len(5))", 2, "has no length");
    PY_ERR("print(-'a')", 2, "negative");
    PY_ERR("for x in 5: pass", 2, "Can't loop");
    PY_ERR("x = 5\nx.y = 1", 2, "Can't set");
    PY_ERR("print([].nope)", 2, "has no 'nope'");
    PY_ERR("e = obj()\nprint(e.missing)", 2, "no 'missing'");
    PY_ERR("print(5 in 5)", 2, "Can't look for");
    PY_ERR("x = 'a'\nx[0] = 'b'", 2, "Can't change items");
    PY_ERR("print(5[0])", 2, "Can't use []");
    PY_ERR("print([1]['a'])", 2, "whole numbers");
    PY_ERR("print('a' * 99999999)", 2, "too long");
    PY_ERR("print(range(1.5))", 2, "whole numbers");
    PY_ERR("print(range(1, 2, 0))", 2, "zero");
    PY_ERR("print(int('x'), 1)", 2, "not a whole number");
    PY_ERR("print(float('x'))", 2, "not a number");
    PY_ERR("print(int([]))", 2, "needs a number");
    PY_ERR("print(min())", 2, "at least one");
    PY_ERR("print(max([1, 'a']))", 2, "needs a number");
    PY_ERR("print(len())", 2, "needs 1 to 1");
    PY_ERR("print([].pop())", 2, "pop()");
    PY_ERR("print([1].remove(2))", 2, "not in the list");
    PY_ERR("print([1].insert('a', 1))", 2, "whole number");
    PY_ERR("print(','.join([1]))", 2, "list of texts");
    PY_ERR("print(','.join(1))", 2, "list of texts");
    PY_ERR("print('a'.split(''))", 2, "empty");
    PY_ERR("print('a'.startswith(1))", 2, "needs a text");
    PY_ERR("import random\nrandom.randint(5, 1)", 2, "randint");
    PY_ERR("import random\nrandom.choice([])", 2, "choice");
    PY_ERR("import math\nmath.sqrt(-1)", 2, "negative");
    PY_ERR("import math\nmath.atan2('a', 1)", 2, "needs a number");
    PY_ERR("print(list(5))", 2, "can't copy");
    PY_ERR("print(list(range(200000)))", 2, "too long");
    PY_ERR("print(abs('x'))", 2, "needs a number");
    PY_ERR("print(round('x'))", 2, "needs a number");
    PY_ERR("print(float([]))", 2, "needs a number");
}

UTEST(python, compile_errors) {
    PY_ERR("x = ", 1, "ends too early");
    PY_ERR("if x\n  y", 1, "':'");
    PY_ERR("print('abc)", 1, "closing quote");
    PY_ERR("x = (1, 2", 1, "never closed");
    PY_ERR("x = 1)", 1, "without its opening");
    PY_ERR("x = 1 $ 2", 1, "character '$'");
    PY_ERR("if True:\nprint(1)", 1, "indented");
    PY_ERR("if True:\n    x = 1\n  y = 2", 1, "indentation");
    PY_ERR("    x = 1", 1, "indented but");
    PY_ERR("class A: pass", 1, "not supported");
    PY_ERR("x = lambda: 1", 1, "lambda");
    PY_ERR("x = [i for i in range(3)]", 1, "comprehensions");
    PY_ERR("x = [1, 2][0:1]", 1, "Slices");
    PY_ERR("print(end='')", 1, "Named arguments");
    PY_ERR("def f(a=1): pass", 1, "Default values");
    PY_ERR("def f():\n    def g(): pass", 1, "inside functions");
    PY_ERR("def f(a, a): pass", 1, "twice");
    PY_ERR("def f() -> int: pass", 1, "Type hints");
    PY_ERR("def (): pass", 1, "function's name");
    PY_ERR("def f(1): pass", 1, "parameter name");
    PY_ERR("break", 1, "inside a loop");
    PY_ERR("return 1", 1, "inside a function");
    PY_ERR("import os", 1, "can be imported");
    PY_ERR("from os import path", 1, "from kite import");
    PY_ERR("else:\n    pass", 1, "without a matching");
    PY_ERR("a = b = 1", 1, "Chained");
    PY_ERR("a, b = 1, 2, 3", 1, "names on the left");
    PY_ERR("1 = 2", 1, "assign to this");
    PY_ERR("f() = 2", 1, "assign to this");
    PY_ERR("x = 1 2", 1, "end of this line");
    PY_ERR("x = if", 1, "can't be used here");
    PY_ERR("for 1 in x: pass", 1, "variable name");
    PY_ERR("x = f'{y:.2f}'", 1, "Formats");
    PY_ERR("x = f'{y'", 1, "matching }");
    PY_ERR("global 1", 1, "name after 'global'");
    PY_ERR("x = {1 2}", 1, "':'");
    PY_ERR("x = a.[1]", 1, "name after '.'");
    PY_ERR("x = :", 1, "didn't expect");
}

UTEST(assembler, programs) {
    char e[200] = "";
    const char *count =
        "; count down from 3\n"
        "        MOV R0, 3\n"
        "loop:   SYS print, R0      ; SYS ignores the result\n"
        "        SUB R0, R0, 1      ; R0 = R0 - 1\n"
        "        JNZ R0, loop\n"
        "        HALT\n";
    ASSERT_EQ(0, run_lang(1, count, e, 100000));
    ASSERT_STREQ("3\n2\n1\n", out);
    ASSERT_EQ(0, run_lang(1, "MOV R0, 1\r\nSYS print, R0\r\n", e, 1000)); /* Windows line ends */
    ASSERT_STREQ("1\n", out);
    const char *misc =
        "  MOV R1, 6\n  MOV R2, 7\n  MUL R3, R1, R2\n  MOV answer, R3\n  MOV R4, answer\n  SYS print, R4, \"is the answer\"\n  CALL R20, abs, -3\n  JEQ R20, 3, absok\n  HALT\nabsok:\n"
        "  PUSH R4\n  POP R5\n  STORE 100, R5\n  LOAD R6, 100\n  JSR double\n  SYS print, R6\n"
        "  JEQ R6, 84, ok\n  SYS print, \"bad\"\nok: JLT 1, 2, ok2\nok2: JGT 2, 1, ok3\nok3: JLE 1, 1, ok4\nok4: JGE 1, 1, ok5\n"
        "ok5: JNE 1, 2, ok6\nok6: FRAME\n  NOT R7, 0\n  NEG R8, 5\n  LEN R9, \"abc\"\n  SYS print, R7, R8, R9\n"
        "  NEWLIST R10, R1, 2\n  GETI R11, R10, 1\n  SETI R10, 0, 9\n  SYS print, R10, R11\n"
        "  MOV R12, 0x10\n  LOADK R13, 2.5\n  ADD R14, R12, R13\n  SYS print, R14\n  CALL R15, max, 1, 2, 3, 4, 5, 6, 7, 8\n  SYS print, R15\n  JZ 0, end\n  JMP end\n  NOP\n"
        "end: HALT\ndouble: ADD R6, R6, R6\n  RTS\n";
    ASSERT_EQ(0, run_lang(1, misc, e, 100000));
    ASSERT_STREQ("42 is the answer\n84\nTrue -5 3\n[9, 7] 7\n18.5\n8\n", out);
}

UTEST(assembler, errors) {
    char e[200];
    ASSERT_EQ(1, run_lang(1, "FLY R0", e, 100));
    ASSERT_TRUE(strstr(e, "don't know the instruction") != NULL);
    ASSERT_EQ(1, run_lang(1, "MOV R0", e, 100));
    ASSERT_EQ(1, run_lang(1, "MOV R99, 1", e, 100));
    ASSERT_EQ(1, run_lang(1, "MOV R11111111111111111111111111111111111111112, 0", e, 100)); /* fuzzer find */
    ASSERT_EQ(1, run_lang(1, "JMP nowhere", e, 100));
    ASSERT_TRUE(strstr(e, "no label") != NULL);
    ASSERT_EQ(1, run_lang(1, "a:\na:", e, 100));
    ASSERT_EQ(1, run_lang(1, "MOV R0, \"abc", e, 100));
    ASSERT_EQ(1, run_lang(1, "MOV R0, $", e, 100));
    ASSERT_EQ(1, run_lang(1, "ADD 1, R0, R0", e, 100));
    ASSERT_EQ(1, run_lang(1, "SYS 5", e, 100));
    ASSERT_EQ(1, run_lang(1, "CALL print, 1", e, 100));
    ASSERT_EQ(1, run_lang(1, "SYS f, 1, 2, 3, 4, 5, 6, 7, 8, 9", e, 100));
    ASSERT_EQ(1, run_lang(1, "CALL R0, f, 1, 2, 3, 4, 5, 6, 7, 8, 9", e, 100));
    ASSERT_TRUE(strstr(e, "Too many operands") != NULL);
    ASSERT_EQ(1, run_lang(1, "JMP 5", e, 100));
    ASSERT_EQ(1, run_lang(1, "NEWLIST R0, 1, 2", e, 100));
    ASSERT_EQ(1, run_lang(1, "HALT R0", e, 100));
    ASSERT_EQ(1, run_lang(1, "MOV R0, -", e, 100));
    ASSERT_EQ(2, run_lang(1, "LOAD R0, 140000", e, 100));
    ASSERT_TRUE(strstr(e, "Memory address") != NULL);
    ASSERT_EQ(2, run_lang(1, "STORE 1, \"x\"", e, 100));
    ASSERT_EQ(2, run_lang(1, "POP R0", e, 100));
    ASSERT_EQ(2, run_lang(1, "RTS", e, 100));
    ASSERT_EQ(2, run_lang(1, "x: PUSH 1\nJMP x", e, 100000));
    ASSERT_EQ(2, run_lang(1, "x: JSR x", e, 100000));
}

UTEST(disassembler, listing) {
    kvm *vm = SDL_malloc(sizeof *vm);
    kvm_init(vm, 1 << 20);
    char e[200];
    int line;
    ASSERT_EQ(0, kite_compile_python(vm, "def f(a):\n    if a: return [a, True, None]\n    return {}\ne = obj()\ne.x = f(2)\nprint(e.x)\nfor i in range(2): pass\nwhile not 1: pass\nx = -len('a')\ny = 1 in [1]",
                                      e, sizeof e, &line));
    char *main_text = kite_disassemble(vm, 0), *f_text = kite_disassemble(vm, 1);
    ASSERT_TRUE(strstr(main_text, "CLOSURE R") != NULL);
    ASSERT_TRUE(strstr(main_text, "SETATTR") != NULL);
    ASSERT_TRUE(strstr(main_text, "; line 5") != NULL);
    ASSERT_TRUE(strstr(f_text, "JZ R1, L") != NULL);
    ASSERT_TRUE(strstr(f_text, "LOADBOOL") != NULL);
    SDL_free(main_text);
    SDL_free(f_text);
    kvm_free(vm);
    kvm_init(vm, 1 << 20);
    ASSERT_EQ(0, kite_assemble(vm, "a: PUSH 1\nPOP R1\nJSR b\nFRAME\nNOP\nLOAD R2, 5\nSTORE 5, R2\nb: RTS\nSYS print, 1", e, sizeof e, &line));
    char *t = kite_disassemble(vm, 0);
    ASSERT_TRUE(strstr(t, "JSR L") != NULL);
    ASSERT_TRUE(strstr(t, "RTS") != NULL);
    SDL_free(t);
    int bad = kvm_add_proto(vm, "bad");
    kvm_emit(vm, bad, K_ABX(OP_LOADK, 0, 999), 1); /* hand-made bad constant index */
    vm->protos[bad].nregs = 4;
    kvm_start_proto(vm, bad);
    ASSERT_EQ(KVM_ERROR, kvm_run(vm, 1000000));
    ASSERT_EQ(-1, kop_from_name("NOPE"));
    ASSERT_EQ(OP_ADD, kop_from_name("add"));
    ASSERT_STREQ("?", kop_name(OP_COUNT));
    kvm_free(vm);
    SDL_free(vm);
}
