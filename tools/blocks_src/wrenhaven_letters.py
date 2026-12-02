# Wrenhaven Letters (KITE Blocks) - the text the cart's blocks were first written as.
# A visual novel: a new postal clerk in a mountain town finds forty years of undelivered letters.
# data/core/carts/wrenhaven_letters/main.blocks is made from this file and the story table
# (tools/blocks_src/wrenhaven_letters_script.py) by running tools/carts/wrenhaven_letters_strings.py.
# Every variable is global and functions take no parameters, just like blocks.
# States: 0 title, 1 reading, 2 choosing, 3 chapter card, 4 ending, 5 backlog.
# Speakers: 0 narrator, 1 Hedda, 2 Elias, 3 Mira, 4 Jonah, 5 the clerk (you); in the log 6 is a choice.


def start():
    global state, tick, pc, typed, total, spk, mood, pg, ln1, ln2, ln3, por, por_m, bgn, chap, card_t, flash
    global ch_txt, ch_tgt, ch_sel, ending, end_got, log_sp, log_pg, log_n, log_off, menu, snow_x, snow_y, i
    global rel, last_mx, last_my
    load_script()
    state = 0
    tick = 0
    pc = 0
    typed = 0
    total = 0
    spk = 0
    mood = 0
    pg = ""
    ln1 = ""
    ln2 = ""
    ln3 = ""
    por = 0
    por_m = 0
    bgn = 1
    chap = 0
    card_t = 0
    flash = 0
    ch_txt = []
    ch_tgt = []
    ch_sel = 0
    ending = 0
    menu = 0
    last_mx = -1
    last_my = -1
    end_got = load("endings", [])
    while len(end_got) < 4:
        end_got.append(0)
    rel = []
    for i in range(5):
        rel.append(0)
    log_sp = []
    log_pg = []
    for i in range(40):
        log_sp.append(0)
        log_pg.append("")
    log_n = 0
    log_off = 0
    snow_x = []
    snow_y = []
    for i in range(40):
        snow_x.append(randint(0, 319))
        snow_y.append(randint(0, 179))


# ---------------------------------------------------------------- the story machine

