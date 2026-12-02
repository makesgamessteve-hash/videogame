#!/usr/bin/env python3
"""Turn a small KITE Python program into a KITE Blocks program (main.blocks), for building big
Blocks carts by hand-writing them as text first. Usage: py2blocks.py SOURCE.py [MORE.py ...] OUT.blocks
(several sources are joined in order, e.g. a hand-written game and a generated script table).

The source uses only what the blocks palette has: functions without parameters (all variables are
global), numbers, lists in variables, if/elif/else, for i in range(a, b), while, return, and the
KITE calls listed in STMT and EXPR below. `start`, `update` and `draw` become the event hats
"when the game starts", "every frame" and "when drawing"; every other function becomes "define"."""
import ast, json, sys

HATS = {"start": "ev_init", "update": "ev_frame", "draw": "ev_draw"}
OPS = {ast.Add: "+", ast.Sub: "-", ast.Mult: "*", ast.Div: "/", ast.FloorDiv: "//", ast.Mod: "%"}
STMT = {"cls": "lk_cls", "rectfill": "lk_box", "rect": "lk_frame", "spr": "lk_spr", "text": "lk_write",
        "circfill": "lk_circle", "save": "var_save", "music": "snd_music"}
EXPR = {"mouse_x": "in_mouse_x", "mouse_y": "in_mouse_y", "len": "ls_len", "randint": "op_random",
        "load": "var_load", "tr": "lk_tr", "btn": "gm_held", "btnp": "in_pressed"}


class Conv:
    def __init__(self, funcs):
        self.funcs, self.vars = funcs, []

    def var(self, name):
        if name not in self.vars:
            self.vars.append(name)
        return name

    def fail(self, node, msg):
        raise SystemExit(f"line {node.lineno}: {msg}")

    def B(self, op, *args, body=None, other=None):
        b = {"op": op, "args": list(args)}
        if body is not None:
            b["body"] = body
        if other is not None:
            b["else"] = other
        return b

    def is_text(self, e):
        return (isinstance(e, ast.Constant) and isinstance(e.value, str)) or \
            (isinstance(e, ast.Call) and isinstance(e.func, ast.Name) and e.func.id in ("str", "tr"))

    def expr(self, e):
        if isinstance(e, ast.Constant):
            if isinstance(e.value, bool):
                return 1 if e.value else 0
            return e.value
        if isinstance(e, ast.UnaryOp) and isinstance(e.op, ast.USub):
            if isinstance(e.operand, ast.Constant):
                return -e.operand.value
            return self.B("op_math", 0, "-", self.expr(e.operand))
        if isinstance(e, ast.UnaryOp) and isinstance(e.op, ast.Not):
            return self.B("op_not", self.expr(e.operand))
        if isinstance(e, ast.Name):
            if e.id in ("A", "B", "C", "D", "LEFT", "RIGHT", "UP", "DOWN", "START"):
                return e.id
            return self.B("var_get", self.var(e.id))
        if isinstance(e, ast.BinOp):
            if isinstance(e.op, ast.Add) and (self.is_text(e.left) or self.is_text(e.right)):
                return self.B("op_join", self.expr(e.left), self.expr(e.right))
            return self.B("op_math", self.expr(e.left), OPS[type(e.op)], self.expr(e.right))
        if isinstance(e, ast.BoolOp):
            op = "op_and" if isinstance(e.op, ast.And) else "op_or"
            out = self.expr(e.values[0])
            for v in e.values[1:]:
                out = self.B(op, out, self.expr(v))
            return out
        if isinstance(e, ast.Compare):
            if len(e.ops) != 1:
                self.fail(e, "one comparison at a time")
            a, b, op = self.val(e.left), self.val(e.comparators[0]), type(e.ops[0])
            if op is ast.Lt: return self.B("op_cmp", a, "<", b)
            if op is ast.Gt: return self.B("op_cmp", a, ">", b)
            if op is ast.Eq: return self.B("op_cmp", a, "=", b)
            if op is ast.NotEq: return self.B("op_not", self.B("op_cmp", a, "=", b))
            if op is ast.LtE: return self.B("op_not", self.B("op_cmp", a, ">", b))
            if op is ast.GtE: return self.B("op_not", self.B("op_cmp", a, "<", b))
            self.fail(e, "unknown comparison")
        if isinstance(e, ast.Subscript):
            return self.B("ls_item", self.var(e.value.id), self.expr(e.slice))
        if isinstance(e, ast.List):
            if e.elts:
                self.fail(e, "lists start empty")
            return self.B("ls_new")
        if isinstance(e, ast.Call) and isinstance(e.func, ast.Name):
            f, args = e.func.id, [self.expr(a) for a in e.args]
            if f in self.funcs:
                return self.B("fn_value", f)
            if f == "str":
                return args[0]
            if f == "len" and not isinstance(e.args[0], ast.Name):
                return self.B("op_len", args[0])
            if f == "mouse_btnp":
                return self.B("in_click")
            if f == "mouse_btn":
                return self.B("in_mouse_down")
            if f in EXPR:
                return self.B(EXPR[f], *args)
        self.fail(e, "no block for " + ast.dump(e)[:60])

    def val(self, e):
        # a value for a number slot: words become a "text" block there
        v = self.expr(e)
        return self.B("op_text", v) if isinstance(v, str) else v

    def body(self, stmts):
        out = []
        for s in stmts:
            out.extend(self.stmt(s))
        return out

    def stmt(self, s):
        if isinstance(s, (ast.Global, ast.Pass)):
            return []
        if isinstance(s, ast.Assign):
            t = s.targets[0]
            if isinstance(t, ast.Subscript):
                return [self.B("ls_set", self.var(t.value.id), self.expr(t.slice), self.val(s.value))]
            return [self.B("var_set", self.var(t.id), self.val(s.value))]
        if isinstance(s, ast.AugAssign):
            t = s.target
            if isinstance(t, ast.Name) and isinstance(s.op, ast.Add):
                return [self.B("var_change", self.var(t.id), self.expr(s.value))]
            return self.stmt(ast.Assign(targets=[t], value=ast.BinOp(left=t, op=s.op, right=s.value), lineno=s.lineno))
        if isinstance(s, ast.Expr) and isinstance(s.value, ast.Call):
            c = s.value
            if isinstance(c.func, ast.Attribute) and c.func.attr == "append":
                return [self.B("ls_add", self.var(c.func.value.id), self.val(c.args[0]))]
            f, args = c.func.id, [self.expr(a) for a in c.args]
            if f in self.funcs:
                return [self.B("fn_call", f)]
            if f == "sfx":
                return [self.B("snd_note", args[0], args[1])]
            if f in STMT:
                return [self.B(STMT[f], *args)]
            self.fail(s, "no block for " + f)
        if isinstance(s, ast.If):
            yes, no = self.body(s.body), self.body(s.orelse)
            if s.orelse:
                return [self.B("ct_ifelse", self.expr(s.test), body=yes, other=no)]
            return [self.B("ct_if", self.expr(s.test), body=yes)]
        if isinstance(s, ast.While):
            return [self.B("ct_while", self.expr(s.test), body=self.body(s.body))]
        if isinstance(s, ast.For):
            r = s.iter.args
            lo, hi = (r[0], r[1]) if len(r) == 2 else (ast.Constant(0), r[0])
            if isinstance(hi, ast.BinOp) and isinstance(hi.op, ast.Add) and isinstance(hi.right, ast.Constant) and hi.right.value == 1:
                to = self.expr(hi.left)
            elif isinstance(hi, ast.Constant):
                to = hi.value - 1
            else:
                to = self.B("op_math", self.expr(hi), "-", 1)
            return [self.B("ct_for", self.var(s.target.id), self.expr(lo), to, body=self.body(s.body))]
        if isinstance(s, ast.Return):
            return [self.B("fn_return", self.expr(s.value) if s.value else 0)]
        self.fail(s, "no block for " + type(s).__name__)


