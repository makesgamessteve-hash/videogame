# Gem Cascade (KITE Blocks) - the text the cart's blocks were first written as.
# data/core/carts/gem_cascade/main.blocks is made from this file with
#   python3 tools/py2blocks.py tools/blocks_src/gem_cascade.py data/core/carts/gem_cascade/main.blocks
# Every variable is global and functions take no parameters, just like blocks.
# Cells: board[y * 8 + x]. Gems 0-5, 6 colour bomb, 7 relic, -1 empty.
# spec: 1 clears its row, 2 clears its column. States: 0 title, 1 map, 2 play, 3 swap, 4 swap back,
# 5 clearing, 6 falling, 7 level won, 8 level lost, 9 all levels done.


def start():
    global state, tick, board, spec, stone, off, mark, used, born_i, born_v, born_s, stars, cx, cy, sel, mcur
    global lv_goal, lv_target, lv_moves, lv_cols, lv_stone, pxl, pyl, pvx, pvy, pcl, ptl, pnext, shake, msg, msg_t
    global pop_v, pop_x, pop_y, pop_t, chain, score, moves, level, i, title_t
    state = 0
    tick = 0
    BX = 96
    BY = 40
    # sparkle colour of each gem
    gem_col = []
    gem_col.append(8)
    gem_col.append(9)
    gem_col.append(10)
    gem_col.append(11)
    gem_col.append(12)
    gem_col.append(14)
    gem_col.append(7)
    title_t = 0
    board = []
    spec = []
    stone = []
    off = []
    mark = []
    used = []
    for i in range(64):
        board.append(-1)
        spec.append(0)
        stone.append(0)
        off.append(0)
        mark.append(0)
        used.append(0)
    pxl = []
    pyl = []
    pvx = []
    pvy = []
    pcl = []
    ptl = []
    for i in range(48):
        pxl.append(0)
        pyl.append(0)
        pvx.append(0)
        pvy.append(0)
        pcl.append(0)
        ptl.append(0)
    pnext = 0
    born_i = []
    born_v = []
    born_s = []
    stars = load("stars", [])
    while len(stars) < 20:
        stars.append(0)
    cx = 3
    cy = 3
    sel = -1
    mcur = 0
    shake = 0
    msg = tr("reshuffle")
    msg_t = 0
    pop_v = 0
    pop_x = 0
    pop_y = 0
    pop_t = 0
    chain = 1
    score = 0
    moves = 0
    level = 0
    # the levels: goal (0 points, 1 stones, 2 relics), target, moves, colours, stone pattern
    lv_goal = []
    lv_target = []
    lv_moves = []
    lv_cols = []
    lv_stone = []
    for i in range(20):
        lv_goal.append(i % 3)
        lv_cols.append(5)
        lv_stone.append(0)
        lv_target.append(0)
        lv_moves.append(20)
    # points levels
    lv_target[0] = 800
    lv_moves[0] = 15
    lv_target[3] = 1800
    lv_target[6] = 2600
    lv_target[9] = 3200
    lv_target[12] = 3800
    lv_target[15] = 4400
    lv_target[18] = 5200
    lv_moves[18] = 22
    # stone levels and their patterns
    lv_stone[1] = 1
    lv_stone[4] = 2
    lv_stone[7] = 3
    lv_stone[10] = 4
    lv_stone[13] = 5
    lv_stone[16] = 6
    lv_stone[19] = 7
    lv_moves[1] = 18
    lv_moves[4] = 22
    lv_moves[7] = 20
    lv_moves[10] = 22
    lv_moves[13] = 24
    lv_moves[16] = 26
    lv_moves[19] = 30
    # relic levels: how many relics must reach the bottom
    lv_target[2] = 2
    lv_target[5] = 3
    lv_target[8] = 3
    lv_target[11] = 4
    lv_target[14] = 4
    lv_target[17] = 5
    lv_moves[2] = 20
    lv_moves[5] = 24
    lv_moves[8] = 26
    lv_moves[11] = 30
    lv_moves[14] = 30
    lv_moves[17] = 34
    # six colours (fewer matches) on the later points levels and the last stone levels
    for i in range(6, 20):
        if lv_goal[i] == 0 or i > 12 and lv_goal[i] == 1:
            lv_cols[i] = 6


