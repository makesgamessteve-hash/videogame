-- A bot for Shardbound. It plays through the buttons like a person: it shops for better gear, rests
-- at inns, grinds in the fields near a town until the party is strong enough, then walks to the next
-- dungeon and its guardian. In battle it heals when someone is hurt, aims the mage's spells at
-- weaknesses and lets the warrior hit the weakest monster.
local bot = {}

-- levels the party trains to before each guardian (Mossback, Tidecaller, Cinder Wyrm, Hollow King)
bot.LEVELS = { 5, 10, 14, 17 }
-- where to train: two tiles on the world map, walked back and forth, and the town to rest in
local GRIND = { { 4, 12, 4, 13, 1 }, { 22, 18, 23, 18, 2 }, { 33, 5, 34, 5, 2 }, { 33, 5, 34, 5, 2 } }

local WALK = {}
for ch in (".,fs=_*"):gmatch(".") do WALK[ch] = true end
local DIRS = { { -1, 0, 1 }, { 1, 0, 2 }, { 0, -1, 3 }, { 0, 1, 4 } }

function bot.new()
  return { t = 0, maps = {}, battles = 0, bosses = 0, visit = nil, deaths = 0, inns = 0, log = {} }
end

function bot.done(_, m) return m:global("state") == 6 end

local function g(m, name) return m:global(name) end

local function tile(st, m, map, x, y, shards, bosses)
  local rows = st.maps[map]
  if not rows then
    rows = g(m, "MAP" .. map)
    st.maps[map] = rows
  end
  local row = rows[y + 1]
  if not row or x < 0 or x >= #row then return "#" end
  local t = row:sub(x + 1, x + 1)
  if t == "R" and shards >= 1 then return "," end
  if t == "Q" and shards >= 2 then return "," end
  if t == "X" and bosses[map - 2] == 1 then return "_" end
  return t
end