def height(blocks):
    n = 0
    for b in blocks:
        n += 1 + (height(b.get("body", [])) + 1 if "body" in b else 0) + (height(b["else"]) + 1 if "else" in b else 0)
    return n


def convert(src):
    tree = ast.parse(src)
    funcs = [f.name for f in tree.body if isinstance(f, ast.FunctionDef) and f.name not in HATS]
    conv, scripts, y = Conv(funcs), [], 8
    for f in tree.body:
        if isinstance(f, (ast.Import, ast.ImportFrom)) or (isinstance(f, ast.Expr) and isinstance(f.value, ast.Constant)):
            continue
        if not isinstance(f, ast.FunctionDef) or f.args.args:
            conv.fail(f, "only functions without parameters at the top")
        hat = {"op": HATS[f.name], "args": []} if f.name in HATS else {"op": "fn_def", "args": [f.name]}
        blocks = [hat] + conv.body(f.body)
        scripts.append({"x": 8, "y": y, "blocks": blocks})
        y += height(blocks) * 16 + 40
    return {"version": 1, "vars": conv.vars, "scripts": scripts}


if __name__ == "__main__":
    prog = convert("\n".join(open(src, encoding="utf-8").read() for src in sys.argv[1:-1]))
    with open(sys.argv[-1], "w", encoding="utf-8") as f:
        json.dump(prog, f, ensure_ascii=False, separators=(",", ":"))
    print(f"{sys.argv[-1]}: {len(prog['scripts'])} scripts, {len(prog['vars'])} variables")