# ---------------------------------------------------------------- the board

def match_at():
    # is the gem at cell q part of a row or column of three?
    global ma_v, ma_x, ma_y, ma_n, ma_k
    ma_v = board[q]
    if ma_v < 0 or ma_v > 5:
        return 0
    ma_x = q % 8
    ma_y = q // 8
    ma_n = 1
    ma_k = ma_x - 1
    while ma_k >= 0 and board[ma_y * 8 + ma_k] == ma_v:
        ma_n += 1
        ma_k += -1
    ma_k = ma_x + 1
    while ma_k < 8 and board[ma_y * 8 + ma_k] == ma_v:
        ma_n += 1
        ma_k += 1
    if ma_n >= 3:
        return 1
    ma_n = 1
    ma_k = ma_y - 1
    while ma_k >= 0 and board[ma_k * 8 + ma_x] == ma_v:
        ma_n += 1
        ma_k += -1
    ma_k = ma_y + 1
    while ma_k < 8 and board[ma_k * 8 + ma_x] == ma_v:
        ma_n += 1
        ma_k += 1
    if ma_n >= 3:
        return 1
    return 0


def swap_cells():
    global sw_t
    sw_t = board[sa]
    board[sa] = board[sb]
    board[sb] = sw_t
    sw_t = spec[sa]
    spec[sa] = spec[sb]
    spec[sb] = sw_t


def has_move():
    # is there any swap that makes a match? (remembers it in sa, sb for the hint)
    global hm_i, sa, sb, q
    for hm_i in range(64):
        if board[hm_i] == 6:
            return 1
    for hm_i in range(64):
        if board[hm_i] >= 0 and board[hm_i] < 6:
            sa = hm_i
            if hm_i % 8 < 7:
                sb = hm_i + 1
                swap_cells()
                q = sa
                if match_at() == 1:
                    swap_cells()
                    return 1
                q = sb
                if match_at() == 1:
                    swap_cells()
                    return 1
                swap_cells()
            if hm_i < 56:
                sb = hm_i + 8
                swap_cells()
                q = sa
                if match_at() == 1:
                    swap_cells()
                    return 1
                q = sb
                if match_at() == 1:
                    swap_cells()
                    return 1
                swap_cells()
    return 0


def fill_board():
    # new gems for every empty or plain cell, never three in a row, until a move exists
    global fb_i, fb_v, fb_x, fb_y, fb_ok, fb_tries
    fb_ok = 0
    fb_tries = 0
    while fb_ok == 0:
        for fb_i in range(64):
            if board[fb_i] == -1 or (board[fb_i] < 6 and spec[fb_i] == 0):
                board[fb_i] = -1
        for fb_i in range(64):
            if board[fb_i] == -1:
                fb_x = fb_i % 8
                fb_y = fb_i // 8
                fb_v = randint(0, ncol - 1)
                fb_tries = 0
                while fb_tries < 8 and ((fb_x >= 2 and board[fb_i - 1] == fb_v and board[fb_i - 2] == fb_v) or (fb_y >= 2 and board[fb_i - 8] == fb_v and board[fb_i - 16] == fb_v)):
                    fb_v = (fb_v + 1) % ncol
                    fb_tries += 1
                board[fb_i] = fb_v
        fb_ok = has_move()