-- first step (pad index) towards the nearest tile for which goal(t, x, y) holds, or nil
local function route(st, m, goal)
  local map, px, py = g(m, "map"), g(m, "px"), g(m, "py")
  local shards, bosses = g(m, "shards"), g(m, "boss_done")
  local blocked = {}
  for _, n in ipairs(g(m, "NPC")) do
    if n[1] == map then blocked[n[2] .. "," .. n[3]] = true end
  end
  local seen, queue, head = { [px .. "," .. py] = true }, { { px, py, nil } }, 1
  while head <= #queue do
    local x, y, first = queue[head][1], queue[head][2], queue[head][3]
    head = head + 1
    for _, d in ipairs(DIRS) do
      local nx, ny = x + d[1], y + d[2]
      local key = nx .. "," .. ny
      if not seen[key] then
        seen[key] = true
        local t = tile(st, m, map, nx, ny, shards, bosses)
        if goal(t, nx, ny) then return first or d[3], first == nil end
        if WALK[t] and not blocked[key] then queue[#queue + 1] = { nx, ny, first or d[3] } end
      end
    end
  end
  return nil
end

local function stat(m, party, i, s)
  local base, grow = g(m, "CL_BASE")[i][s], g(m, "CL_GROW")[i][s]
  local v = base + (party[i].lvl - 1) * grow // 10
  if s == 1 then return v end
  return v
end

local function maxhp(m, party, i) return stat(m, party, i, 1) end

-- what the party needs: hurt members, the fallen, poison
local function condition(m)
  local party, worst, down, poisoned, total, top = g(m, "party"), 1, 0, false, 0, 0
  for i = 1, 3 do
    local mh = maxhp(m, party, i)
    total, top = total + party[i].hp, top + mh
    if party[i].hp <= 0 then down = down + 1 else worst = math.min(worst, party[i].hp / mh) end
    if party[i].st == 1 then poisoned = true end
  end
  return party, worst, down, poisoned, total / top
end

local function level(party)
  local l = 99
  for i = 1, 3 do l = math.min(l, party[i].lvl) end
  return l
end

local function bosses_done(m)
  local n = 0
  for _, b in ipairs(g(m, "boss_done")) do n = n + b end
  return n
end

-- press a button only every other frame, so the game sees each press
local function tap(st, pad, i) if st.t % 2 == 0 then pad[i] = true end end

-- move a menu cursor to want and choose it
local function pick(st, pad, cur, want, n)
  if cur == want then tap(st, pad, 5) return end
  local down = (want - cur) % n
  tap(st, pad, down <= n / 2 and 4 or 3)
end

-- ---------------------------------------------------------------- battle
local function foe_list(m)
  local foes, out = g(m, "foes"), {}
  for i = 1, g(m, "nfoe") do if foes[i].hp > 0 then out[#out + 1] = i - 1 end end
  return foes, out
end

local function decide_battle(m)
  local actor = g(m, "actor")
  local party, worst, down = condition(m)
  local SK, EN, inv = g(m, "SK"), g(m, "EN"), g(m, "inv")
  local me = party[actor + 1]
  local foes, alive = foe_list(m)
  local boss = g(m, "boss") >= 0
  local function can(s) return SK[s + 1][1] == actor and me.lvl >= SK[s + 1][2] and me.mp >= SK[s + 1][3] end
  local weakest, whp = alive[1], math.huge
  for _, i in ipairs(alive) do if foes[i + 1].hp < whp then weakest, whp = i, foes[i + 1].hp end end
  -- someone fell
  if down > 0 then
    for i = 1, 3 do
      if party[i].hp <= 0 then
        if actor == 2 and can(13) then return 1, 13, i - 1 end
        if inv[5] > 0 and (actor == 2 or worst > 0.4) then return 2, 4, i - 1 end
      end
    end
  end
  -- heal the most hurt
  local low, lowv = nil, 1
  for i = 1, 3 do
    local f = party[i].hp / maxhp(m, party, i)
    if party[i].hp > 0 and f < lowv then low, lowv = i - 1, f end
  end
  if actor == 2 then
    local hurt = 0
    for i = 1, 3 do if party[i].hp > 0 and party[i].hp / maxhp(m, party, i) < 0.6 then hurt = hurt + 1 end end
    if hurt >= 2 and can(12) then return 1, 12, nil end
    if lowv < 0.55 and can(10) then return 1, 10, low end
    if lowv < 0.45 and inv[4] > 0 then return 2, 3, low end
    if lowv < 0.45 and inv[1] > 0 then return 2, 0, low end
    for i = 1, 3 do if party[i].st == 2 and party[i].hp > 0 and can(11) then return 1, 11, i - 1 end end
    if boss and party[2].mp < 8 and inv[2] > 0 and party[2].hp > 0 then return 2, 1, 1 end
    if me.mp < 6 and inv[2] > 0 and boss then return 2, 1, 2 end
    for _, i in ipairs(alive) do if EN[foes[i + 1].kind + 1][8] == 4 and can(14) then return 1, 14, i end end
    return 0, nil, weakest
  end
  if lowv < 0.3 and (party[3].hp <= 0 or party[3].st == 2) then
    if inv[4] > 0 then return 2, 3, low end
    if inv[1] > 0 then return 2, 0, low end
  end
  if actor == 1 then
    -- spells by element: single, all
    local SPELL = { { 3, 7 }, { 4, 8 }, { 5, 9 } }
    local best, bestn = nil, 0
    for el = 1, 3 do
      local n = 0
      for _, i in ipairs(alive) do if EN[foes[i + 1].kind + 1][8] == el then n = n + 1 end end
      if n > bestn then best, bestn = el, n end
    end
    if best then
      local one, all = SPELL[best][1], SPELL[best][2]
      if bestn >= 2 and can(all) then return 1, all, nil end
      for _, i in ipairs(alive) do
        if EN[foes[i + 1].kind + 1][8] == best and can(one) then return 1, one, i end
      end
    end
    if #alive >= 3 then
      for el = 1, 3 do
        local all = SPELL[el][2]
        local resisted = false
        for _, i in ipairs(alive) do if EN[foes[i + 1].kind + 1][9] == el then resisted = true end end
        if can(all) and not resisted then return 1, all, nil end
      end
    end
    if boss then
      for el = 3, 1, -1 do
        local one = SPELL[el][1]
        if can(one) and EN[foes[alive[1] + 1].kind + 1][9] ~= el then return 1, one, alive[1] end
      end
    end
    if boss and me.mp < 4 and inv[2] > 0 then return 2, 1, 1 end
    return 0, nil, weakest
  end
  -- the warrior
  if #alive >= 3 and can(1) then return 1, 1, nil end
  if boss and can(2) then return 1, 2, alive[1] end
  if boss and can(0) then return 1, 0, alive[1] end
  return 0, nil, weakest
end

local function battle(m, st, pad)
  local bs_ = g(m, "bstate")
  if bs_ == 2 then -- choosing a command
    local cmd, choice, target = decide_battle(m)
    st.plan = { cmd = cmd, choice = choice, target = target }
    pick(st, pad, g(m, "cmd_cur"), cmd, 5)
  elseif bs_ == 3 then
    local p = st.plan
    local vals, cur = g(m, "mn_val"), g(m, "mn_cur")
    local want
    for i = 1, g(m, "mn_n") do if vals[i] == p.choice then want = i - 1 end end
    if not want then tap(st, pad, 6) return end
    pick(st, pad, cur, want, g(m, "mn_n"))
  elseif bs_ == 4 then
    local p = st.plan
    local target = p and p.target or 0
    local side, cur = g(m, "tg_side"), g(m, "tg_cur")
    if side == 0 and p then
      local foes = g(m, "foes")
      if not foes[target + 1] or foes[target + 1].hp <= 0 then target = cur end
    end
    if cur == target then tap(st, pad, 5) else tap(st, pad, (target > cur) and 4 or 3) end
  else
    tap(st, pad, 5)
  end
end

-- ---------------------------------------------------------------- menus outside battle
local function field_need(m)
  local party, worst, down, poisoned = condition(m)
  local inv, SK = g(m, "inv"), g(m, "SK")
  local healer = party[3]
  local function can(s) return healer.hp > 0 and healer.st ~= 2 and healer.lvl >= SK[s + 1][2] and healer.mp >= SK[s + 1][3] end
  for i = 1, 3 do
    if party[i].hp <= 0 then
      if can(13) then return 13, i - 1 end
      if inv[5] > 0 then return 104, i - 1 end
    end
  end
  for i = 1, 3 do
    if party[i].st == 1 and party[i].hp > 0 then
      if can(11) then return 11, i - 1 end
      if inv[3] > 0 then return 102, i - 1 end
    end
  end
  local hurt, low, lowv = 0, nil, 1
  for i = 1, 3 do
    local f = party[i].hp / maxhp(m, party, i)
    if party[i].hp > 0 and f < 0.7 then hurt = hurt + 1 end
    if party[i].hp > 0 and f < lowv then low, lowv = i - 1, f end
  end
  if hurt >= 2 and can(12) then return 12, 0 end
  if lowv < 0.7 and can(10) then return 10, low end
  if lowv < 0.4 and inv[1] > 0 then return 100, low end
  return nil
end

local function field_menu(m, st, pad)
  local kind = g(m, "mn_kind")
  local want, who = field_need(m)
  if kind == 5 then
    local cur = g(m, "pick_cur")
    if who == nil then tap(st, pad, 6) return end
    if cur == who then tap(st, pad, 5) else tap(st, pad, 4) end
    return
  end
  if not want then tap(st, pad, 6) return end
  local vals = g(m, "mn_val")
  for i = 1, g(m, "mn_n") do
    if vals[i] == want then pick(st, pad, g(m, "mn_cur"), i - 1, g(m, "mn_n")) return end
  end
  tap(st, pad, 6)
end

local function shop(m, st, pad)
  local kind, vals, dims, nums = g(m, "mn_kind"), g(m, "mn_val"), g(m, "mn_dim"), g(m, "mn_num")
  local n, party, inv, gold = g(m, "mn_n"), g(m, "party"), g(m, "inv"), g(m, "gold")
  local want, score = nil, 0
  for i = 1, n do
    local v, s = vals[i], 0
    if not dims[i] then
      if kind == 2 then
        if v >= 100 then
          if party[1].arm < v - 100 then s = 25 * (v - 100) end
        else
          local who, tier = v // 10, v % 10
          if party[who + 1].wpn < tier then s = (who == 0 and 30 or who == 1 and 24 or 20) * tier end
        end
      else
        local goal = ({ 8, 4, 2, 5, 2 })[v + 1]
        if v == 1 and gold < 150 then goal = 2 end
        if v == 3 and gold < 200 then goal = 0 end
        if inv[v + 1] < goal then s = 10 - v end
      end
    end
    if s > score then want, score = i - 1, s end
  end
  if not want then
    if kind == 2 then st.arms = true else st.items = true end
    tap(st, pad, 6)
    return
  end
  pick(st, pad, g(m, "mn_cur"), want, n)
end

-- ---------------------------------------------------------------- walking
local function head_to(st, m, pad, goal, bumping)
  local dir, adjacent = route(st, m, goal)
  if not dir then return false end
  if adjacent and bumping then tap(st, pad, dir) else pad[dir] = true end
  pad[6] = not adjacent -- run
  return true
end

local function is(ch) return function(t) return t == ch end end

local function walk(m, st, pad)
  if g(m, "mv") > 0 then pad[6] = true return end
  local map = g(m, "map")
  local p = bosses_done(m)
  local party, worst, down, poisoned, frac = condition(m)
  local lvl = level(party)
  local need = bot.LEVELS[p + 1]
  local spot = GRIND[p + 1]
  if st.visit ~= map then
    st.visit, st.arms, st.items, st.rested = map, false, false, false
  end
  -- heal on the road
  if field_need(m) and (map ~= 1 and map ~= 2) then
    if st.t % 2 == 0 then pad[9] = true end
    return
  end
  if map == 1 or map == 2 then
    if st.going_home and lvl >= need then st.ready = p end
    st.going_home = false
    if not st.rested then
      if g(m, "gold") < (map == 1 and 20 or 40) then st.rested = true
      else return head_to(st, m, pad, is("I"), true) end
    end
    if not st.arms then return head_to(st, m, pad, is("W"), true) end
    if not st.items then return head_to(st, m, pad, is("P"), true) end
    st.town_frame = st.t
    return head_to(st, m, pad, is("<"))
  end
  local town = spot[5]
  local inv = g(m, "inv")
  local weak = down > 0 or frac < 0.4 or (party[3].mp < 4 and frac < 0.6 and inv[1] == 0)
  if weak then
    st.going_home = true
  end
  -- before a guardian: rest (and save) in town first
  if lvl >= need and st.ready ~= p then st.going_home = true end
  if st.going_home then
    if map ~= 0 then return head_to(st, m, pad, is("<")) end
    if head_to(st, m, pad, is(tostring(town))) then return end
  end
  if lvl < need then
    if map ~= 0 then return head_to(st, m, pad, is("<")) end
    -- shop when the gold for a new weapon is there
    local px, py = g(m, "px"), g(m, "py")
    st.leg = st.leg or 1
    local tx, ty = spot[1], spot[2]
    if st.leg == 2 then tx, ty = spot[3], spot[4] end
    if px == tx and py == ty then st.leg = 3 - st.leg return end
    if g(m, "gold") >= (st.next_buy or 1e9) and st.t - (st.town_frame or 0) > 3000 then
      return head_to(st, m, pad, is(tostring(town)))
    end
    return head_to(st, m, pad, function(_, x, y) return x == tx and y == ty end)
  end
  -- strong enough: on to the guardian
  local dungeon = 3 + p
  if map == dungeon then return head_to(st, m, pad, is("X"), true) end
  if map ~= 0 then return head_to(st, m, pad, is("<")) end
  return head_to(st, m, pad, is(("ABCK"):sub(p + 1, p + 1)))
end

-- the cheapest upgrade still missing in the shop of this part of the world
local function next_buy(m)
  local p, party, WPN, ARM = bosses_done(m), g(m, "party"), g(m, "WPN"), g(m, "ARM")
  local lo, hi = 1, 1
  if p >= 1 then lo, hi = 2, 3 end
  local best = 1e9
  for t = lo, hi do
    for i = 1, 3 do
      if party[i].wpn < t then best = math.min(best, WPN[i][t + 1][3]) end
    end
    if party[1].arm < t then best = math.min(best, ARM[t + 1][2]) end
  end
  return best
end

function bot.buttons(st, m)
  st.t = st.t + 1
  local pad = { false, false, false, false, false, false, false, false, false }
  local state = g(m, "state")
  if state ~= st.last_state then
    if state == 4 then st.battles = st.battles + 1 end
    if state == 5 then st.deaths = st.deaths + 1 end
    st.last_state = state
  end
  if state == 0 then
    if g(m, "mn_cur") ~= 0 then tap(st, pad, 3) else tap(st, pad, 5) end
  elseif state == 1 then
    st.next_buy = next_buy(m)
    walk(m, st, pad)
  elseif state == 3 then
    local kind = g(m, "mn_kind")
    if kind == 1 then
      st.rested = true
      st.inns = st.inns + 1
      local dim = g(m, "mn_dim")
      if g(m, "mn_cur") == 0 and not dim[1] then tap(st, pad, 5) else tap(st, pad, 6) end
    elseif kind == 2 or kind == 3 then
      shop(m, st, pad)
    else
      field_menu(m, st, pad)
    end
  elseif state == 4 then
    battle(m, st, pad)
  else
    tap(st, pad, 5)
  end
  return pad
end

return bot
