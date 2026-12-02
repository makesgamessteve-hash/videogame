local cart = require("kite.cart")

local function boot(lang, src)
  local m = bs.kite_new()
  local ok, err, line = cart.boot(m, { info = { title = "t" }, levels = {}, lang = lang }, src)
  return m, ok, err, line
end

local function run(lang, src, frames)
  local m, ok, err, line = boot(lang, src)
  if not ok then error(lang .. " did not compile: " .. tostring(err) .. " (line " .. tostring(line) .. ")") end
  for _ = 1, frames or 2 do m:frame({}) end
  local st, e, l = m:status()
  if st == "error" then error(lang .. " failed: " .. e .. " (line " .. tostring(l) .. ")") end
  return m
end

-- compile errors: each program must fail with a message containing the pattern
local function errors(lang, cases)
  for _, case in ipairs(cases) do
    local m, ok, err = boot(lang, case[1])
    if ok then
      for _ = 1, 3 do m:frame({}) end
      local st, e = m:status()
      ok, err = st ~= "error", e
    end
    if ok then error("expected an error for:\n" .. case[1]) end
    if not tostring(err):find(case[2], 1, true) then error("wrong error '" .. tostring(err) .. "' for:\n" .. case[1]) end
  end
end

describe("KITE C", function()
  it("has room for big games: hundreds of names, and a clear error past 1024", function()
    local src = { '#include "kite.h"' }
    for i = 1, 600 do src[#src + 1] = "int g" .. i .. " = " .. i .. ";" end
    src[#src + 1] = "int sum = 0;\nvoid update(void) { sum = g1 + g600; }"
    expect(run("c", table.concat(src, "\n")):global("sum")).to_be(601)
    local many = {}
    for i = 1, 1030 do many[#many + 1] = "int h" .. i .. ";" end
    errors("c", { { table.concat(many, "\n"), "Too many names" } })
  end)

  it("keeps struct fields right after hundreds of texts", function()
    local words = {}
    for i = 1, 300 do words[#words + 1] = '"w' .. i .. '"' end
    local m = run("c", '#include "kite.h"\nstruct p { int t; int n; };\n'
      .. "const char *W[] = {" .. table.concat(words, ", ") .. "};\n"
      .. "struct p ps[3];\nint got = 0;\nvoid update(void) { ps[1].t = 7; got = ps[1].t + ps[2].n; }")
    expect(m:global("got")).to_be(7)
    local late = '#include "kite.h"\nconst char *W[] = {' .. table.concat(words, ", ") .. "};\n"
      .. "struct q { int zz; };\nstruct q v;"
    errors("c", { { late, "too many different names" } })
  end)

  it("reads letters of a text like real C", function()
    local m = run("c", [[
#include "kite.h"
const char *rows[] = {"#.g", "ab"};
int found = 0;
int end = -1;
void update(void) {
  for (int y = 0; y < 2; y++) {
    for (int x = 0; x < 3; x++) {
      if (rows[y][x] == 'g') found = x;
    }
  }
  end = rows[1][5];
}
]], 3)
    expect(m:global("found")).to_be(2)
    expect(m:global("end")).to_be(0)            -- past the end reads like C's '\0'
    errors("c", {
      { '#include "kite.h"\nint x = 0;\nvoid update(void) { const char *s = "ab"; x = s[1.5]; }', "Text positions must be whole numbers" },
      { '#include "kite.h"\nint x = 0;\nvoid update(void) { const char *s = "ab"; x = s[x - 1]; }', "outside the text" },
    })
    -- prototypes with ... take extra numbers, like spr(n, x, y, flip, w, h)
    run("c", '#include "kite.h"\nvoid draw(void) { spr(0, 1, 2); spr(0, 1, 2, true, 2, 2); }\n', 3)
    errors("c", {
      { '#include "kite.h"\nvoid f(int a, ...) { }\n', "Only the KITE's own functions can take ..." },
      { '#include "kite.h"\nvoid draw(void) { spr(0, 1, 2, "x"); }\n', "the extra values must be numbers" },
      { '#include "kite.h"\nvoid draw(void) { spr(0, 1); }\n', "needs 3 argument(s)" },
      { '#include "kite.h"\nvoid draw(void) { cls(1, 2); }\n', "takes 1 argument(s)" },
      { '#include "kite.h"\nvoid draw(void) { spr(0, 1, 2, 3, 4, 5, 6, 7, 8); }\n', "at most 8 arguments" },
    })
    local mm = bs.kite_new()
    mm:load("python", "print(_charat(5, 1))")
    mm:frame({})
    expect(mm:status()).to_be("error")
  end)

  it("runs real C", function()
    local m = run("c", [[
#include "kite.h"
#ifndef KITE_H
#error never
#endif
#ifdef NOPE
#ifdef DEEPER
int nope = 1;
#endif
#endif
/* a block
   comment */
#define SIZE (2 + 3 * 2 - 6 / 3)
typedef unsigned long counter_t;
typedef struct point { int x, y; } point;
struct box { point corner; int tags[2]; const char *label; };
enum mood { HAPPY = 3, SAD, MAD = -1 + 2 };
struct box boxes[2] = {{{1, 2}, {3, 4}, "a" "b"}, {{5}}};
int grid[2][3];
float halves[] = {0.5f, 1.5f, 2.5};
const char *empty;
thing *nobody = NULL;
counter_t ticks = 0x10;

int fact(int n) { return n <= 1 ? 1 : n * fact(n - 1); }
float avg(int a[], int n) { float s = 0; for (int i = 0; i < n; i++) { s += a[i]; } return s / n; }
void fill(int g[][3]) { int i = 0; while (1) { if (i >= 3) break; g[1][i] = i * i; i++; } }
bool odd(int n) { return n % 2 != 0; }
int collatz(int n) {
  int steps = 0;
  do { if (odd(n)) { n = 3 * n + 1; } else { n /= 2; } steps++; } while (n != 1);
  return steps;
}
int loop_tricks(void) {
  int total = 0;
  for (int i = 0; i < 10; ++i) { if (i == 2) continue; if (i == 6) break; total += i; }
  for (;;) { total--; break; }
  int k = 5; k -= 2; k *= 3; k %= 4; k += 'A';
  float f = 1; f /= 4; f *= 2; f -= 0.25f; f += 1;
  int j = 10; j--; --j; int old = j++; ++j;
  return total * 1000 + k * 10 + old + (int)(f * 100) + j;
}
int pick(int v) {
  switch (v) { case 1: case 2: return 12; case SAD: return 4; default: return -1; }
}
const char *name_of(struct box *b) { return b->label; }
point origin(void) { point p; p.x = 7; return p; }

int r_fact = 0, r_loops = 0, r_pick = 0, r_size = SIZE, r_grid = 0, r_enum = 0, r_div = 0, r_bool = 0, r_ptr = 0;
float r_avg = 0, r_half = 0;
const char *r_name;

void on_start(void) {
  r_fact = fact(5);
  r_loops = loop_tricks();
  r_pick = pick(2) + pick(SAD) * 100 + pick(9) * 1000;
  int xs[4] = {1, 2, 3, 6};
  r_avg = avg(xs, 4);
  fill(grid);
  r_grid = grid[1][2] + boxes[0].tags[1] * 10 + boxes[1].corner.x * 100 + boxes[0].corner.y;
  r_enum = HAPPY * 100 + SAD * 10 + MAD;
  r_div = -7 / 2 * 10 + -7 % 2;
  r_bool = (odd(3) && !odd(4)) + (odd(2) || 0) * 10 + (nobody == NULL) * 100 + (nobody != NULL) * 1000;
  r_half = halves[2] + (float)r_fact / 2;
  r_name = name_of(&boxes[0]);
  r_ptr = origin().x + ticks + collatz(6) * 100 + -(+3) + (int)2.9f;
}

int r_init = (on_start(), 1);
]])
    expect(m:global("r_fact")).to_be(120)
    expect(m:global("r_loops")).to_be(12000 + 660 + 8 + 125 + 10)
    expect(m:global("r_pick")).to_be(12 + 400 - 1000)
    expect(m:global("r_avg")).to_be(3.0)
    expect(m:global("r_grid")).to_be(4 + 40 + 500 + 2)
    expect(m:global("r_enum")).to_be(300 + 40 + 1)
    expect(m:global("r_div")).to_be(-31)
    expect(m:global("r_bool")).to_be(101)
    expect(m:global("r_half")).to_be(62.5)
    expect(m:global("r_name")).to_be("ab")
    expect(m:global("r_size")).to_be(6)
    expect(m:global("r_ptr")).to_be(7 + 16 + 800 - 3 + 2)
  end)

  it("explains mistakes kindly", function()
    local H = '#include "kite.h"\n'
    errors("c", {
      { "int x = 1", "Expected ';'" },
      { "/* never closed", "comment is never closed" },
      { 'const char *s = "abc;', "closing \"" },
      { "int c = 'ab';", "exactly one letter" },
      { '"\\', "closing" },
      { '#include "kite.h"\n# "x"', "not supported" },
      { "int c = 'a;", "closing '" },
      { "int x = 3 @ 4;", "symbol '@'" },
      { "int x = 12abc;", "strange letters" },
      { "#include <stdio.h>", "Only #include" },
      { "#pragma once", "not supported" },
      { "#define F(x) x", "with ( )" },
      { "#define", "needs a name" },
      { "#ifndef X\nint y;", "#ifndef without #endif" },
      { "#ifdef X\n#ifdef Y\n#endif\nint y;", "#ifndef without #endif" },
      { "#endif", "#endif without" },
      { "static int x;", "'static' is not supported" },
      { "unsigned x = 1; int *p;", "pointers only point to structs" },
      { "int a[];", "needs a size" },
      { "int a[0];", "Array sizes must be 1..4096" },
      { "int a[1][1][1][1];", "at most 3 dimensions" },
      { "int a[n];", "fixed whole number" },
      { "int a[2 / 0];", "Division by zero" },
      { "struct { int x; } s;", "Give the struct a name" },
      { "struct p { int x; }; struct p { int y; };", "defined twice" },
      { "struct p { struct p inner; };", "can't contain itself" },
      { "struct p { int x; int x2 }", "Expected ';'" },
      { "struct q s;", "has no fields yet" },
      { "int f(void) { struct r { int x; } v; }", "outside of functions" },
      { "void v;", "can't be void" },
      { "x = 1;", "Expected a type" },
      { "int f(void) { return y; }", "I don't know 'y'" },
      { "int f(void) { return say; }", "#include \"kite.h\"" },
      { H .. "int f(void) { return say; }", "Call say with ( )" },
      { H .. "int f(void) { say(1); return 0; }", "can't use int as text" },
      { H .. "int f(void) { say(); return 0; }", "needs 1 argument" },
      { H .. "int f(void) { say(\"a\", \"b\"); return 0; }", "takes 1 argument" },
      { "int f(int a) { return 1; } int g(void) { return f(1)(2); }", "Only functions can be called" },
      { "int x; int f(void) { return x[1]; }", "Only arrays" },
      { "int a[2]; int f(void) { return a[1.5]; }", "whole numbers" },
      { "struct p { int x; }; struct p v; int f(void) { return v->x; }", "Use . with a struct" },
      { "struct p { int x; }; struct p v; int f(struct p *q) { return q.x; }", "Use -> with a pointer" },
      { "int v; int f(void) { return v.x; }", "Only structs have fields" },
      { "struct p { int x; }; struct p v; int f(void) { return v.y; }", "has no field 'y'" },
      { "struct p { int x; }; struct p a[2]; int f(void) { return a.x; }", "Pick an element first" },
      { "int f(void) { return 1 & 2; }", "Bit operations" },
      { "int f(void) { return ~1; }", "Bit operations" },
      { "int f(int a) { return *a; }", "Use p->field" },
      { "int f(int a) { return &a; }", "& only works on struct" },
      { "int f(void) { 3++; return 0; }", "++ and -- need a variable" },
      { 'int f(void) { const char *s = "a"; s++; return 0; }', "need a number" },
      { 'int f(void) { return -"a"; }', "needs a number" },
      { 'int f(void) { return "a" == "b"; }', "same(a, b)" },
      { 'int f(void) { return "a" + 1; }', "with texts" },
      { 'struct p { int x; }; struct p v; int f(void) { return v + 1; }', "needs numbers" },
      { 'struct p { int x; }; struct p v; int f(void) { return v < 1; }', "needs numbers" },
      { 'struct p { int x; }; struct p v; int f(void) { return v == 1; }', "Can't compare" },
      { 'struct p { int x; }; struct p v; int f(void) { return v && 1; }', "true/false" },
      { 'struct p { int x; }; struct p v; int f(void) { return 1 || v; }', "true/false" },
      { "float f(void) { return 1.5 % 2; }", "whole numbers" },
      { "float f(void) { float x = 1; x %= 2; return x; }", "whole numbers" },
      { 'int f(void) { int x = 1; x += "a"; return x; }', "needs numbers" },
      { "int f(void) { 1 = 2; return 0; }", "only assign to a variable" },
      { "int a[2]; int b[2]; int f(void) { a = b; return 0; }", "assigned all at once" },
      { "struct p { int x; }; struct p a, b; int f(void) { a = b; return 0; }", "copied all at once" },
      { "int f(void) { return (int *)1; }", "pointers only point" },
      { 'int f(void) { return (int)"a"; }', "Casts only work" },
      { "int f(void) { int x = sizeof(int); return x; }", "sizeof" },
      { "int f(void) { return ; }", "must return a int" },
      { "void f(void) { return 1; }", "can't return a value" },
      { "int f(void) { break; }", "only works inside a loop" },
      { "int f(void) { continue; }", "'continue' only works" },
      { "int f(void) { case 1: return 0; }", "only works inside a switch" },
      { "int f(void) { else return 0; }", "without a matching 'if'" },
      { "int f(void) { goto x; }", "goto" },
      { "int f(int x) { switch (x) { return 1; } }", "must come after a case" },
      { "int f(int x) { switch (x) { case 1: case 1: return 1; } }", "appears twice" },
      { "int f(int x) { switch (x) { default: default: return 1; } }", "Only one default" },
      { "int f(int x) { switch (x) { case 1: return 1;", "never closed" },
      { "int f(void) { if (1) { return 1; }", "never closed" },
      { "int f(void) { for (;;", "never closed" },
      { 'int f(void) { if ("a") return 1; return 0; }', "true/false" },
      { 'int f(void) { for (; "a";) return 1; return 0; }', "true/false" },
      { "int f(void) { void v; return 0; }", "can't be void" },
      { "int f(void) { int a[]; return 0; }", "needs a size" },
      { "int f(void) { int a[] = 5; return 0; }", "needs { values }" },
      { "int f(void) { int a[] = {1, 2; return 0; }", "Expected '}'" },
      { "int a[] = {1, 2", "never closed" },
      { "int a[1] = {1, 2};", "Too many values" },
      { "struct p { int x; }; struct p v = {1, 2};", "Too many values" },
      { "int x = {1};", "for arrays and structs" },
      { "int a[2] = 1;", "start with { ... }" },
      { "void f(void) { } int x = f();", "it is void" },
      { "int f(void) { } int f(void) { }", "defined twice" },
      { "int f(void); float f(void);", "doesn't match" },
      { "int f(int) { return 1; }", "needs a name" },
      { "int f(void v) { return 1; }", "can't be void" },
      { "int f(int a, int b, int c, int d, int e, int f, int g, int h, int i) { return 1; }", "at most 8" },
      { "int x; int x;", "declared twice" },
      { "int f; int f(void) { return 1; }", "already something else" },
      { "enum { A1 = 1 }; int A1;", "declared twice" },
      { "int A2; enum { A2 };", "already something else" },
      { "int f(void) { return 1 ? 2 3; }", "Expected ':'" },
      { "int f(void) { return (1; }", "Expected ')'" },
      { "int f(void) { return; ", "must return" },
      { "int f(void) { return )", "didn't expect ')'" },
      { "int f(void) { return", "ends too early" },
      { "int s = 1 / 0;", "Division by zero" },
      { "int s = 1 % 0;", "Division by zero" },
      { "int a[2]; int z = a[-1];", "outside the list" },
    })
  end)
end)