def stone_here():
    # is cell q stone in pattern pat?
    global sh_x, sh_y
    sh_x = q % 8
    sh_y = q // 8
    if pat == 1:
        return sh_y == 3 or sh_y == 4
    if pat == 2:
        return sh_x == 0 or sh_x == 7 or sh_y == 0 or sh_y == 7
    if pat == 3:
        return sh_x >= 2 and sh_x <= 5 and sh_y >= 2 and sh_y <= 5
    if pat == 4:
        return sh_x == sh_y or sh_x == 7 - sh_y
    if pat == 5:
        return sh_y >= 5
    if pat == 6:
        return (sh_x + sh_y) % 2 == 0
    if pat == 7:
        return sh_y >= 2
    return 0 > 1


def start_level():
    global goal, target, moves, ncol, pat, score, chain, stones_left, relics, relics_on, relics_due, state, sel
    global i, q, sel, cx, cy, msg_t, pop_t, shake, fails
    goal = lv_goal[level]
    target = lv_target[level]
    moves = lv_moves[level]
    ncol = lv_cols[level]
    pat = lv_stone[level]
    score = 0
    chain = 1
    stones_left = 0
    relics = 0
    relics_on = 0
    relics_due = 0
    sel = -1
    cx = 3
    cy = 3
    msg_t = 0
    pop_t = 0
    shake = 0
    for i in range(64):
        board[i] = -1
        spec[i] = 0
        off[i] = (8 - i // 8) * 16 + 32
        mark[i] = 0
        q = i
        if stone_here():
            stone[i] = 1
            stones_left += 1
        else:
            stone[i] = 0
    if goal == 2:
        board[randint(1, 3)] = 7
        board[randint(4, 6)] = 7
        relics_on = 2
        relics_due = target - 2
    fill_board()
    state = 6
    fails = 0


# ---------------------------------------------------------------- matches

def find_matches():
    # mark every row or column of three or more; fours and fives leave a special gem behind
    global fm_x, fm_y, fm_v, fm_n, fm_k, fm_c, found, born_i, born_v, born_s, i
    found = 0
    born_i = []
    born_v = []
    born_s = []
    for i in range(64):
        mark[i] = 0
        used[i] = 0
    for fm_y in range(8):
        fm_x = 0
        while fm_x < 8:
            fm_v = board[fm_y * 8 + fm_x]
            fm_n = 1
            if fm_v >= 0 and fm_v < 6:
                while fm_x + fm_n < 8 and board[fm_y * 8 + fm_x + fm_n] == fm_v:
                    fm_n += 1
            if fm_n >= 3 and fm_v >= 0 and fm_v < 6:
                found += fm_n
                for fm_k in range(fm_x, fm_x + fm_n):
                    mark[fm_y * 8 + fm_k] = 1
                if fm_n >= 4:
                    fm_c = fm_y * 8 + fm_x + 1
                    if sa // 8 == fm_y and sa % 8 >= fm_x and sa % 8 < fm_x + fm_n:
                        fm_c = sa
                    if sb // 8 == fm_y and sb % 8 >= fm_x and sb % 8 < fm_x + fm_n:
                        fm_c = sb
                    born_i.append(fm_c)
                    if fm_n >= 5:
                        born_v.append(6)
                        born_s.append(0)
                    else:
                        born_v.append(fm_v)
                        born_s.append(1)
            fm_x += fm_n
    for fm_x in range(8):
        fm_y = 0
        while fm_y < 8:
            fm_v = board[fm_y * 8 + fm_x]
            fm_n = 1
            if fm_v >= 0 and fm_v < 6:
                while fm_y + fm_n < 8 and board[(fm_y + fm_n) * 8 + fm_x] == fm_v:
                    fm_n += 1
            if fm_n >= 3 and fm_v >= 0 and fm_v < 6:
                found += fm_n
                for fm_k in range(fm_y, fm_y + fm_n):
                    mark[fm_k * 8 + fm_x] = 1
                if fm_n >= 4:
                    fm_c = (fm_y + 1) * 8 + fm_x
                    if sa % 8 == fm_x and sa // 8 >= fm_y and sa // 8 < fm_y + fm_n:
                        fm_c = sa
                    if sb % 8 == fm_x and sb // 8 >= fm_y and sb // 8 < fm_y + fm_n:
                        fm_c = sb
                    born_i.append(fm_c)
                    if fm_n >= 5:
                        born_v.append(6)
                        born_s.append(0)
                    else:
                        born_v.append(fm_v)
                        born_s.append(2)
            fm_y += fm_n
    return found


def mark_colour():
    # a colour bomb goes off: every gem of colour bomb_c is marked
    global mc_i
    for mc_i in range(64):
        if board[mc_i] == bomb_c or (bomb_c == 9 and board[mc_i] < 7):
            mark[mc_i] = 1


def expand_marks():
    # striped gems clear their whole row or column, bombs a colour; chains go on until nothing new
    global ex_i, ex_k, ex_more, bomb_c
    ex_more = 1
    while ex_more == 1:
        ex_more = 0
        for ex_i in range(64):
            if mark[ex_i] == 1 and used[ex_i] == 0 and (spec[ex_i] > 0 or board[ex_i] == 6):
                used[ex_i] = 1
                ex_more = 1
                shake = 6
                if spec[ex_i] == 1:
                    for ex_k in range(8):
                        if board[(ex_i // 8) * 8 + ex_k] != 7:
                            mark[(ex_i // 8) * 8 + ex_k] = 1
                if spec[ex_i] == 2:
                    for ex_k in range(8):
                        if board[ex_k * 8 + ex_i % 8] != 7:
                            mark[ex_k * 8 + ex_i % 8] = 1
                if board[ex_i] == 6:
                    bomb_c = randint(0, ncol - 1)
                    mark_colour()
    for ex_i in range(len(born_i)):
        mark[born_i[ex_i]] = 0


def burst():
    # sparkles where cell b_cell was, in colour b_col
    global bu_k, pnext
    for bu_k in range(3):
        pxl[pnext] = BX + (b_cell % 8) * 16 + 8
        pyl[pnext] = BY + (b_cell // 8) * 16 + 8
        pvx[pnext] = randint(-30, 30)
        pvy[pnext] = randint(-50, -10)
        pcl[pnext] = b_col
        ptl[pnext] = randint(14, 26)
        pnext = (pnext + 1) % 48


def remove_marked():
    global rm_i, rm_n, score, stones_left, b_cell, b_col, pop_v, pop_x, pop_y, pop_t, shake
    rm_n = 0
    for rm_i in range(64):
        if mark[rm_i] == 1:
            rm_n += 1
            if stone[rm_i] == 1:
                stone[rm_i] = 0
                stones_left += -1
                b_cell = rm_i
                b_col = 37
                burst()
            b_cell = rm_i
            b_col = gem_col[board[rm_i] % 7]
            burst()
            board[rm_i] = -1
            spec[rm_i] = 0
            mark[rm_i] = 0
    for rm_i in range(len(born_i)):
        board[born_i[rm_i]] = born_v[rm_i]
        spec[born_i[rm_i]] = born_s[rm_i]
    pop_v = rm_n * 20 * chain + len(born_i) * 60
    score += pop_v
    pop_x = BX + (sa % 8) * 16
    pop_y = BY + (sa // 8) * 16
    pop_t = 40
    if rm_n > 8:
        shake = 8


def collapse():
    # gems fall into the holes; new gems (and maybe a relic) drop in from the top
    global co_x, co_y, co_w, co_i, relics_on, relics_due
    for co_x in range(8):
        co_w = 7
        co_y = 7
        while co_y >= 0:
            co_i = co_y * 8 + co_x
            if board[co_i] != -1:
                if co_w != co_y:
                    board[co_w * 8 + co_x] = board[co_i]
                    spec[co_w * 8 + co_x] = spec[co_i]
                    off[co_w * 8 + co_x] = (co_w - co_y) * 16 + off[co_i]
                    board[co_i] = -1
                    spec[co_i] = 0
                    off[co_i] = 0
                co_w += -1
            co_y += -1
        co_y = co_w
        while co_y >= 0:
            co_i = co_y * 8 + co_x
            board[co_i] = randint(0, ncol - 1)
            if relics_due > 0 and relics_on < 2 and co_x > 0 and co_x < 7:
                board[co_i] = 7
                relics_on = 1
                relics_due += -1
            spec[co_i] = 0
            off[co_i] = (co_w + 1) * 16
            co_y += -1


def collect_relics():
    # relics that reach the bottom row are collected
    global cr_x, cr_n, relics, relics_on, b_cell, b_col
    cr_n = 0
    for cr_x in range(56, 64):
        if board[cr_x] == 7:
            board[cr_x] = -1
            relics += 1
            relics_on += -1
            cr_n += 1
            b_cell = cr_x
            b_col = 10
            burst()
            sfx(880, 0.15)
    return cr_n


def goal_done():
    if goal == 0:
        return score >= target
    if goal == 1:
        return stones_left == 0
    return relics >= target


def settle():
    # everything has landed: relics, new matches, the goal, or a reshuffle
    global state, chain, clear_t, got, msg, msg_t, fails, total
    if collect_relics() > 0:
        collapse()
        return 0
    if find_matches() > 0:
        chain += 1
        expand_marks()
        state = 5
        clear_t = 10
        sfx(440 + chain * 110, 0.12)
        return 0
    chain = 1
    if goal_done():
        got = 1
        if moves * 4 >= lv_moves[level]:
            got = 2
        if moves * 2 >= lv_moves[level]:
            got = 3
        if got > stars[level]:
            stars[level] = got
            save("stars", stars)
        total = 0
        for i in range(20):
            total += stars[i]
        state = 7
        sfx(660, 0.3)
        return 0
    if moves <= 0:
        state = 8
        fails += 1
        sfx(150, 0.4)
        return 0
    if has_move() == 0:
        fill_board()
        msg = tr("reshuffle")
        msg_t = 90
        state = 6
        for i in range(64):
            off[i] = 8
        return 0
    state = 2


# ---------------------------------------------------------------- playing

def press_cell():
    # the player picked the cell under the cursor
    global sel, sa, sb, state, swap_t, pk_d
    pk_d = (sel % 8 - cx) * (sel % 8 - cx) + (sel // 8 - cy) * (sel // 8 - cy)
    if sel == -1:
        sel = cy * 8 + cx
        sfx(520, 0.04)
    elif sel == cy * 8 + cx:
        sel = -1
    elif pk_d == 1:
        sa = sel
        sb = cy * 8 + cx
        sel = -1
        if board[sa] == 7 or board[sb] == 7:
            sfx(110, 0.1)
            sel = -1
        else:
            swap_t = 0
            state = 3
            sfx(600, 0.05)
    else:
        sel = cy * 8 + cx
        sfx(520, 0.04)


def play_input():
    global cx, cy, sel, state, mx, my
    if btnp(LEFT) and cx > 0:
        cx += -1
    if btnp(RIGHT) and cx < 7:
        cx += 1
    if btnp(UP) and cy > 0:
        cy += -1
    if btnp(DOWN) and cy < 7:
        cy += 1
    if btnp(A):
        press_cell()
    if btnp(B):
        sel = -1
    if btnp(START):
        state = 1
    if mouse_btnp(0):
        mx = (mouse_x() - BX) // 16
        my = (mouse_y() - BY) // 16
        if mx >= 0 and mx < 8 and my >= 0 and my < 8:
            cx = mx
            cy = my
            press_cell()


def swap_step():
    # the two gems slide past each other; a swap with no match slides back
    global swap_t, state, moves, q, bomb_c, chain, clear_t, ok
    swap_t += 1
    if swap_t < 8:
        return 0
    swap_cells()
    ok = 0
    q = sa
    if match_at() == 1:
        ok = 1
    q = sb
    if match_at() == 1:
        ok = 1
    if board[sa] == 6 or board[sb] == 6:
        ok = 2
    if ok == 0:
        swap_cells()
        swap_t = 0
        state = 4
        sfx(180, 0.08)
        return 0
    moves += -1
    chain = 1
    if ok == 2:
        find_matches()
        if board[sa] == 6 and board[sb] == 6:
            bomb_c = 9
        elif board[sa] == 6:
            bomb_c = board[sb]
        else:
            bomb_c = board[sa]
        mark_colour()
        mark[sa] = 1
        mark[sb] = 1
        used[sa] = 1
        used[sb] = 1
        if spec[sa] > 0:
            used[sa] = 0
        if spec[sb] > 0:
            used[sb] = 0
        sfx(200, 0.3)
    else:
        find_matches()
        sfx(440, 0.12)
    expand_marks()
    state = 5
    clear_t = 10


def clear_step():
    global clear_t, state
    clear_t += -1
    if clear_t > 0:
        return 0
    remove_marked()
    collapse()
    state = 6


def fall_step():
    global fl_i, fl_any
    fl_any = 0
    for fl_i in range(64):
        if off[fl_i] > 0:
            off[fl_i] += -6
            fl_any = 1
            if off[fl_i] < 0:
                off[fl_i] = 0
    if fl_any == 0:
        settle()


# ---------------------------------------------------------------- menus

def map_input():
    global mcur, level, state
    if btnp(LEFT) and mcur > 0:
        mcur += -1
    if btnp(RIGHT) and mcur < 19:
        mcur += 1
    if btnp(UP) and mcur > 4:
        mcur += -5
    if btnp(DOWN) and mcur < 15:
        mcur += 5
    if btnp(B):
        state = 0
        return 0
    if mouse_btnp(0):
        mx = (mouse_x() - 30) // 54
        my = (mouse_y() - 36) // 32
        if mx >= 0 and mx < 5 and my >= 0 and my < 4:
            mcur = my * 5 + mx
            if unlocked():
                level = mcur
                start_level()
            return 0
    if btnp(A) and unlocked():
        level = mcur
        start_level()


def unlocked():
    return mcur == 0 or stars[mcur - 1] > 0


def update():
    global tick, s, shake, msg_t, pop_t, state, level, mcur, title_t, pk_k
    tick += 1
    s = state
    if shake > 0:
        shake += -1
    if msg_t > 0:
        msg_t += -1
    if pop_t > 0:
        pop_t += -1
    for pk_k in range(48):
        if ptl[pk_k] > 0:
            ptl[pk_k] += -1
            pxl[pk_k] += pvx[pk_k] // 10
            pyl[pk_k] += pvy[pk_k] // 10
            pvy[pk_k] += 4
    if s == 0:
        title_t += 1
        if btnp(A) or btnp(START) or mouse_btnp(0):
            state = 1
            mcur = 0
            while mcur < 19 and stars[mcur] > 0:
                mcur += 1
            sfx(660, 0.1)
    if s == 1:
        map_input()
    if s == 2:
        play_input()
    if s == 3:
        swap_step()
    if s == 4:
        swap_t += 1
        if swap_t >= 8:
            state = 2
    if s == 5:
        clear_step()
    if s == 6:
        fall_step()
    if s == 7:
        if btnp(A) or mouse_btnp(0):
            if level == 19:
                state = 9
            else:
                level += 1
                mcur = level
                start_level()
        elif btnp(B):
            state = 1
    if s == 8:
        if btnp(A) or mouse_btnp(0):
            start_level()
        elif btnp(B):
            state = 1
    if s == 9:
        if btnp(A) or mouse_btnp(0):
            state = 1


# ---------------------------------------------------------------- drawing

def draw_stars():
    # three little stars at sx, sy for sn stars
    global ds_k
    for ds_k in range(3):
        if ds_k < sn:
            spr(13, sx + ds_k * 9, sy)
        else:
            spr(14, sx + ds_k * 9, sy)


def draw_title():
    global dt_k, dt_x, dt_y
    cls(17)
    for dt_k in range(24):
        dt_x = (dt_k * 37 + 5) % 304
        dt_y = (title_t * (2 + dt_k % 3) // 2 + dt_k * 29) % 220 - 24
        spr(dt_k % 6, dt_x, dt_y)
    rectfill(24, 38, 272, 112, 1)
    rect(24, 38, 272, 112, 12)
    rect(26, 40, 268, 108, 49)
    for dt_k in range(6):
        spr(dt_k, 112 + dt_k * 16, 48 - (title_t // 4 + dt_k) % 6 // 5 * 2)
    text(tr("title"), 160 - len(tr("title")) * 4 + 1, 71, 0)
    text(tr("title"), 160 - len(tr("title")) * 4, 70, 10)
    text(tr("sub"), 160 - len(tr("sub")) * 4, 88, 7)
    text(tr("howto"), 160 - len(tr("howto")) * 4, 102, 6)
    if (tick // 20) % 2 == 0:
        text(tr("press"), 160 - len(tr("press")) * 4, 118, 9)
    total = 0
    for dt_k in range(20):
        total += stars[dt_k]
    spr(13, 130, 134)
    text(str(total) + " / 60", 142, 134, 10)


def draw_map():
    global dm_k, dm_x, dm_y, sx, sy, sn, mcur
    cls(17)
    text(tr("map"), 160 - len(tr("map")) * 4, 10, 10)
    for dm_k in range(20):
        dm_x = 30 + (dm_k % 5) * 54
        dm_y = 36 + (dm_k // 5) * 32
        if dm_k == 0 or stars[dm_k - 1] > 0:
            rectfill(dm_x, dm_y, 46, 26, 49)
            text(str(dm_k + 1), dm_x + 23 - len(str(dm_k + 1)) * 4, dm_y + 3, 7)
            sx = dm_x + 10
            sy = dm_y + 14
            sn = stars[dm_k]
            draw_stars()
        else:
            rectfill(dm_x, dm_y, 46, 26, 33)
            spr(15, dm_x + 15, dm_y + 5)
        if dm_k == mcur:
            rect(dm_x - 2, dm_y - 2, 50, 30, 10)
            if (tick // 8) % 2 == 0:
                rect(dm_x - 3, dm_y - 3, 52, 32, 9)
    text(tr("map_help"), 160 - len(tr("map_help")) * 4, 166, 6)


def draw_board():
    global db_i, db_x, db_y, db_v, ox, oy, db_t
    ox = BX
    oy = BY
    if shake > 0:
        ox += randint(-2, 2)
        oy += randint(-2, 2)
    rectfill(ox - 3, oy - 3, 134, 134, 48)
    for db_i in range(64):
        if stone[db_i] == 1:
            spr(8, ox + (db_i % 8) * 16, oy + (db_i // 8) * 16)
        else:
            spr(9, ox + (db_i % 8) * 16, oy + (db_i // 8) * 16)
    for db_i in range(64):
        db_v = board[db_i]
        if db_v >= 0:
            db_x = ox + (db_i % 8) * 16
            db_y = oy + (db_i // 8) * 16 - off[db_i]
            if (state == 3 or state == 4) and (db_i == sa or db_i == sb):
                db_t = swap_t * 2
                if state == 4:
                    db_t = 16 - swap_t * 2
                if db_i == sa:
                    db_x += (sb % 8 - sa % 8) * db_t
                    db_y += (sb // 8 - sa // 8) * db_t
                else:
                    db_x += (sa % 8 - sb % 8) * db_t
                    db_y += (sa // 8 - sb // 8) * db_t
            if db_i == sel:
                db_y += -1 - (tick // 6) % 2
            if state == 5 and mark[db_i] == 1 and (tick // 2) % 2 == 0:
                rectfill(db_x + 2, db_y + 2, 12, 12, 7)
            elif db_y > oy - 16:
                spr(db_v, db_x, db_y)
                if spec[db_i] == 1:
                    spr(10, db_x, db_y)
                if spec[db_i] == 2:
                    spr(11, db_x, db_y)
    # cover gems that are still dropping in above the board
    rectfill(ox - 3, 0, 134, oy - 3, 17)
    rect(ox - 3, oy - 3, 134, 134, 12)
    if sel >= 0:
        rect(ox + (sel % 8) * 16, oy + (sel // 8) * 16, 16, 16, 10)
    if state == 2:
        spr(12, ox + cx * 16, oy + cy * 16)


def draw_hud():
    global sx, sy, sn, dh_k
    text(tr("level") + " " + str(level + 1), 8, 8, 7)
    text(tr("moves"), 8, 44, 6)
    text(str(moves), 8, 56, 10)
    text(tr("goal"), 8, 80, 6)
    if goal == 0:
        text(tr("g_score"), 8, 92, 7)
        text(str(target), 8, 104, 10)
    if goal == 1:
        text(tr("g_stone"), 8, 92, 7)
        spr(8, 8, 104)
        text(str(stones_left), 28, 108, 10)
    if goal == 2:
        text(tr("g_item"), 8, 92, 7)
        spr(7, 8, 104)
        text(str(relics) + "/" + str(target), 28, 108, 10)
    text(tr("score"), 232, 44, 6)
    text(str(score), 232, 56, 10)
    if goal == 0:
        rectfill(232, 68, 76, 6, 1)
        dh_k = score * 76 // target
        if dh_k > 76:
            dh_k = 76
        rectfill(232, 68, dh_k, 6, 11)
    if chain > 1:
        text(tr("chain") + str(chain), 232, 84, 14)
    text(tr("best"), 232, 108, 6)
    sx = 232
    sy = 120
    sn = stars[level]
    draw_stars()
    text(tr("help"), 232, 160, 5)
    for dh_k in range(48):
        if ptl[dh_k] > 0:
            rectfill(pxl[dh_k], pyl[dh_k], 2, 2, pcl[dh_k])
    if pop_t > 0:
        text("+" + str(pop_v), pop_x + 1, pop_y - (40 - pop_t) // 2 + 1, 0)
        text("+" + str(pop_v), pop_x, pop_y - (40 - pop_t) // 2, 10)
    if msg_t > 0:
        rectfill(160 - len(msg) * 4 - 4, 84, len(msg) * 8 + 8, 14, 0)
        text(msg, 160 - len(msg) * 4, 87, 10)


def draw_panel():
    global sx, sy, sn
    rectfill(70, 52, 180, 76, 1)
    rect(70, 52, 180, 76, 10)
    if state == 7:
        text(tr("clear"), 160 - len(tr("clear")) * 4, 62, 10)
        sx = 147
        sy = 78
        sn = got
        draw_stars()
        text(tr("next"), 160 - len(tr("next")) * 4, 106, 7)
    if state == 8:
        text(tr("lost"), 160 - len(tr("lost")) * 4, 66, 8)
        text(tr("retry"), 160 - len(tr("retry")) * 4, 100, 7)
    if state == 9:
        text(tr("done1"), 160 - len(tr("done1")) * 4, 62, 10)
        text(tr("done2"), 160 - len(tr("done2")) * 4, 80, 7)
        text(str(total) + " / 60", 140, 94, 10)
        text(tr("done3"), 160 - len(tr("done3")) * 4, 110, 6)


def draw():
    if state == 0:
        draw_title()
        return 0
    if state == 1:
        draw_map()
        return 0
    cls(17)
    draw_board()
    draw_hud()
    if state >= 7:
        draw_panel()
