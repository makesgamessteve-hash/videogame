-- Sample cartridges for the library: four kinds of game in five languages, plus two assembler demos.
-- Every cart uses a theme sheet from the sprite library, a library song and two generated levels.
local noise = require("lib.noise")
local samples = {}

local GENRES = {
  collector = { en = "Coin Quest", goal = "collect" },
  hunter = { en = "Bug Hunt", goal = "fix" },
  dodge = { en = "Dash & Dodge", goal = "dodge" },
  timer = { en = "Time Trial", goal = "time" },
}
local GENRE_ORDER = { "collector", "hunter", "dodge", "timer" }
local LANGS = { "blocks", "python", "c", "scheme", "haskell" }
local LANG_TITLE = { blocks = "Blocks", python = "Python", c = "C", scheme = "Scheme", haskell = "Haskell" }
local FILE = { blocks = "main.blocks", python = "main.py", c = "main.c", scheme = "main.scm", haskell = "main.hs" }

-- ---- code for each kind of game in each language ----
local CODE = {}

CODE.python = {
  collector = [[
# {TITLE} - collect every coin!
from kite import *

coins = 0


def on_level_start(number):
    global coins
    coins = 0
    say("Find all the coins!")


def on_collect(thing):
    global coins
    if thing.kind == "loot":
        coins += 1
        if coins % 5 == 0:
            say(str(coins) + " coins!")


def enemy_think(e):
    wander(e, e.speed * 0.5)
]],
  hunter = [[
# {TITLE} - fix every monster!
from kite import *

fixed = 0


def on_defeat(thing):
    global fixed
    fixed += 1
    say("Fixed " + str(fixed) + "!")


def enemy_think(e):
    if distance(e, player) < 80:
        chase(e, e.speed)
    else:
        wander(e, e.speed * 0.4)
]],
  dodge = [[
# {TITLE} - you are fast, they are faster!
from kite import *


def on_level_start(number):
    player.speed = 1.6
    player.max_hp = 5
    player.hp = 5
    say("Dodge them all!")


def enemy_think(e):
    chase(e, e.speed * 1.3)
]],
  timer = [[
# {TITLE} - how fast can you reach the exit?
from kite import *

ticks = 0


def on_level_start(number):
    global ticks
    ticks = 0


def update():
    global ticks
    ticks += 1


def draw():
    text("Time " + str(ticks // 60), 160, 2, 7)
]],
}

CODE.c = {
  collector = [[
/* {TITLE} - collect every coin! */
#include "kite.h"

int coins = 0;

void on_level_start(int number) {
    coins = 0;
    say("Find all the coins!");
}

void on_collect(thing *t) {
    if (same(t->kind, "loot")) {
        coins++;
        if (coins % 5 == 0) say("Five more coins!");
    }
}

void enemy_think(thing *e) {
    wander(e, e->speed / 2);
}
]],
  hunter = [[
/* {TITLE} - fix every monster! */
#include "kite.h"

int fixed = 0;

void on_defeat(thing *t) {
    fixed++;
    say(str(fixed));
}

void enemy_think(thing *e) {
    if (distance(e, player) < 80) chase(e, e->speed);
    else wander(e, e->speed * 0.4f);
}
]],
  dodge = [[
/* {TITLE} - you are fast, they are faster! */
#include "kite.h"

void on_level_start(int number) {
    player->speed = 1.6f;
    player->max_hp = 5;
    player->hp = 5;
    say("Dodge them all!");
}

void enemy_think(thing *e) {
    chase(e, e->speed * 1.3f);
}
]],
  timer = [[
/* {TITLE} - how fast can you reach the exit? */
#include "kite.h"

int ticks = 0;

void on_level_start(int number) { ticks = 0; }

void update(void) { ticks++; }

void draw(void) {
    text(str(ticks / 60), 200, 2, 7);
}
]],
}

CODE.scheme = {
  collector = [[
;; {TITLE} - collect every coin!
(define coins 0)

(define (on_level_start number)
  (set! coins 0)
  (say "Find all the coins!"))

(define (on_collect thing)
  (when (equal? (get thing 'kind) "loot")
    (set! coins (+ coins 1))
    (when (= (modulo coins 5) 0)
      (say (string-append (number->string coins) " coins!")))))

(define (enemy_think e)
  (wander e (* (get e 'speed) 0.5)))
]],
  hunter = [[
;; {TITLE} - fix every monster!
(define fixed 0)

(define (on_defeat thing)
  (set! fixed (+ fixed 1))
  (say (string-append "Fixed " (number->string fixed) "!")))

(define (enemy_think e)
  (if (< (distance e player) 80)
      (chase e (get e 'speed))
      (wander e (* (get e 'speed) 0.4))))
]],
  dodge = [[
;; {TITLE} - you are fast, they are faster!
(define (on_level_start number)
  (put! player 'speed 1.6)
  (put! player 'max_hp 5)
  (put! player 'hp 5)
  (say "Dodge them all!"))

(define (enemy_think e)
  (chase e (* (get e 'speed) 1.3)))
]],
  timer = [[
;; {TITLE} - how fast can you reach the exit?
(define ticks 0)

(define (on_level_start number) (set! ticks 0))

(define (update) (set! ticks (+ ticks 1)))

(define (draw)
  (text (string-append "Time " (number->string (quotient ticks 60))) 160 2 7))
]],
}

CODE.haskell = {
  collector = [[
-- {TITLE} - collect every coin!
import Kite

start :: Int -> [Effect]
start _ = [Say "Find all the coins!"]

enemy :: Double -> Move
enemy _ = Wander 0.3

collect :: String -> [Effect]
collect "Gem" = [AddScore 5, Say "A gem!"]
collect _ = []
]],
  hunter = [[
-- {TITLE} - fix every monster!
import Kite

enemy :: Double -> Move
enemy d
  | d < 5 = Chase 1.0
  | otherwise = Wander 0.3

defeat :: String -> [Effect]
defeat name = [AddScore 10, Say (name ++ " is fixed!")]
]],
  dodge = [[
-- {TITLE} - you are fast, they are faster!
import Kite

start :: Int -> [Effect]
start _ = [SetSpeed 1.6, SetHearts 5, Say "Dodge them all!"]

enemy :: Double -> Move
enemy _ = Chase 0.9
]],
  timer = [[
-- {TITLE} - how fast can you reach the exit?
import Kite

data World = World Int

initial :: World
initial = World 0

step :: Input -> World -> World
step _ (World t) = World (t + 1)

view :: World -> [Shape]
view (World t) = [Text ("Time " ++ show (t `div` 60)) 160 2 7]
]],
}

local function B(op, ...) return { op = op, args = { ... } } end
local function stack(x, y, ...) return { x = x, y = y, blocks = { ... } } end

CODE.blocks = {
  collector = function() return { vars = { "coins" }, scripts = {
    stack(8, 8, B("ev_start"), B("var_set", "coins", 0), B("lk_say", "Find all the coins!")),
    stack(8, 80, B("ev_collect"), B("ct_if", B("gm_is", "c")), B("var_change", "coins", 1)),
    stack(8, 160, B("ev_enemy"), B("gm_wander", 0.3)) } } end,
  hunter = function() return { vars = { "fixed" }, scripts = {
    stack(8, 8, B("ev_defeat"), B("var_change", "fixed", 1), B("lk_say", B("op_join", "Fixed: ", B("var_get", "fixed")))),
    stack(8, 90, B("ev_enemy"), { op = "ct_ifelse", args = { B("op_cmp", B("gm_dist"), "<", 5) },
                                   body = { B("gm_chase", 1) }, ["else"] = { B("gm_wander", 0.4) } }) } } end,
  dodge = function() return { vars = {}, scripts = {
    stack(8, 8, B("ev_start"), B("pl_speed", 1.6), B("pl_hearts", 5), B("lk_say", "Dodge them all!")),
    stack(8, 100, B("ev_enemy"), B("gm_chase", 0.9)) } } end,
  timer = function() return { vars = { "ticks" }, scripts = {
    stack(8, 8, B("ev_start"), B("var_set", "ticks", 0)),
    stack(8, 60, B("ev_frame"), B("var_change", "ticks", 1)),
    stack(8, 110, B("ev_draw"), B("lk_text", B("op_join", "Time ", B("op_math", B("var_get", "ticks"), "/", 60)), 160, 2)) } } end,
}

-- the "ct_if" in collector needs a body: fix it up after building
local function fix_collector(p)
  local s = p.scripts[2].blocks
  s[2].body = { table.remove(s, 3) }
  return p
end

-- ---- levels: a border, scattered walls, things; always solvable ----
local function solvable(rows, w, h)
  local sx, sy, ex, ey
  for y = 1, h do for x = 1, w do
    local ch = rows[y]:sub(x, x)
    if ch == "P" then sx, sy = x, y elseif ch == "X" then ex, ey = x, y end
  end end
  local seen, queue = { [sy * 100 + sx] = true }, { { sx, sy } }
  while #queue > 0 do
    local p = table.remove(queue, 1)
    if p[1] == ex and p[2] == ey then return true end
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      local nx, ny = p[1] + d[1], p[2] + d[2]
      local ch = rows[ny] and rows[ny]:sub(nx, nx) or "#"
      if ch ~= "#" and ch ~= "~" and not seen[ny * 100 + nx] then
        seen[ny * 100 + nx] = true
        queue[#queue + 1] = { nx, ny }
      end
    end
  end
  return false
end

function samples.level(seed, boss)
  local w, h = 22, 10
  for attempt = 0, 50 do
    local r = noise.rng(seed + attempt * 977)
    local g = {}
    for y = 1, h do
      g[y] = {}
      for x = 1, w do g[y][x] = (x == 1 or y == 1 or x == w or y == h) and "#" or "." end
    end
    for _ = 1, 6 do -- wall segments
      local x, y, len, horiz = 3 + math.floor(r() * (w - 5)), 3 + math.floor(r() * (h - 5)), 2 + math.floor(r() * 5), r() < 0.6
      for i = 0, len - 1 do
        local xx, yy = horiz and x + i or x, horiz and y or y + i
        if xx < w and yy < h then g[yy][xx] = "#" end
      end
    end
    local wx, wy = 5 + math.floor(r() * 12), 3 + math.floor(r() * 4)
    g[wy][wx], g[wy][wx + 1] = "~", "~"
    local function place(ch)
      for _ = 1, 200 do
        local x, y = 2 + math.floor(r() * (w - 2)), 2 + math.floor(r() * (h - 2))
        if g[y][x] == "." then g[y][x] = ch; return end
      end
    end
    g[2][2] = "P"
    g[h - 1][w - 1] = "X"
    for _ = 1, 7 do place("c") end
    place("d")
    place("u")
    for _ = 1, 2 do place("b") end
    place("g")
    if boss then place("K") end
    local rows = {}
    for y = 1, h do rows[y] = table.concat(g[y]) end
    if solvable(rows, w, h) then return { title = boss and "The Boss Room" or "The Start", floor = ".", rows = rows } end
  end
  error("could not make a solvable level")
end

-- ---- assembler demos ----
samples.asm = {
  starfield = [[
; Starfield: 24 stars fly past, each at its own speed.
; RAM 0..23 hold x, 100..123 hold y, 200..223 hold speed.
        MOV R0, 0
init:   MUL R1, R0, 37         ; spread the stars out
        MOD R1, R1, 240
        STORE R0, R1
        ADD R2, R0, 100
        MUL R1, R0, 53
        MOD R1, R1, 135
        STORE R2, R1
        ADD R2, R0, 200
        MOD R1, R0, 3
        ADD R1, R1, 1
        STORE R2, R1
        ADD R0, R0, 1
        JLT R0, 24, init
frame:  SYS cls, 0
        MOV R0, 0
star:   LOAD R1, R0            ; x
        ADD R2, R0, 100
        LOAD R3, R2            ; y
        ADD R2, R0, 200
        LOAD R4, R2            ; speed
        SUB R1, R1, R4
        JGT R1, 0, keep
        ADD R1, R1, 240
keep:   STORE R0, R1
        SYS pset, R1, R3, 7
        ADD R0, R0, 1
        JLT R0, 24, star
        SYS text, "STARFIELD", 84, 60, 12
        FRAME
        JMP frame
]],
  rainbow = [[
; Rainbow: coloured bars scroll down the screen, one colour per bar.
        MOV R5, 0              ; scroll position
frame:  MOV R0, 0              ; bar number
bar:    MUL R1, R0, 9
        ADD R1, R1, R5
        MOD R1, R1, 135        ; y of this bar
        ADD R2, R0, 8          ; colour
        SYS rectfill, 0, R1, 240, 8, R2
        ADD R0, R0, 1
        JLT R0, 15, bar
        SYS text, "RAINBOW", 92, 62, 0
        ADD R5, R5, 1
        FRAME
        JMP frame
]],
}

-- All sample carts: {id, info, code, levels}. themes: the sprite library's themes.
function samples.carts(themes, seed)
  local out = {}
  local i = 0
  for g, genre in ipairs(GENRE_ORDER) do
    for l, lang in ipairs(LANGS) do
      i = i + 1
      local theme = themes[(i * 3) % #themes + 1]
      local id = theme.name .. "_" .. genre .. "_" .. (lang == "python" and "py" or lang == "haskell" and "hs" or lang == "scheme" and "scm" or lang)
      local title = theme.name:sub(1, 1):upper() .. theme.name:sub(2) .. " " .. GENRES[genre].en .. " (" .. LANG_TITLE[lang] .. ")"
      local code
      if lang == "blocks" then
        local p = CODE.blocks[genre]()
        if genre == "collector" then p = fix_collector(p) end
        code = require("lib.json").encode(p)
      else
        code = CODE[lang][genre]:gsub("{TITLE}", title)
      end
      local levels = { start = samples.level(seed + i * 31, false), boss = samples.level(seed + i * 31 + 7, true) }
      local song = theme.name .. "_" .. ({ "explore", "battle", "boss", "calm" })[g]
      if song == "dungeon_explore" then song = "dungeon_walk" end
      local info = {
        title = title, author = "Sample library", language = lang, code = FILE[lang], sprites = "sprites.png",
        view = "topdown", levels = { "start", "boss" }, music = song,
        tiles = { ["."] = { sprite = 0 }, [","] = { sprite = 1 }, ["#"] = { sprite = 2, solid = true },
                  ["~"] = { sprite = 3, solid = true, water = true }, ["X"] = { sprite = 4, exit = true } },
        things = {
          P = { type = "player", name = "You", sprite = 29, hp = 4, speed = 1.2 },
          b = { type = "enemy", name = "Blob", sprite = 8, anim = "blob", hp = 1, speed = 0.5, power = 1 },
          g = { type = "enemy", name = "Ghost", sprite = 10, anim = "ghost", hp = 2, speed = 0.7, power = 1 },
          K = { type = "boss", name = "Big Beast", sprite = 12, anim = "boss", hp = 10, speed = 0.5, power = 1 },
          c = { type = "loot", name = "Coin", sprite = 24, value = 1 },
          d = { type = "loot", name = "Gem", sprite = 25, value = 5 },
          u = { type = "upgrade", name = "Swift Boots", sprite = 28, stat = "speed", amount = 0.4 },
        },
        anims = { blob = { frames = { 8, 16 }, fps = 4 }, ghost = { frames = { 10, 18 }, fps = 4 }, boss = { frames = { 12, 20 }, fps = 4 } },
      }
      out[#out + 1] = { id = id, theme = theme, info = info, code = code, levels = levels }
    end
  end
  for name, src in pairs(samples.asm) do
    out[#out + 1] = { id = name .. "_asm", info = { title = name:sub(1, 1):upper() .. name:sub(2) .. " (Assembler)",
                      author = "Sample library", language = "asm", code = "main.asm" }, code = src }
  end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end

return samples