def run():
    # carry out commands until one needs the reader (a page, a choice, a chapter card or an ending)
    global pc, state, going, op, spk, mood, pg, ln1, ln2, ln3, typed, total, por, por_m, bgn, chap, card_t
    global ch_txt, ch_tgt, ch_sel, ending, flash, log_n, log_off, k, q, cv, sv
    going = 1
    while going == 1:
        op = sc_op[pc]
        if op == 1:
            spk = sc_a[pc]
            mood = sc_b[pc]
            pg = sc_s[pc]
            if spk == 0:
                por = 0
            if spk > 0 and spk < 5:
                por = spk
                por_m = mood
            ln1 = tr(pg + "a")
            ln2 = tr(pg + "b")
            ln3 = tr(pg + "c")
            total = len(ln1) + len(ln2) + len(ln3)
            typed = 0
            log_sp[log_n % 40] = spk
            log_pg[log_n % 40] = pg
            log_n += 1
            state = 1
            going = 0
            pc += 1
        elif op == 2:
            bgn = sc_a[pc]
            por = 0
            pc += 1
        elif op == 3:
            ch_txt = []
            ch_tgt = []
            for k in range(sc_a[pc]):
                q = pc + 1 + k
                cv = sc_b[q]
                if cv < 0:
                    ch_txt.append(sc_s[q])
                    ch_tgt.append(sc_a[q])
                elif rel[cv // 100] >= cv % 100:
                    ch_txt.append(sc_s[q])
                    ch_tgt.append(sc_a[q])
            ch_sel = 0
            state = 2
            going = 0
        elif op == 5:
            pc = sc_a[pc]
        elif op == 6:
            rel[sc_a[pc]] = rel[sc_a[pc]] + sc_b[pc]
            pc += 1
        elif op == 7:
            if rel[sc_a[pc]] >= sc_b[pc]:
                pc = sc_s[pc]
            else:
                pc += 1
        elif op == 8:
            chap = sc_a[pc]
            save("chap", chap)
            save("pc", pc)
            sv = []
            for k in range(5):
                sv.append(rel[k])
            save("rel", sv)
            pc += 1
            card_t = 0
            state = 3
            going = 0
        elif op == 9:
            ending = sc_a[pc]
            end_got[ending - 1] = 1
            save("endings", end_got)
            card_t = 0
            state = 4
            going = 0
            sfx(523, 0.3)
            sfx(659, 0.3)
        elif op == 12:
            rel[sc_a[pc]] = sc_b[pc]
            pc += 1
        elif op == 13:
            flash = 10
            sfx(220, 0.2)
            pc += 1
        else:
            pc += 1


def new_story():
    global pc, rel, i, log_n
    pc = 0
    log_n = 0
    for i in range(5):
        rel[i] = 0
    run()


def continue_story():
    global pc, sv, i, log_n
    pc = load("pc", 0)
    sv = load("rel", [])
    log_n = 0
    for i in range(5):
        rel[i] = sv[i]
    run()


# ---------------------------------------------------------------- input

def title_input():
    global menu, n_menu
    n_menu = 1
    if load("chap", 0) > 0:
        n_menu = 2
    if btnp(UP) or btnp(DOWN):
        menu = (menu + 1) % n_menu
        sfx(440, 0.03)
    if moved == 1 and mouse_y() >= 76 and mouse_y() < 76 + n_menu * 14:
        menu = (mouse_y() - 76) // 14
    if btnp(A) or btnp(START) or (mouse_btnp(0) and mouse_y() >= 76 and mouse_y() < 76 + n_menu * 14):
        sfx(660, 0.08)
        if menu == 1:
            continue_story()
        else:
            new_story()


def read_input():
    global typed, state, log_off
    if typed < total:
        typed += 1
        if tick % 4 == 0:
            sfx(560 + randint(0, 80), 0.02)
    if btnp(UP) or (mouse_btnp(0) and mouse_x() >= 282 and mouse_y() < 15):
        state = 5
        log_off = 0
        sfx(330, 0.04)
    elif btnp(A) or mouse_btnp(0):
        if typed < total:
            typed = total
        else:
            run()


def choice_input():
    global ch_sel, pc, log_n
    if moved == 1 and mouse_y() >= 126 and mouse_y() < 126 + len(ch_txt) * 13:
        ch_sel = (mouse_y() - 126) // 13
    if btnp(UP) and ch_sel > 0:
        ch_sel += -1
        sfx(440, 0.03)
    if btnp(DOWN) and ch_sel < len(ch_txt) - 1:
        ch_sel += 1
        sfx(440, 0.03)
    if btnp(A) or (mouse_btnp(0) and mouse_y() >= 126 and mouse_y() < 126 + len(ch_txt) * 13):
        log_sp[log_n % 40] = 6
        log_pg[log_n % 40] = ch_txt[ch_sel]
        log_n += 1
        pc = ch_tgt[ch_sel]
        sfx(660, 0.06)
        run()


def log_input():
    global log_off, state
    if btnp(UP) and log_off < log_n - 3 and log_off < 37:
        log_off += 1
    if btnp(DOWN) and log_off > 0:
        log_off += -1
    if mouse_btnp(0):
        if mouse_x() >= 292 and mouse_y() < 30 and log_off < log_n - 3 and log_off < 37:
            log_off += 1
        elif mouse_x() >= 292 and mouse_y() > 150 and log_off > 0:
            log_off += -1
        else:
            state = 1
    if btnp(B):
        state = 1


def update():
    global tick, flash, card_t, state, i, moved, last_mx, last_my
    tick += 1
    if flash > 0:
        flash += -1
    for i in range(40):
        snow_y[i] = snow_y[i] + 1 + i % 2
        snow_x[i] = snow_x[i] + (tick // 20 + i) % 3 - 1
        if snow_y[i] > 180:
            snow_y[i] = -2
            snow_x[i] = randint(0, 319)
    moved = 0
    if mouse_x() != last_mx or mouse_y() != last_my:
        moved = 1
        last_mx = mouse_x()
        last_my = mouse_y()
    if state == 0:
        title_input()
    elif state == 1:
        read_input()
    elif state == 2:
        choice_input()
    elif state == 3:
        card_t += 1
        if card_t > 180 or (card_t > 20 and (btnp(A) or mouse_btnp(0))):
            run()
    elif state == 4:
        card_t += 1
        if card_t > 60 and (btnp(A) or mouse_btnp(0)):
            state = 0
    elif state == 5:
        log_input()


# ---------------------------------------------------------------- pictures

def mountain():
    # a peak at mt_x, mt_y, mt_h rows high, with a snow cap
    global mt_i
    for mt_i in range(mt_h):
        if mt_i < mt_h // 4:
            rectfill(mt_x - mt_i, mt_y + mt_i, mt_i * 2 + 1, 1, 7)
        else:
            rectfill(mt_x - mt_i, mt_y + mt_i, mt_i * 2 + 1, 1, mt_c)


def roof():
    # a roof over a house at rf_x, rf_y, rf_w wide
    global rf_i
    for rf_i in range(rf_w // 2):
        rectfill(rf_x + rf_w // 2 - rf_i, rf_y - rf_w // 2 + rf_i, rf_i * 2, 1, rf_c)


def snow():
    global i
    for i in range(40):
        rectfill(snow_x[i], snow_y[i], 1 + i % 2, 1 + i % 2, 7)


def bg_street():
    global mt_x, mt_y, mt_h, mt_c, rf_x, rf_y, rf_w, rf_c, i
    rectfill(0, 0, 320, 30, 49)
    rectfill(0, 30, 320, 30, 50)
    rectfill(0, 60, 320, 60, 51)
    mt_c = 37
    mt_x = 60
    mt_y = 14
    mt_h = 80
    mountain()
    mt_x = 250
    mt_y = 8
    mt_h = 90
    mountain()
    mt_c = 36
    mt_x = 160
    mt_y = 30
    mt_h = 70
    mountain()
    rectfill(0, 90, 320, 30, 39)
    for i in range(5):
        rf_x = 10 + i * 64
        rf_y = 74
        rf_w = 44
        rf_c = 53
        rectfill(rf_x + 4, rf_y, 36, 24, 42 - i % 2)
        roof()
        spr(7 + (i % 2) * 32, rf_x + 14, rf_y + 4)
    spr(46, 148, 46)
    spr(54, 148, 62)
    rectfill(0, 98, 320, 22, 7)
    for i in range(10):
        spr(14, i * 34 - 6, 82)
        spr(22, i * 34 - 6, 98)
    snow()


def bg_office():
    global i, k
    rectfill(0, 0, 320, 120, 41)
    rectfill(0, 0, 320, 6, 40)
    for i in range(6):
        for k in range(4):
            spr(6, 16 + i * 16, 14 + k * 16)
    rectfill(14, 12, 100, 2, 40)
    rectfill(14, 78, 100, 2, 40)
    rectfill(206, 14, 92, 60, 40)
    rectfill(210, 18, 84, 52, 51)
    rectfill(210, 50, 84, 20, 7)
    rectfill(226, 30, 30, 20, 37)
    rectfill(234, 22, 14, 8, 7)
    rectfill(250, 18, 2, 52, 40)
    rectfill(210, 42, 84, 2, 40)
    rectfill(0, 92, 320, 28, 42)
    rectfill(0, 92, 320, 3, 43)
    spr(15, 30, 84)
    spr(15, 52, 86)
    spr(38, 270, 76)
    rectfill(0, 118, 320, 2, 40)


def bg_inn():
    global i
    rectfill(0, 0, 320, 120, 20)
    rectfill(0, 0, 320, 8, 40)
    for i in range(8):
        rectfill(i * 44, 0, 6, 120, 40)
    rectfill(220, 40, 80, 70, 34)
    rectfill(230, 60, 60, 50, 16)
    circfill(260, 98, 12 + tick // 5 % 3, 25)
    circfill(256, 102, 7 + tick // 4 % 2, 9)
    circfill(266, 100, 5, 10)
    rectfill(214, 34, 92, 8, 41)
    rectfill(0, 96, 200, 24, 41)
    rectfill(0, 96, 200, 3, 42)
    spr(23, 40, 82)
    spr(23, 120, 82)
    spr(38, 80, 80)
    spr(7, 160, 30)


def bg_mira():
    global i
    rectfill(0, 0, 320, 40, 61)
    rectfill(0, 40, 320, 30, 13)
    rectfill(0, 70, 320, 50, 31)
    rectfill(0, 96, 320, 24, 7)
    for i in range(12):
        spr(14, i * 28 - 10, 60 + i % 3 * 6)
        spr(22, i * 28 - 10, 76 + i % 3 * 6)
    rectfill(214, 66, 70, 36, 41)
    rectfill(218, 70, 62, 32, 42)
    rectfill(210, 62, 78, 6, 7)
    spr(7, 230, 76)
    rectfill(258, 80, 14, 22, 40)
    rectfill(270, 46, 8, 16, 34)
    snow()


def bg_school():
    global i
    rectfill(0, 0, 320, 120, 45)
    rectfill(0, 80, 320, 40, 41)
    rectfill(0, 78, 320, 3, 42)
    rectfill(20, 16, 140, 56, 40)
    rectfill(24, 20, 132, 48, 19)
    text("a b c  1 2 3", 34, 30, 39)
    text("x + 1 = ?", 34, 46, 39)
    rectfill(200, 20, 80, 50, 40)
    rectfill(204, 24, 72, 42, 51)
    rectfill(204, 52, 72, 14, 7)
    rectfill(238, 24, 4, 42, 40)
    for i in range(4):
        rectfill(20 + i * 74, 96, 50, 6, 42)
        rectfill(24 + i * 74, 102, 4, 18, 40)
        rectfill(62 + i * 74, 102, 4, 18, 40)


def bg_cellar():
    global i, k
    rectfill(0, 0, 320, 120, 33)
    for k in range(8):
        for i in range(11):
            rectfill(i * 32 + (k % 2) * 16, k * 14, 30, 12, 34)
    rectfill(0, 100, 320, 20, 16)
    spr(30, 30, 86)
    spr(30, 46, 86)
    spr(30, 38, 72)
    spr(30, 250, 86)
    rectfill(200, 40, 48, 60, 40)
    rectfill(204, 44, 40, 52, 16)
    rectfill(200, 66, 48, 2, 36)
    circfill(150, 30, 18, 16)
    spr(38, 142, 22)


def bg_bridge():
    global i, mt_x, mt_y, mt_h, mt_c
    rectfill(0, 0, 320, 120, 48)
    for i in range(30):
        rectfill((i * 97) % 320, (i * 37) % 60, 1, 1, 13)
    mt_c = 17
    mt_x = 80
    mt_y = 20
    mt_h = 80
    mountain()
    mt_x = 240
    mt_y = 30
    mt_h = 70
    mountain()
    rectfill(0, 96, 320, 24, 49)
    rectfill(0, 92, 320, 6, 7)
    circfill(160, 120, 40, 36)
    circfill(160, 122, 30, 48)
    rectfill(100, 76, 120, 8, 37)
    rectfill(100, 72, 120, 3, 38)
    for i in range(7):
        rectfill(104 + i * 18, 66, 2, 8, 38)
    rectfill(96, 40, 3, 36, 34)
    circfill(97, 38, 4, 59)
    snow()


def draw_bg():
    if bgn == 0:
        bg_office()
    elif bgn == 1:
        bg_street()
    elif bgn == 2:
        bg_inn()
    elif bgn == 3:
        bg_mira()
    elif bgn == 4:
        bg_school()
    elif bgn == 5:
        bg_cellar()
    else:
        bg_bridge()


def portrait():
    # the person speaking, 48x64: head cells for the mood, body cells below
    global pb, ph, pr, pq, py
    pb = (por - 1) * 32
    ph = pb
    if por_m == 1:
        ph = pb + 3
    if por_m == 2:
        ph = pb + 16
    py = 58
    if spk == por and typed < total and (tick // 6) % 2 == 0:
        py = 57
    for pr in range(2):
        for pq in range(3):
            spr(ph + pr * 8 + pq, 136 + pq * 16, py + pr * 16)
            spr(pb + 19 + pr * 8 + pq, 136 + pq * 16, py + 32 + pr * 16)


def cover():
    # hide the letters of line ln (at y ly) that are not typed yet
    global cw
    if shown < len(ln):
        cw = (len(ln) - shown) * 8
        if 14 + shown * 8 + cw > 310:
            cw = 310 - 14 - shown * 8
        rectfill(14 + shown * 8, ly, cw, 10, 17)


def draw_box():
    global shown, ln, ly, tc
    rectfill(6, 124, 308, 54, 17)
    rect(6, 124, 308, 54, 13)
    rect(7, 125, 306, 52, 1)
    if state == 2:
        return
    if spk > 0:
        rectfill(12, 113, 72, 12, 28)
        rect(12, 113, 72, 12, 51)
        text(tr("n" + str(spk)), 18, 115, 7)
    tc = 7
    if spk == 0:
        tc = 38
    if spk == 5:
        tc = 51
    text(ln1, 14, 130, tc)
    text(ln2, 14, 142, tc)
    text(ln3, 14, 154, tc)
    shown = typed
    ln = ln1
    ly = 130
    cover()
    shown = typed - len(ln1)
    if shown < 0:
        shown = 0
    ln = ln2
    ly = 142
    cover()
    shown = typed - len(ln1) - len(ln2)
    if shown < 0:
        shown = 0
    ln = ln3
    ly = 154
    cover()
    if typed >= total and (tick // 20) % 2 == 0:
        text("v", 300, 166, 58)


def draw_choices():
    global k
    for k in range(len(ch_txt)):
        if k == ch_sel:
            rectfill(10, 126 + k * 13, 300, 12, 28)
            text(">", 14, 128 + k * 13, 58)
        text(tr(ch_txt[k]), 26, 128 + k * 13, 7)


def draw_log():
    global j, li, lp, ly
    rectfill(0, 0, 320, 180, 17)
    rect(0, 0, 320, 180, 13)
    text(tr("log_title"), 8, 4, 58)
    text("^", 300, 16, 7)
    text("v", 300, 156, 7)
    for j in range(3):
        li = log_n - 1 - log_off - j
        if li >= 0 and li > log_n - 41:
            lp = log_pg[li % 40]
            ly = 124 - j * 52
            if log_sp[li % 40] == 6:
                text("> " + tr(lp), 12, ly + 12, 51)
            else:
                if log_sp[li % 40] > 0:
                    text(tr("n" + str(log_sp[li % 40])), 12, ly, 58)
                text(tr(lp + "a"), 12, ly + 12, 7)
                text(tr(lp + "b"), 12, ly + 22, 7)
                text(tr(lp + "c"), 12, ly + 32, 7)
    text(tr("log_help"), 8, 170, 13)


def draw_title():
    global k, found, t
    bg_street()
    rectfill(30, 20, 260, 44, 17)
    rect(30, 20, 260, 44, 58)
    t = tr("title")
    text(t, 160 - len(t) * 4 + 1, 29, 0)
    text(t, 160 - len(t) * 4, 28, 58)
    t = tr("tagline")
    text(t, 160 - len(t) * 4, 46, 39)
    spr(15, 38, 36)
    spr(15, 266, 36)
    rectfill(80, 74, 160, 4 + 14 * n_menu, 17)
    for k in range(n_menu):
        if k == menu:
            rectfill(84, 76 + k * 14, 152, 12, 28)
        if k == 0:
            t = tr("new")
        else:
            t = tr("cont") + str(load("chap", 0))
        text(t, 160 - len(t) * 4, 78 + k * 14, 7)
    found = 0
    for k in range(4):
        found += end_got[k]
    rectfill(60, 126, 200, 54, 17)
    t = tr("found") + str(found) + "/4"
    text(t, 160 - len(t) * 4, 128, 58)
    for k in range(4):
        if end_got[k] == 1:
            t = tr("end" + str(k + 1))
        else:
            t = tr("unknown")
        text(t, 160 - len(t) * 4, 140 + k * 10, 6)


def draw_card():
    global t
    cls(48)
    snow()
    spr(15, 152, 50)
    t = tr("chapter") + str(chap)
    text(t, 160 - len(t) * 4, 80, 13)
    t = tr("ch" + str(chap))
    text(t, 160 - len(t) * 4 + 1, 97, 0)
    text(t, 160 - len(t) * 4, 96, 58)


def draw_end():
    global t, found, k
    cls(48)
    snow()
    t = tr("ending") + str(ending) + tr("of4")
    text(t, 160 - len(t) * 4, 50, 13)
    t = tr("end" + str(ending))
    text(t, 160 - len(t) * 4 + 1, 71, 0)
    text(t, 160 - len(t) * 4, 70, 58)
    found = 0
    for k in range(4):
        found += end_got[k]
    t = tr("found") + str(found) + "/4"
    text(t, 160 - len(t) * 4, 100, 7)
    if card_t > 60:
        t = tr("again")
        text(t, 160 - len(t) * 4, 150, 6)


def draw():
    cls(17)
    if state == 0:
        title_menu()
        draw_title()
        return
    if state == 3:
        draw_card()
        return
    if state == 4:
        draw_end()
        return
    if state == 5:
        draw_log()
        return
    draw_bg()
    if por > 0:
        portrait()
    draw_box()
    if state == 2:
        draw_choices()
    rectfill(282, 2, 36, 12, 1)
    rect(282, 2, 36, 12, 13)
    text(tr("log"), 288, 4, 7)
    rectfill(2, 2, 100, 11, 17)
    text(tr("chapter") + str(chap), 6, 4, 13)
    if flash > 0:
        rectfill(0, 0, 320, 180, 7)


def title_menu():
    global n_menu
    n_menu = 1
    if load("chap", 0) > 0:
        n_menu = 2
