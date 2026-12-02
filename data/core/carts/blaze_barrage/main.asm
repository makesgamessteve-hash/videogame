; =====================================================================
;  BLAZE BARRAGE - a vertical shoot 'em up for the KITE-32, in assembler
; =====================================================================
;  Arrows: fly.  A: fire.  B: bomb (clears every bullet).  START: pause.
;  Three stages of enemy waves, each ending with a burning core.
;
;  How this program is built
;  -------------------------
;  * Named values like "score" or "px" are globals: MOV score, R1 writes
;    one, and any instruction can read one by its name (ADD R1, score, 10).
;  * Big lists live in RAM as TABLES. A table is a block of addresses, one
;    per slot. Enemy number i keeps its x at 2000+i, its y at 2100+i...
;    LOAD R1, addr reads a slot, STORE addr, value writes one.
;  * Positions in tables are in SUBPIXELS: 16 subpixels make one pixel, so
;    a bullet can fly 1.5 pixels per frame (24 subpixels). Divide by 16
;    (IDIV) just before drawing.
;  * Every job is a subroutine: JSR name jumps there, RTS comes back.
;
;  Register rules (so subroutines do not trample each other)
;  ---------------------------------------------------------
;  R0-R9    arguments and scratch: any JSR may change them
;  R10-R15  loop counters of the big jobs (move_shots, draw_..., ...)
;  R16-R19  used by burst (explosions)
;  R20-R21  the screen shake offset while drawing
;  R22-R25  used by kill_enemy and hit_player
;  R26-R29  wave builders and the title
;  R30      the answer of rnd (a random number 0..32767)
;
;  RAM map
;  -------
;  stars       x 0-63          y 100-163 (subpx)   layer 200-263
;  rocks       x 300-305       y 310-315 (subpx)   sprite 320-325
;  your bolts  x 1000-1039     y 1100-1139         vx 1200-1239   on 1300-1339
;  enemies     x 2000-2023     y 2100-2123         vx 2200-2223   vy 2300-2323
;              hp 2400-2423    kind 2500-2523 (0 = empty, 1 dart, 2 saucer, 3 gunship)
;              age 2600-2623   flash 2700-2723
;  bullets     x 3000-3119     y 3200-3319         vx 3400-3519   vy 3600-3719
;              sprite 3800-3919 (0 = empty)
;  sparks      x 4000-4079     y 4100-4179         vx 4200-4279   vy 4300-4379
;              life 4400-4479  colour 4500-4579
;  capsules    x 5000-5007     y 5010-5017         on 5020-5027
;  blasts      x 5100-5115     y 5120-5135         age 5140-5155 (0 = empty)
;  directions  cos 6000-6031   sin 6100-6131 (times 64, 32 directions,
;              direction 0 points right, 8 points down)
;  stage looks 6200-6203 sky colour, 6210-6213 planet colour

; ---------------------------------------------------------------------
; Boot: build the tables once, then show the title.
; ---------------------------------------------------------------------
        MOV seed, 7
        JSR init_tables
        CALL R0, load, "hi", 0
        MOV hi, R0
        MOV tick, 0
        MOV score, 0
        MOV stage, 1
        MOV shake, 0
        MOV flash, 0
        MOV paused, 0
        MOV newhi, 0
        JSR reset_world
        MOV state, 0            ; 0 title, 1 playing, 2 game over, 3 victory

main:   ADD R0, tick, 1
        MOV tick, R0
        JEQ state, 1, m_play
        JEQ state, 0, m_title
        JSR end_screen
        JMP m_done
m_title: JSR title_screen
        JMP m_done
m_play: JSR play_frame
m_done: FRAME
        JMP main

; ---------------------------------------------------------------------
; init_tables: the direction tables and the look of each stage.
; ---------------------------------------------------------------------
init_tables:
        STORE 6000, 64          ; cos of 0, 11.25, 22.5 ... 180 degrees, times 64
        STORE 6001, 63
        STORE 6002, 59
        STORE 6003, 53
        STORE 6004, 45
        STORE 6005, 36
        STORE 6006, 24
        STORE 6007, 12
        STORE 6008, 0
        STORE 6009, -12
        STORE 6010, -24
        STORE 6011, -36
        STORE 6012, -45
        STORE 6013, -53
        STORE 6014, -59
        STORE 6015, -63
        STORE 6016, -64
        MOV R0, 17              ; the other half is a mirror: cos(k) = cos(32-k)
it_mirror:
        SUB R1, 32, R0
        ADD R1, R1, 6000
        LOAD R2, R1
        ADD R1, R0, 6000
        STORE R1, R2
        ADD R0, R0, 1
        JLT R0, 32, it_mirror
        MOV R0, 0               ; sin(k) = cos(k - 8): a quarter turn later
it_sin: ADD R1, R0, 24
        MOD R1, R1, 32
        ADD R1, R1, 6000
        LOAD R2, R1
        ADD R1, R0, 6100
        STORE R1, R2
        ADD R0, R0, 1
        JLT R0, 32, it_sin
        STORE 6201, 17          ; stage 1: deep blue sky, a teal planet
        STORE 6211, 19
        STORE 6202, 18          ; stage 2: wine-red sky, a lava planet
        STORE 6212, 20
        STORE 6203, 60          ; stage 3: violet sky, a golden giant
        STORE 6213, 56
        MOV R0, 0               ; stars: x, y and a layer 0 (far) .. 2 (near)
it_star: JSR rnd
        MOD R1, R30, 320
        STORE R0, R1
        JSR rnd
        MOD R1, R30, 180
        MUL R1, R1, 16
        ADD R2, R0, 100
        STORE R2, R1
        MOD R1, R0, 3
        ADD R2, R0, 200
        STORE R2, R1
        ADD R0, R0, 1
        JLT R0, 64, it_star
        MOV R0, 0               ; rocks drifting between the stars
it_rock: JSR rnd
        MOD R1, R30, 300
        ADD R2, R0, 300
        STORE R2, R1
        MUL R1, R0, 30
        MUL R1, R1, 16
        ADD R2, R0, 310
        STORE R2, R1
        MOD R1, R0, 2
        ADD R1, R1, 14
        ADD R2, R0, 320
        STORE R2, R1
        ADD R0, R0, 1
        JLT R0, 6, it_rock
        MOV planet, -1600
        RTS

; ---------------------------------------------------------------------
; rnd: R30 = a random number 0..32767 (a "linear congruential" generator:
; multiply, add, keep the remainder - the same trick old consoles used).
; ---------------------------------------------------------------------
rnd:    MUL R30, seed, 1103515245
        ADD R30, R30, 12345
        MOD R30, R30, 2147483648
        MOV seed, R30
        IDIV R30, R30, 65536
        RTS

; ---------------------------------------------------------------------
; clear_table: R0 = first address, R1 = how many. Fills them with 0.
; ---------------------------------------------------------------------
clear_table:
        ADD R1, R1, R0
ct_loop: STORE R0, 0
        ADD R0, R0, 1
        JLT R0, R1, ct_loop
        RTS

; reset_world: empty every table of things that fly around.
reset_world:
        MOV R0, 1000
        MOV R1, 340
        JSR clear_table
        MOV R0, 2000
        MOV R1, 724
        JSR clear_table
        MOV R0, 3800
        MOV R1, 120
        JSR clear_table
        MOV R0, 4400
        MOV R1, 80
        JSR clear_table
        MOV R0, 5020
        MOV R1, 8
        JSR clear_table
        MOV R0, 5140
        MOV R1, 16
        JSR clear_table
        MOV boss_on, 0
        RTS

; clear_bullets: every enemy bullet is gone (bombs, deaths, dead cores).
clear_bullets:
        MOV R0, 3800
        MOV R1, 120
        JSR clear_table
        RTS

; ---------------------------------------------------------------------
; new_game: fresh ship, stage 1.
; ---------------------------------------------------------------------
new_game:
        MOV score, 0
        MOV lives, 3
        MOV bombs, 3
        MOV power, 1
        MOV stage, 1
        MOV newhi, 0
        MOV shots_fired, 0
        MOV kills, 0
        JSR start_stage
        MOV state, 1
        RTS

start_stage:
        JSR reset_world
        MOV px, 160
        MOV py, 150
        MOV dead, 0
        MOV invul, 90
        MOV fire_cd, 0
        MOV phase, 0            ; 0 waves, 1 warning, 2 core fight, 3 stage clear
        MOV wave, 0
        MOV wave_t, 120
        MOV ptimer, 0
        MOV banner, 150
        MOV msg, ""
        MOV msg_t, 0
        MOV paused, 0
        SYS music, "stage"
        RTS

; ---------------------------------------------------------------------
; play_frame: one frame of the game.
; ---------------------------------------------------------------------
play_frame:
        CALL R0, btnp, 8        ; START pauses
        JZ R0, pf_nopause
        SUB R0, 1, paused
        MOV paused, R0
pf_nopause:
        JNZ paused, pf_draw
        JSR move_player
        JSR fire_bolts
        JSR use_bomb
        JSR run_waves
        JSR move_bolts
        JSR move_enemies
        JSR move_core
        JSR move_bullets
        JSR move_capsules
        JSR move_sparks
        JSR scroll_sky
        JZ shake, pf_noshake
        SUB R0, shake, 1
        MOV shake, R0
pf_noshake:
        JZ flash, pf_noflash
        SUB R0, flash, 1
        MOV flash, R0
pf_noflash:
        JZ banner, pf_nobanner
        SUB R0, banner, 1
        MOV banner, R0
pf_nobanner:
        JZ msg_t, pf_draw
        SUB R0, msg_t, 1
        MOV msg_t, R0
pf_draw: JSR draw_play
        RTS

; ---------------------------------------------------------------------
; move_player: arrows fly in 8 directions; also dying and coming back.
; ---------------------------------------------------------------------
move_player:
        JZ dead, mp_alive
        SUB R0, dead, 1
        MOV dead, R0
        JNE R0, 1, mp_out
        JGT lives, 0, mp_respawn
        JSR game_over
        RTS
mp_respawn:
        MOV px, 160
        MOV py, 150
        MOV invul, 150
        MOV dead, 0
mp_out: RTS
mp_alive:
        JZ invul, mp_keys
        SUB R0, invul, 1
        MOV invul, R0
mp_keys: MOV R1, px
        MOV R2, py
        CALL R0, btn, 0
        JZ R0, mp_r
        SUB R1, R1, 2
mp_r:   CALL R0, btn, 1
        JZ R0, mp_u
        ADD R1, R1, 2
mp_u:   CALL R0, btn, 2
        JZ R0, mp_d
        SUB R2, R2, 2
mp_d:   CALL R0, btn, 3
        JZ R0, mp_clamp
        ADD R2, R2, 2
mp_clamp:                       ; keep the ship on the screen
        JGE R1, 8, mp_c1
        MOV R1, 8
mp_c1:  JLE R1, 312, mp_c2
        MOV R1, 312
mp_c2:  JGE R2, 22, mp_c3
        MOV R2, 22
mp_c3:  JLE R2, 170, mp_c4
        MOV R2, 170
mp_c4:  MOV px, R1
        MOV py, R2
        RTS

; ---------------------------------------------------------------------
; fire_bolts: hold A. More power means a wider spread.
; ---------------------------------------------------------------------
fire_bolts:
        JZ fire_cd, fb_ready
        SUB R0, fire_cd, 1
        MOV fire_cd, R0
        RTS
fb_ready:
        JNZ dead, fb_out
        CALL R0, btn, 4
        JZ R0, fb_out
        MOV fire_cd, 5
        ADD R0, shots_fired, 1
        MOV shots_fired, R0
        MUL R0, px, 16
        MUL R1, py, 16
        SUB R1, R1, 128
        MOV R2, 0
        JSR spawn_bolt          ; power 1: one double bolt straight up
        JLT power, 2, fb_sound
        MUL R0, px, 16
        MUL R1, py, 16
        MOV R2, -20
        JSR spawn_bolt          ; power 2: two more, leaning out
        MUL R0, px, 16
        MUL R1, py, 16
        MOV R2, 20
        JSR spawn_bolt
        JLT power, 3, fb_sound
        MUL R0, px, 16
        MUL R1, py, 16
        MOV R2, -40
        JSR spawn_bolt          ; power 3: a fan of five
        MUL R0, px, 16
        MUL R1, py, 16
        MOV R2, 40
        JSR spawn_bolt
fb_sound:
        MOD R0, shots_fired, 2
        JNZ R0, fb_out
        SYS sfx, "shot"
fb_out: RTS

; spawn_bolt: R0 = x, R1 = y (subpixels), R2 = sideways speed.
spawn_bolt:
        MOV R5, 0
sb_find: ADD R6, R5, 1300
        LOAD R7, R6
        JZ R7, sb_put
        ADD R5, R5, 1
        JLT R5, 40, sb_find
        RTS                     ; all 40 bolts in flight: skip this one
sb_put: STORE R6, 1
        ADD R6, R5, 1000
        STORE R6, R0
        ADD R6, R5, 1100
        STORE R6, R1
        ADD R6, R5, 1200
        STORE R6, R2
        RTS

; ---------------------------------------------------------------------
; use_bomb: B. Every bullet on screen turns into sparks, enemies burn.
; ---------------------------------------------------------------------
use_bomb:
        CALL R0, btnp, 5
        JZ R0, ub_out
        JNZ dead, ub_out
        JZ bombs, ub_out
        SUB R0, bombs, 1
        MOV bombs, R0
        MOV flash, 16
        MOV shake, 24
        MOV invul, 60
        SYS sfx, "bomb"
        MOV R10, 0              ; bullets -> sparks
ub_bul: ADD R11, R10, 3800
        LOAD R0, R11
        JZ R0, ub_bnext
        STORE R11, 0
        ADD R11, R10, 3000
        LOAD R0, R11
        ADD R11, R10, 3200
        LOAD R1, R11
        MOV R2, 0
        MOV R3, -16
        MOV R4, 10
        JSR spawn_spark
        ADD R0, score, 10
        MOV score, R0
ub_bnext: ADD R10, R10, 1
        JLT R10, 120, ub_bul
        MOV R10, 0              ; every enemy takes 10 damage
ub_en:  ADD R11, R10, 2500
        LOAD R0, R11
        JZ R0, ub_enext
        ADD R11, R10, 2400
        LOAD R0, R11
        SUB R0, R0, 10
        STORE R11, R0
        JGT R0, 0, ub_enext
        MOV R0, R10
        JSR kill_enemy
ub_enext: ADD R10, R10, 1
        JLT R10, 24, ub_en
        JZ boss_on, ub_out      ; the core takes 25
        SUB R0, boss_hp, 25
        MOV boss_hp, R0
        JGT R0, 0, ub_out
        JSR core_down
ub_out: RTS

; ---------------------------------------------------------------------
; run_waves: the stage's timeline. Twelve waves, then the core.
; ---------------------------------------------------------------------
run_waves:
        JEQ phase, 0, rw_waves
        JEQ phase, 1, rw_warn
        JEQ phase, 3, rw_clear
        RTS
rw_waves:
        SUB R0, wave_t, 1
        MOV wave_t, R0
        JGT R0, 0, rw_out
        JLT wave, 12, rw_next
        JSR count_enemies       ; wait until the last wave is gone
        JGT R0, 0, rw_out
        MOV phase, 1
        MOV ptimer, 180
        SYS sfx, "warn"
        RTS
rw_next: ADD R0, wave, stage
        MOD R0, R0, 5
        JEQ R0, 0, rw_v
        JEQ R0, 1, rw_sweep
        JEQ R0, 2, rw_guns
        JEQ R0, 3, rw_rain
        JSR wave_pincer
        JMP rw_set
rw_rain: JSR wave_rain
        JMP rw_set
rw_v:   JSR wave_v
        JMP rw_set
rw_sweep: JSR wave_sweep
        JMP rw_set
rw_guns: JSR wave_guns
rw_set: ADD R0, wave, 1
        MOV wave, R0
        MUL R0, stage, 25
        SUB R0, 215, R0         ; waves come faster in later stages
        MOV wave_t, R0
rw_out: RTS
rw_warn:
        SUB R0, ptimer, 1
        MOV ptimer, R0
        JGT R0, 0, rw_out
        JSR spawn_core
        MOV phase, 2
        RTS
rw_clear:
        SUB R0, ptimer, 1
        MOV ptimer, R0
        JGT R0, 0, rw_out
        JLT stage, 3, rw_stage
        JSR victory
        RTS
rw_stage:
        ADD R0, stage, 1
        MOV stage, R0
        JSR start_stage
        RTS

; count_enemies: R0 = how many enemies are alive.
count_enemies:
        MOV R0, 0
        MOV R1, 2500
ce_loop: LOAD R2, R1
        JZ R2, ce_next
        ADD R0, R0, 1
ce_next: ADD R1, R1, 1
        JLT R1, 2524, ce_loop
        RTS

; spawn_enemy: R0 kind, R1 x, R2 y, R3 vx, R4 vy (pixels for x/y,
; subpixels per frame for speeds).
spawn_enemy:
        MOV R5, 0
se_find: ADD R6, R5, 2500
        LOAD R7, R6
        JZ R7, se_put
        ADD R5, R5, 1
        JLT R5, 24, se_find
        RTS
se_put: STORE R6, R0
        ADD R6, R5, 2000
        MUL R7, R1, 16
        STORE R6, R7
        ADD R6, R5, 2100
        MUL R7, R2, 16
        STORE R6, R7
        ADD R6, R5, 2200
        STORE R6, R3
        ADD R6, R5, 2300
        STORE R6, R4
        ADD R6, R5, 2600
        STORE R6, 0
        ADD R6, R5, 2700
        STORE R6, 0
        MOV R7, 2               ; toughness: dart 2, saucer 3, gunship 14 + 4 per stage
        JEQ R0, 1, se_hp
        MOV R7, 3
        JEQ R0, 2, se_hp
        MUL R7, stage, 4
        ADD R7, R7, 14
se_hp:  ADD R6, R5, 2400
        STORE R6, R7
        RTS

; wave_v: five darts in a V.
wave_v: JSR rnd
        MOD R26, R30, 200
        ADD R26, R26, 60        ; the middle of the V
        MOV R27, 0
wv_loop: SUB R28, R27, 2        ; -2..2
        MUL R1, R28, 22
        ADD R1, R1, R26
        JGE R28, 0, wv_abs
        NEG R28, R28
wv_abs: MUL R2, R28, -14
        SUB R2, R2, 16
        MOV R0, 1
        MOV R3, 0
        MUL R4, stage, 4
        ADD R4, R4, 20
        JSR spawn_enemy
        ADD R27, R27, 1
        JLT R27, 5, wv_loop
        RTS

; wave_sweep: six saucers cross the screen, from the left or the right.
wave_sweep:
        JSR rnd
        MOD R26, R30, 50
        ADD R26, R26, 28        ; height of the line
        MOD R29, wave, 2        ; 0 from the left, 1 from the right
        MOV R27, 0
ws_loop: MUL R1, R27, 26
        MUL R3, stage, 4
        ADD R3, R3, 22
        JZ R29, ws_left
        ADD R1, R1, 340
        NEG R3, R3
        JMP ws_go
ws_left: SUB R1, -20, R1
ws_go:  MUL R2, R27, 5
        ADD R2, R2, R26
        MOV R0, 2
        MOV R4, 2
        JSR spawn_enemy
        ADD R27, R27, 1
        JLT R27, 6, ws_loop
        RTS

; wave_guns: armoured gunships float down, stop and fire rings.
wave_guns:
        IDIV R28, stage, 3
        ADD R28, R28, 2         ; 2, 2, 3 gunships
        ADD R26, R28, 1
        IDIV R26, 320, R26      ; spacing
        MOV R27, 0
wg_loop: ADD R1, R27, 1
        MUL R1, R1, R26
        MUL R2, R27, -20
        SUB R2, R2, 20
        MOV R0, 3
        MOV R3, 0
        MOV R4, 14
        JSR spawn_enemy
        ADD R27, R27, 1
        JLT R27, R28, wg_loop
        RTS

; wave_pincer: saucers from both sides at once.
wave_pincer:
        MOV R27, 0
wp_loop: MUL R26, R27, 26
        MUL R3, stage, 4
        ADD R3, R3, 20
        SUB R1, -20, R26
        MUL R2, R27, 12
        ADD R2, R2, 34
        MOV R0, 2
        MOV R4, 1
        JSR spawn_enemy         ; one from the left...
        MUL R3, stage, -4
        SUB R3, R3, 20
        ADD R1, R26, 340
        MUL R2, R27, 12
        ADD R2, R2, 46
        MOV R0, 2
        MOV R4, 1
        JSR spawn_enemy         ; ...and one from the right
        ADD R27, R27, 1
        JLT R27, 3, wp_loop
        RTS

; wave_rain: a column of darts dropping one after another.
wave_rain:
        MOV R27, 0
wr_loop: JSR rnd
        MOD R1, R30, 260
        ADD R1, R1, 30
        MUL R2, R27, -26
        SUB R2, R2, 16
        MOV R0, 1
        MOV R3, 0
        MUL R4, stage, 4
        ADD R4, R4, 26
        JSR spawn_enemy
        ADD R27, R27, 1
        JLT R27, 8, wr_loop
        RTS

; ---------------------------------------------------------------------
; Bullets. A bullet flies in one of 32 directions:
; vx = cos(dir) * speed / 64 and vy = sin(dir) * speed / 64.
; ---------------------------------------------------------------------
; spawn_bullet: R0 x, R1 y (subpixels), R2 direction, R3 speed, R4 sprite.
spawn_bullet:
        MOD R2, R2, 32
        MOV R5, 0
sbu_find: ADD R6, R5, 3800
        LOAD R7, R6
        JZ R7, sbu_put
        ADD R5, R5, 1
        JLT R5, 120, sbu_find
        RTS
sbu_put: STORE R6, R4
        ADD R6, R5, 3000
        STORE R6, R0
        ADD R6, R5, 3200
        STORE R6, R1
        ADD R7, R2, 6000
        LOAD R8, R7
        MUL R8, R8, R3
        IDIV R8, R8, 64
        ADD R6, R5, 3400
        STORE R6, R8
        ADD R7, R2, 6100
        LOAD R8, R7
        MUL R8, R8, R3
        IDIV R8, R8, 64
        ADD R6, R5, 3600
        STORE R6, R8
        RTS

; aim: R0 x, R1 y (subpixels) -> R2 = the direction pointing most at you.
; It tries all 32 directions and keeps the one with the biggest
; "dot product" (cos * dx + sin * dy): no square roots needed.
aim:    MUL R5, px, 16
        SUB R5, R5, R0          ; dx
        MUL R6, py, 16
        SUB R6, R6, R1          ; dy
        MOV R7, -999999999      ; best so far
        MOV R8, 0
        MOV R2, 8
aim_loop: ADD R9, R8, 6000
        LOAD R9, R9
        MUL R9, R9, R5
        PUSH R9
        ADD R9, R8, 6100
        LOAD R9, R9
        MUL R9, R9, R6
        POP R4
        ADD R9, R9, R4
        JLE R9, R7, aim_next
        MOV R7, R9
        MOV R2, R8
aim_next: ADD R8, R8, 1
        JLT R8, 32, aim_loop
        RTS

; bullet_speed: R3 = this stage's bullet speed (24, 29, 34 subpixels).
bullet_speed:
        MUL R3, stage, 5
        ADD R3, R3, 19
        RTS

; fan: R0 x, R1 y, R2 middle direction, R3 speed, R4 sprite,
; R9 = how many bullets either side, two directions apart.
fan:    PUSH R0
        PUSH R1
        PUSH R2
        PUSH R3
        PUSH R4
        MUL R9, R9, -2
        MOV fan_k, R9
        NEG R9, R9
        MOV fan_end, R9
fan_loop: POP R4
        POP R3
        POP R2
        POP R1
        POP R0
        PUSH R0
        PUSH R1
        PUSH R2
        PUSH R3
        PUSH R4
        ADD R2, R2, fan_k
        JSR spawn_bullet
        ADD R9, fan_k, 2
        MOV fan_k, R9
        JLE R9, fan_end, fan_loop
        POP R4
        POP R3
        POP R2
        POP R1
        POP R0
        RTS

; ring: R0 x, R1 y, R2 first direction, R3 speed, R4 sprite, R9 step
; (1 = 32 bullets, 2 = 16, 4 = 8). A full circle of bullets.
ring:   MOV ring_n, 0
ring_loop: PUSH R0
        PUSH R1
        PUSH R2
        PUSH R3
        PUSH R4
        PUSH R9
        JSR spawn_bullet
        POP R9
        POP R4
        POP R3
        POP R2
        POP R1
        POP R0
        ADD R2, R2, R9
        ADD R5, ring_n, R9
        MOV ring_n, R5
        JLT R5, 32, ring_loop
        RTS

; move_bullets: fly, leave the screen, or hit you.
move_bullets:
        MUL R12, px, 16
        MUL R13, py, 16
        MOV R10, 0
mb_loop: ADD R11, R10, 3800
        LOAD R0, R11
        JZ R0, mb_next
        ADD R1, R10, 3000
        LOAD R2, R1
        ADD R3, R10, 3400
        LOAD R3, R3
        ADD R2, R2, R3
        STORE R1, R2            ; x += vx
        ADD R1, R10, 3200
        LOAD R4, R1
        ADD R3, R10, 3600
        LOAD R3, R3
        ADD R4, R4, R3
        STORE R1, R4            ; y += vy
        JLT R2, -128, mb_off    ; off the screen?
        JGT R2, 5248, mb_off
        JLT R4, -128, mb_off
        JGT R4, 3008, mb_off
        JNZ dead, mb_next       ; does it touch you? (a 3 pixel heart)
        JNZ invul, mb_next
        SUB R5, R2, R12
        JLT R5, -48, mb_next
        JGT R5, 48, mb_next
        SUB R5, R4, R13
        JLT R5, -48, mb_next
        JGT R5, 48, mb_next
        STORE R11, 0
        JSR hit_player
        JMP mb_next
mb_off: STORE R11, 0
mb_next: ADD R10, R10, 1
        JLT R10, 120, mb_loop
        RTS

; ---------------------------------------------------------------------
; move_bolts: your bolts fly up and hit enemies and the core.
; ---------------------------------------------------------------------
move_bolts:
        MOV R10, 0
mo_loop: ADD R11, R10, 1300
        LOAD R0, R11
        JZ R0, mo_next
        ADD R1, R10, 1000
        LOAD R12, R1
        ADD R2, R10, 1200
        LOAD R2, R2
        ADD R12, R12, R2
        STORE R1, R12           ; x
        ADD R1, R10, 1100
        LOAD R13, R1
        SUB R13, R13, 112
        STORE R1, R13           ; y: 7 pixels up each frame
        JLT R13, -256, mo_off
        MOV R14, 0              ; check every enemy
mo_en:  ADD R1, R14, 2500
        LOAD R0, R1
        JZ R0, mo_enext
        MOV R2, 160             ; half size: 10 pixels, gunships 14
        JNE R0, 3, mo_size
        MOV R2, 224
mo_size: NEG R3, R2
        ADD R1, R14, 2000
        LOAD R1, R1
        SUB R1, R12, R1
        JLT R1, R3, mo_enext
        JGT R1, R2, mo_enext
        ADD R1, R14, 2100
        LOAD R1, R1
        JLT R1, 0, mo_enext     ; not on the screen yet
        SUB R1, R13, R1
        JLT R1, R3, mo_enext
        JGT R1, R2, mo_enext
        STORE R11, 0            ; hit!
        ADD R1, R14, 2700
        STORE R1, 4
        ADD R1, R14, 2400
        LOAD R0, R1
        SUB R0, R0, 1
        STORE R1, R0
        JGT R0, 0, mo_next
        MOV R0, R14
        JSR kill_enemy
        JMP mo_next
mo_enext: ADD R14, R14, 1
        JLT R14, 24, mo_en
        JZ boss_on, mo_next     ; the core
        JLT boss_y, 0, mo_next
        SUB R1, R12, boss_x
        JLT R1, -352, mo_next
        JGT R1, 352, mo_next
        SUB R1, R13, boss_y
        JLT R1, -320, mo_next
        JGT R1, 288, mo_next
        STORE R11, 0
        MOV boss_hit, 3
        SUB R0, boss_hp, 1
        MOV boss_hp, R0
        ADD R0, score, 10
        MOV score, R0
        MOV R0, R12
        MOV R1, R13
        MOV R2, 0
        MOV R3, 8
        MOV R4, 10
        JSR spawn_spark
        JGT boss_hp, 0, mo_next
        JSR core_down
        JMP mo_next
mo_off: STORE R11, 0
mo_next: ADD R10, R10, 1
        JLT R10, 40, mo_loop
        RTS

; ---------------------------------------------------------------------
; move_enemies: each kind has its own plan.
; ---------------------------------------------------------------------
move_enemies:
        MOV R10, 0
me_loop: ADD R1, R10, 2500
        LOAD R11, R1            ; R11 = kind
        JZ R11, me_next
        ADD R1, R10, 2600
        LOAD R15, R1
        ADD R15, R15, 1
        STORE R1, R15           ; R15 = age
        ADD R1, R10, 2700
        LOAD R0, R1
        JZ R0, me_move
        SUB R0, R0, 1
        STORE R1, R0
me_move: ADD R1, R10, 2000
        LOAD R12, R1
        ADD R2, R10, 2200
        LOAD R2, R2
        ADD R12, R12, R2
        STORE R1, R12           ; R12 = x
        ADD R1, R10, 2100
        LOAD R13, R1
        ADD R2, R10, 2300
        LOAD R14, R2            ; R14 = vy
        ADD R13, R13, R14
        STORE R1, R13           ; R13 = y
        JEQ R11, 1, me_dart
        JEQ R11, 2, me_saucer
        JMP me_gun
me_dart:                        ; darts dive and may fire one aimed shot
        JGT R13, 3072, me_gone
        JLT R13, 640, me_touch  ; fire once, when crossing 40 pixels down
        SUB R0, R13, R14
        JGE R0, 640, me_touch
        JSR rnd
        MOD R0, R30, 3
        JGE R0, stage, me_touch
        JSR me_aimed
        JMP me_touch
me_saucer:                      ; saucers cross and shoot now and then
        ADD R1, R10, 2200
        LOAD R1, R1
        JLT R1, 0, me_sleft
        JGT R12, 5760, me_gone
        JMP me_sfire
me_sleft: JLT R12, -640, me_gone
me_sfire: MOD R0, R15, 90
        JNE R0, 45, me_touch
        JLT R12, 0, me_touch
        JGT R12, 5120, me_touch
        JSR me_aimed
        JLT stage, 3, me_touch
        MOV R0, R12
        MOV R1, R13
        JSR aim
        JSR bullet_speed
        MOV R4, 3
        MOV R9, 1
        JSR fan
        JMP me_touch
me_gun:                         ; gunships stop, fire rings, then leave
        JGT R13, 3200, me_gone
        JLE R14, 0, me_gstop
        JLT R13, 800, me_touch
        JGT R15, 400, me_touch
        ADD R1, R10, 2300
        STORE R1, 0
        JMP me_touch
me_gstop: JLT R15, 420, me_gfire
        ADD R1, R10, 2300
        STORE R1, 16
        JMP me_touch
me_gfire: MUL R1, stage, 15
        SUB R1, 115, R1
        MOD R0, R15, R1
        JNE R0, 0, me_touch
        IDIV R2, R15, 50        ; turn the ring a little each time
        MOV R0, R12
        ADD R1, R13, 96
        JSR bullet_speed
        SUB R3, R3, 6
        MOV R4, 4
        MOV R9, 4               ; 8 bullets
        JLT stage, 2, me_ring
        MOV R9, 2               ; 16 bullets later on
me_ring: JSR ring
        SYS sfx, "ring"
me_touch:                       ; crashing into an enemy hurts you
        JNZ dead, me_next
        JNZ invul, me_next
        MUL R1, px, 16
        SUB R1, R12, R1
        JLT R1, -160, me_next
        JGT R1, 160, me_next
        MUL R1, py, 16
        SUB R1, R13, R1
        JLT R1, -160, me_next
        JGT R1, 160, me_next
        JSR hit_player
        JMP me_next
me_gone: ADD R1, R10, 2500
        STORE R1, 0
me_next: ADD R10, R10, 1
        JLT R10, 24, me_loop
        RTS

; me_aimed: enemy at R12, R13 fires one bullet at you.
me_aimed:
        MOV R0, R12
        MOV R1, R13
        JSR aim
        JSR bullet_speed
        ADD R3, R3, 4
        MOV R4, 3
        JSR spawn_bullet
        RTS

; kill_enemy: R0 = which enemy. Score, sparks and maybe a capsule.
kill_enemy:
        MOV R22, R0
        ADD R1, R22, 2500
        LOAD R23, R1            ; kind
        STORE R1, 0
        ADD R1, R22, 2000
        LOAD R24, R1
        ADD R1, R22, 2100
        LOAD R25, R1
        ADD R0, kills, 1
        MOV kills, R0
        MUL R0, R23, R23
        MUL R0, R0, 50
        ADD R0, R0, 50          ; dart 100, saucer 250, gunship 500
        ADD R0, score, R0
        MOV score, R0
        MOV R0, R24
        MOV R1, R25
        MOV R2, 10
        MOV R3, 9
        JSR burst
        SYS sfx, "boom"
        JLT shake, 4, ke_shake
        JNE R23, 3, ke_out
ke_shake: MOV shake, 6
        JNE R23, 3, ke_out
        MOV R0, R24             ; gunships leave a capsule
        MOV R1, R25
        JSR spawn_capsule
ke_out: RTS

; ---------------------------------------------------------------------
; The core: one at the end of each stage, with three attack patterns.
; ---------------------------------------------------------------------
spawn_core:
        MOV boss_on, 1
        MOV boss_x, 2560
        MOV boss_y, -800
        MOV boss_t, 0
        MOV boss_hit, 0
        MOV spin, 0
        MUL R0, stage, 150
        ADD R0, R0, 250         ; 400, 550, 700 hits
        MOV boss_hp, R0
        MOV boss_max, R0
        SYS music, "core"
        RTS

move_core:
        JZ boss_on, mc_out
        JZ boss_hit, mc_t
        SUB R0, boss_hit, 1
        MOV boss_hit, R0
mc_t:   JGT boss_t, 0, mc_fight
        ADD R0, boss_y, 12      ; float down into view first
        MOV boss_y, R0
        JLT R0, 704, mc_out
        MOV boss_t, 1
mc_out: RTS
mc_fight:
        ADD R10, boss_t, 1
        MOV boss_t, R10
        IDIV R0, R10, 4         ; sway left and right
        MOD R0, R0, 32
        ADD R0, R0, 6000
        LOAD R0, R0
        MUL R0, R0, 22
        ADD R0, R0, 2560
        MOV boss_x, R0
        IDIV R0, R10, 6         ; and bob up and down
        MOD R0, R0, 32
        ADD R0, R0, 6100
        LOAD R0, R0
        MUL R0, R0, 3
        ADD R0, R0, 704
        MOV boss_y, R0
        MOV R11, 360            ; a new pattern every 6 seconds,
        JLT stage, 3, mc_period ; the last core every 4 when hurt
        MUL R0, boss_hp, 2
        JGT R0, boss_max, mc_period
        MOV R11, 240
mc_period:
        IDIV R12, R10, R11
        MOD R12, R12, 3         ; R12 = pattern 0, 1 or 2
        MOD R13, R10, R11       ; R13 = time inside the pattern
        JLT R13, 40, mc_out     ; a short breath between patterns
        JEQ R12, 1, mc_spiral
        JEQ R12, 2, mc_rings
        MUL R1, stage, 6        ; pattern 0: aimed fans
        SUB R1, 46, R1
        MOD R0, R13, R1
        JNE R0, 0, mc_out
        MOV R0, boss_x
        ADD R1, boss_y, 256
        JSR aim
        JSR bullet_speed
        ADD R3, R3, 6
        MOV R4, 3
        MOV R9, stage
        JSR fan
        SYS sfx, "zap"
        RTS
mc_spiral:                      ; pattern 1: a spinning spiral
        SUB R1, 7, stage
        MOD R0, R13, R1
        JNE R0, 0, mc_out
        ADD R0, spin, 1
        JLT stage, 3, mc_spin
        MOD R1, boss_t, 720     ; the last core turns back and forth
        JLT R1, 360, mc_spin
        SUB R0, spin, 1
mc_spin: MOV spin, R0
        MOV R0, boss_x
        ADD R1, boss_y, 64
        MOV R2, spin
        JSR bullet_speed
        SUB R3, R3, 4
        MOV R4, 4
        MOV R9, 16              ; 2 arms
        JLT stage, 2, mc_arms
        MOV R9, 8               ; 4 arms
mc_arms: JSR ring
        RTS
mc_rings:                       ; pattern 2: rings, and later aimed shots
        MUL R1, stage, 10
        SUB R1, 72, R1
        MOD R0, R13, R1
        JNE R0, 0, mc_aimed
        ADD R2, spin, 1         ; every other ring is turned half a step
        MOV spin, R2
        MOD R2, R2, 2
        MOV R0, boss_x
        ADD R1, boss_y, 64
        JSR bullet_speed
        SUB R3, R3, 2
        MOV R4, 4
        MOV R9, 2
        JSR ring
        SYS sfx, "ring"
mc_aimed:
        JLT stage, 2, mc_out
        MOD R0, R13, 30
        JNE R0, 15, mc_out
        MOV R0, boss_x
        ADD R1, boss_y, 256
        JSR aim
        JSR bullet_speed
        ADD R3, R3, 10
        MOV R4, 3
        JSR spawn_bullet
        RTS

; core_down: the core explodes and the stage is clear.
core_down:
        JZ boss_on, cd_out
        MOV boss_on, 0
        MOV boss_hp, 0
        JSR clear_bullets
        MOV R27, 0
cd_loop: JSR rnd                ; explosions all over the core
        MOD R0, R30, 640
        ADD R0, R0, boss_x
        SUB R0, R0, 320
        JSR rnd
        MOD R1, R30, 640
        ADD R1, R1, boss_y
        SUB R1, R1, 320
        MOV R2, 12
        MOV R3, 10
        JSR burst
        ADD R27, R27, 1
        JLT R27, 6, cd_loop
        MUL R0, stage, 5000
        ADD R0, score, R0
        MOV score, R0
        MOV shake, 40
        MOV flash, 10
        MOV phase, 3
        MOV ptimer, 240
        MOV invul, 240
        SYS sfx, "bigboom"
        SYS music, "-"
cd_out: RTS

; ---------------------------------------------------------------------
; You. hit_player loses a life; game_over and victory end the run.
; ---------------------------------------------------------------------
hit_player:
        JNZ dead, hp_out
        JNZ invul, hp_out
        SUB R0, lives, 1
        MOV lives, R0
        MOV dead, 100
        MOV bombs, 3
        MOV shake, 30
        SYS sfx, "bigboom"
        JLE power, 1, hp_burst
        SUB R0, power, 1
        MOV power, R0
hp_burst: MUL R0, px, 16
        MUL R1, py, 16
        MOV R2, 24
        MOV R3, 12
        JSR burst
        JSR clear_bullets       ; a moment of mercy
hp_out: RTS

game_over:
        MOV state, 2
        MOV ptimer, 0
        SYS music, "-"
        JSR keep_best
        RTS

victory:
        MOV state, 3
        MOV ptimer, 0
        CALL R0, load, "wins", 0
        ADD R0, R0, 1
        SYS save, "wins", R0
        JSR keep_best
        RTS

keep_best:
        JLE score, hi, kb_out
        MOV hi, score
        MOV newhi, 1
        SYS save, "hi", score
kb_out: RTS

; ---------------------------------------------------------------------
; Capsules (power) and sparks (explosions).
; ---------------------------------------------------------------------
; spawn_capsule: R0 x, R1 y (subpixels).
spawn_capsule:
        MOV R5, 0
sc_find: ADD R6, R5, 5020
        LOAD R7, R6
        JZ R7, sc_put
        ADD R5, R5, 1
        JLT R5, 8, sc_find
        RTS
sc_put: STORE R6, 1
        ADD R6, R5, 5000
        STORE R6, R0
        ADD R6, R5, 5010
        STORE R6, R1
        RTS

move_capsules:
        MOV R10, 0
mcap_loop: ADD R11, R10, 5020
        LOAD R0, R11
        JZ R0, mcap_next
        ADD R1, R10, 5010
        LOAD R2, R1
        ADD R2, R2, 10          ; drift down slowly
        STORE R1, R2
        JGT R2, 3000, mcap_off
        JNZ dead, mcap_next
        ADD R1, R10, 5000
        LOAD R1, R1
        MUL R3, px, 16
        SUB R1, R1, R3
        JLT R1, -224, mcap_next
        JGT R1, 224, mcap_next
        MUL R3, py, 16
        SUB R1, R2, R3
        JLT R1, -224, mcap_next
        JGT R1, 224, mcap_next
        STORE R11, 0            ; picked up
        ADD R0, score, 1000
        MOV score, R0
        SYS sfx, "power"
        MOV msg_t, 90
        JGE power, 3, mcap_bomb
        ADD R0, power, 1
        MOV power, R0
        MOV msg, "power"
        JMP mcap_next
mcap_bomb: MOV msg, "bombup"
        JGE bombs, 6, mcap_next
        ADD R0, bombs, 1
        MOV bombs, R0
        JMP mcap_next
mcap_off: STORE R11, 0
mcap_next: ADD R10, R10, 1
        JLT R10, 8, mcap_loop
        RTS

; spawn_spark: R0 x, R1 y, R2 vx, R3 vy (subpixels), R4 colour.
spawn_spark:
        MOV R5, 0
ss_find: ADD R6, R5, 4400
        LOAD R7, R6
        JZ R7, ss_put
        ADD R5, R5, 1
        JLT R5, 80, ss_find
        RTS
ss_put: MOD R7, seed, 16
        ADD R7, R7, 14
        STORE R6, R7            ; life 14..29 frames
        ADD R6, R5, 4000
        STORE R6, R0
        ADD R6, R5, 4100
        STORE R6, R1
        ADD R6, R5, 4200
        STORE R6, R2
        ADD R6, R5, 4300
        STORE R6, R3
        ADD R6, R5, 4500
        STORE R6, R4
        RTS

; burst: R0 x, R1 y, R2 sparks, R3 colour. One blast plus flying sparks.
burst:  MOV R16, R0
        MOV R17, R1
        MOV R18, R2
        MOV R19, R3
        MOV R5, 0               ; the blast cloud
bu_find: ADD R6, R5, 5140
        LOAD R7, R6
        JZ R7, bu_put
        ADD R5, R5, 1
        JLT R5, 16, bu_find
        JMP bu_sparks
bu_put: STORE R6, 1
        ADD R6, R5, 5100
        STORE R6, R16
        ADD R6, R5, 5120
        STORE R6, R17
bu_sparks: JSR rnd
        MOD R2, R30, 81
        SUB R2, R2, 40
        JSR rnd
        MOD R3, R30, 81
        SUB R3, R3, 40
        MOV R0, R16
        MOV R1, R17
        MOD R4, R18, 2          ; every other spark is yellow
        MUL R4, R4, R19
        JNZ R4, bu_col
        MOV R4, 10
bu_col: JSR spawn_spark
        SUB R18, R18, 1
        JGT R18, 0, bu_sparks
        RTS

move_sparks:
        MOV R10, 0
ms_loop: ADD R11, R10, 4400
        LOAD R0, R11
        JZ R0, ms_next
        SUB R0, R0, 1
        STORE R11, R0
        ADD R1, R10, 4000
        LOAD R2, R1
        ADD R3, R10, 4200
        LOAD R3, R3
        ADD R2, R2, R3
        STORE R1, R2
        ADD R1, R10, 4100
        LOAD R2, R1
        ADD R3, R10, 4300
        LOAD R3, R3
        ADD R2, R2, R3
        STORE R1, R2
ms_next: ADD R10, R10, 1
        JLT R10, 80, ms_loop
        MOV R10, 0              ; blasts grow old
ms_bl:  ADD R11, R10, 5140
        LOAD R0, R11
        JZ R0, ms_blnext
        ADD R0, R0, 1
        JLT R0, 20, ms_blkeep
        MOV R0, 0
ms_blkeep: STORE R11, R0
ms_blnext: ADD R10, R10, 1
        JLT R10, 16, ms_bl
        RTS

; ---------------------------------------------------------------------
; scroll_sky: three layers of stars, rocks and a far planet move at
; different speeds - that is parallax, and it makes space feel deep.
; ---------------------------------------------------------------------
scroll_sky:
        MOV R10, 0
sk_loop: ADD R1, R10, 200
        LOAD R2, R1             ; layer 0, 1, 2
        ADD R2, R2, 1
        MUL R2, R2, R2
        MUL R2, R2, 6           ; speed 6, 24, 54 subpixels
        ADD R1, R10, 100
        LOAD R3, R1
        ADD R3, R3, R2
        JLT R3, 2880, sk_keep
        SUB R3, R3, 2880
        JSR rnd
        MOD R4, R30, 320
        STORE R10, R4
sk_keep: STORE R1, R3
        ADD R10, R10, 1
        JLT R10, 64, sk_loop
        MOV R10, 0
sk_rock: ADD R1, R10, 310
        LOAD R3, R1
        ADD R3, R3, 40
        JLT R3, 3200, sk_rkeep
        MOV R3, -320
        JSR rnd
        MOD R4, R30, 300
        ADD R2, R10, 300
        STORE R2, R4
sk_rkeep: STORE R1, R3
        ADD R10, R10, 1
        JLT R10, 6, sk_rock
        ADD R0, planet, 3
        JLT R0, 4800, sk_pkeep
        MOV R0, -1600
sk_pkeep: MOV planet, R0
        RTS

; ---------------------------------------------------------------------
; Drawing.
; ---------------------------------------------------------------------
; draw_sky: R20, R21 = shake offset.
draw_sky:
        ADD R0, stage, 6200
        LOAD R0, R0
        SYS cls, R0
        IDIV R1, planet, 16     ; the planet, far away
        ADD R1, R1, R21
        ADD R0, stage, 6210
        LOAD R2, R0
        MUL R3, stage, 70
        ADD R3, R3, 20
        ADD R3, R3, R20
        SYS circfill, R3, R1, 46, R2
        SUB R4, R3, 10
        SUB R5, R1, 12
        ADD R0, stage, 6200
        LOAD R0, R0
        SYS circfill, R4, R5, 30, R0
        MOV R10, 0              ; stars
ds_star: LOAD R1, R10
        ADD R1, R1, R20
        ADD R2, R10, 100
        LOAD R2, R2
        IDIV R2, R2, 16
        ADD R2, R2, R21
        ADD R3, R10, 200
        LOAD R3, R3
        JEQ R3, 2, ds_near
        ADD R4, R3, 5           ; colour 5 far, 6 middle
        SYS pset, R1, R2, R4
        JMP ds_snext
ds_near: SUB R4, R2, 3          ; near stars streak
        SYS line, R1, R4, R1, R2, 7
ds_snext: ADD R10, R10, 1
        JLT R10, 64, ds_star
        MOV R10, 0              ; rocks
ds_rock: ADD R1, R10, 300
        LOAD R1, R1
        ADD R1, R1, R20
        ADD R2, R10, 310
        LOAD R2, R2
        IDIV R2, R2, 16
        ADD R2, R2, R21
        ADD R3, R10, 320
        LOAD R3, R3
        SYS spr, R3, R1, R2
        ADD R10, R10, 1
        JLT R10, 6, ds_rock
        RTS

; draw_play: the whole picture of a frame of play.
draw_play:
        MOV R20, 0
        MOV R21, 0
        JZ shake, dp_sky
        IDIV R1, shake, 4       ; shake: a random offset that shrinks
        ADD R1, R1, 1
        MUL R2, R1, 2
        ADD R2, R2, 1
        JSR rnd
        MOD R20, R30, R2
        SUB R20, R20, R1
        JSR rnd
        MOD R21, R30, R2
        SUB R21, R21, R1
dp_sky: JSR draw_sky
        MOV R10, 0              ; capsules
dp_cap: ADD R0, R10, 5020
        LOAD R0, R0
        JZ R0, dp_capn
        ADD R1, R10, 5000
        LOAD R1, R1
        IDIV R1, R1, 16
        ADD R1, R1, R20
        SUB R1, R1, 8
        ADD R2, R10, 5010
        LOAD R2, R2
        IDIV R2, R2, 16
        ADD R2, R2, R21
        SUB R2, R2, 8
        SYS spr, 5, R1, R2
dp_capn: ADD R10, R10, 1
        JLT R10, 8, dp_cap
        MOV R10, 0              ; enemies
dp_en:  ADD R0, R10, 2500
        LOAD R11, R0
        JZ R11, dp_enn
        ADD R1, R10, 2000
        LOAD R1, R1
        IDIV R1, R1, 16
        ADD R1, R1, R20
        SUB R1, R1, 8
        ADD R2, R10, 2100
        LOAD R2, R2
        IDIV R2, R2, 16
        ADD R2, R2, R21
        SUB R2, R2, 8
        ADD R3, R10, 2700
        LOAD R3, R3
        MUL R0, R11, 2          ; sprite 8 + 2 * (kind - 1), two frames
        ADD R0, R0, 6
        IDIV R4, tick, 8
        MOD R4, R4, 2
        ADD R0, R0, R4
        JZ R3, dp_endraw
        MOD R4, R3, 2           ; flicker when hit
        JZ R4, dp_enn
dp_endraw: SYS spr, R0, R1, R2
dp_enn: ADD R10, R10, 1
        JLT R10, 24, dp_en
        JSR draw_core
        MOV R10, 0              ; your bolts
dp_bolt: ADD R0, R10, 1300
        LOAD R0, R0
        JZ R0, dp_boltn
        ADD R1, R10, 1000
        LOAD R1, R1
        IDIV R1, R1, 16
        ADD R1, R1, R20
        SUB R1, R1, 8
        ADD R2, R10, 1100
        LOAD R2, R2
        IDIV R2, R2, 16
        ADD R2, R2, R21
        SUB R2, R2, 8
        SYS spr, 2, R1, R2
dp_boltn: ADD R10, R10, 1
        JLT R10, 40, dp_bolt
        JNZ dead, dp_noship     ; you (blinking while safe)
        MOD R0, invul, 4
        JGE R0, 2, dp_noship
        SUB R1, px, 8
        ADD R1, R1, R20
        SUB R2, py, 8
        ADD R2, R2, R21
        IDIV R0, tick, 4
        MOD R0, R0, 2
        SYS spr, R0, R1, R2
dp_noship:
        MOV R10, 0              ; sparks
dp_sp:  ADD R0, R10, 4400
        LOAD R3, R0
        JZ R3, dp_spn
        ADD R1, R10, 4000
        LOAD R1, R1
        IDIV R1, R1, 16
        ADD R1, R1, R20
        ADD R2, R10, 4100
        LOAD R2, R2
        IDIV R2, R2, 16
        ADD R2, R2, R21
        ADD R4, R10, 4500
        LOAD R4, R4
        JLT R3, 10, dp_spsmall
        SYS rectfill, R1, R2, 2, 2, R4
        JMP dp_spn
dp_spsmall: SYS pset, R1, R2, R4
dp_spn: ADD R10, R10, 1
        JLT R10, 80, dp_sp
        MOV R10, 0              ; blasts
dp_bl:  ADD R0, R10, 5140
        LOAD R3, R0
        JZ R3, dp_bln
        ADD R1, R10, 5100
        LOAD R1, R1
        IDIV R1, R1, 16
        ADD R1, R1, R20
        SUB R1, R1, 8
        ADD R2, R10, 5120
        LOAD R2, R2
        IDIV R2, R2, 16
        ADD R2, R2, R21
        SUB R2, R2, 8
        IDIV R3, R3, 5
        ADD R3, R3, 16
        SYS spr, R3, R1, R2
dp_bln: ADD R10, R10, 1
        JLT R10, 16, dp_bl
        MOV R10, 0              ; enemy bullets go on top: they matter most
dp_bul: ADD R0, R10, 3800
        LOAD R0, R0
        JZ R0, dp_buln
        ADD R1, R10, 3000
        LOAD R1, R1
        IDIV R1, R1, 16
        ADD R1, R1, R20
        SUB R1, R1, 8
        ADD R2, R10, 3200
        LOAD R2, R2
        IDIV R2, R2, 16
        ADD R2, R2, R21
        SUB R2, R2, 8
        SYS spr, R0, R1, R2
dp_buln: ADD R10, R10, 1
        JLT R10, 120, dp_bul
        JLT flash, 12, dp_hud   ; the bomb's white flash
        SYS rectfill, 0, 0, 320, 180, 7
dp_hud: JSR draw_hud
        RTS

; draw_core: the stage's core, flashing white when hit.
draw_core:
        JZ boss_on, dc_out
        IDIV R1, boss_x, 16
        ADD R1, R1, R20
        SUB R1, R1, 24
        IDIV R2, boss_y, 16
        ADD R2, R2, R21
        SUB R2, R2, 24
        MOV R0, 24              ; sprites 24, 27, 48
        JEQ stage, 1, dc_draw
        MOV R0, 27
        JEQ stage, 2, dc_draw
        MOV R0, 48
dc_draw: SYS spr, R0, R1, R2, 0, 3, 3
        JZ boss_hit, dc_out
        ADD R1, R1, 24
        ADD R2, R2, 26
        SYS circ, R1, R2, 8, 7
dc_out: RTS

; center: R0 text, R1 y, R2 colour. Writes the text in the middle.
center: PUSH R0
        PUSH R1
        PUSH R2
        CALL R3, text, R0, -999, -999, 0
        POP R2
        POP R1
        POP R0
        IDIV R3, R3, 2
        SUB R3, 160, R3
        SYS text, R0, R3, R1, R2
        RTS

; number: R0 value, R1 x, R2 y, R3 colour.
number: CALL R0, str, R0
        SYS text, R0, R1, R2, R3
        RTS

draw_hud:
        SYS rectfill, 0, 0, 320, 11, 0
        SYS line, 0, 11, 319, 11, 1
        CALL R0, tr, "score"
        CALL R1, text, R0, 4, 2, 6
        ADD R1, R1, 8
        MOV R0, score
        MOV R2, 2
        MOV R3, 7
        JSR number
        CALL R0, tr, "hi"
        CALL R1, text, R0, 120, 2, 6
        ADD R1, R1, 126
        MOV R0, hi
        MOV R2, 2
        MOV R3, 10
        JSR number
        MOV R10, 0              ; lives
dh_life: JGE R10, lives, dh_bombs
        MUL R1, R10, 9
        ADD R1, R1, 216
        SYS spr, 7, R1, 2
        ADD R10, R10, 1
        JLT R10, 5, dh_life
dh_bombs: MOV R10, 0            ; bombs
dh_bomb: JGE R10, bombs, dh_power
        MUL R1, R10, 9
        ADD R1, R1, 252
        SYS spr, 6, R1, 2
        ADD R10, R10, 1
        JLT R10, 6, dh_bomb
dh_power: MOV R10, 0            ; power pips
dh_pow: MUL R1, R10, 4
        ADD R1, R1, 306
        MOV R2, 5
        JGE R10, power, dh_powc
        MOV R2, 10
dh_powc: SYS rectfill, R1, 3, 3, 6, R2
        ADD R10, R10, 1
        JLT R10, 3, dh_pow
        JZ boss_on, dh_banner   ; the core's health bar
        SYS rect, 59, 14, 202, 6, 6
        MUL R1, boss_hp, 200
        IDIV R1, R1, boss_max
        MOV R2, 8
        JLT boss_hit, 3, dh_bar
        MOV R2, 14
dh_bar: SYS rectfill, 60, 15, R1, 4, R2
        JGE boss_t, 120, dh_banner
        CALL R0, tr, "core1"
        JEQ stage, 1, dh_name
        CALL R0, tr, "core2"
        JEQ stage, 2, dh_name
        CALL R0, tr, "core3"
dh_name: MOV R1, 24
        MOV R2, 9
        JSR center
dh_banner:
        JZ banner, dh_warn
        CALL R0, tr, "stage"
        CALL R1, text, R0, 128, 70, 10
        ADD R1, R1, 136
        MOV R0, stage
        MOV R2, 70
        MOV R3, 10
        JSR number
        CALL R0, tr, "stage1"
        JEQ stage, 1, dh_sname
        CALL R0, tr, "stage2"
        JEQ stage, 2, dh_sname
        CALL R0, tr, "stage3"
dh_sname: MOV R1, 84
        MOV R2, 7
        JSR center
dh_warn: JNE phase, 1, dh_clear
        IDIV R0, tick, 10       ; a blinking warning
        MOD R0, R0, 2
        JZ R0, dh_clear
        SYS rectfill, 0, 76, 320, 14, 53
        CALL R0, tr, "warning"
        MOV R1, 79
        MOV R2, 7
        JSR center
dh_clear: JNE phase, 3, dh_msg
        JGT ptimer, 200, dh_msg
        CALL R0, tr, "clear"
        MOV R1, 80
        MOV R2, 10
        JSR center
dh_msg: JZ msg_t, dh_pause
        CALL R0, tr, msg
        MOV R1, 140
        MOV R2, 10
        JSR center
dh_pause: JZ paused, dh_out
        CALL R0, tr, "paused"
        MOV R1, 86
        MOV R2, 7
        JSR center
dh_out: RTS

; ---------------------------------------------------------------------
; title_screen and end_screen
; ---------------------------------------------------------------------
title_screen:
        JSR scroll_sky
        JSR rnd                 ; every frame on the title stirs the dice
        MOV R20, 0
        MOV R21, 0
        JSR draw_sky
        SYS spr, 24, 14, 116, 0, 3, 3
        SYS spr, 48, 258, 116, 0, 3, 3
        IDIV R0, tick, 4
        MOD R0, R0, 2
        SYS spr, R0, 152, 100
        CALL R0, tr, "title"
        MOV R1, 25
        MOV R2, 0
        JSR center
        CALL R0, tr, "title"
        MOV R1, 24
        MOV R2, 10
        JSR center
        CALL R0, tr, "tagline"
        MOV R1, 40
        MOV R2, 7
        JSR center
        CALL R0, tr, "keys1"
        MOV R1, 66
        MOV R2, 6
        JSR center
        CALL R0, tr, "keys2"
        MOV R1, 78
        MOV R2, 6
        JSR center
        CALL R0, tr, "hi"
        CALL R1, text, R0, 128, 128, 6
        ADD R1, R1, 134
        MOV R0, hi
        MOV R2, 128
        MOV R3, 10
        JSR number
        IDIV R0, tick, 20
        MOD R0, R0, 2
        JZ R0, ts_keys
        CALL R0, tr, "start"
        MOV R1, 150
        MOV R2, 7
        JSR center
ts_keys: CALL R0, btnp, 4
        JNZ R0, ts_go
        CALL R0, btnp, 8
        JZ R0, ts_out
ts_go:  JSR new_game
ts_out: RTS

end_screen:
        ADD R0, ptimer, 1
        MOV ptimer, R0
        JSR scroll_sky
        JSR move_sparks
        MOV R20, 0
        MOV R21, 0
        JSR draw_sky
        SYS rectfill, 40, 40, 240, 100, 0
        SYS rect, 40, 40, 240, 100, 9
        JEQ state, 3, es_won
        CALL R0, tr, "over"
        MOV R1, 54
        MOV R2, 8
        JSR center
        JMP es_score
es_won: CALL R0, tr, "won1"
        MOV R1, 50
        MOV R2, 10
        JSR center
        CALL R0, tr, "won2"
        MOV R1, 62
        MOV R2, 7
        JSR center
es_score: CALL R0, tr, "score"
        CALL R1, text, R0, 110, 82, 6
        ADD R1, R1, 118
        MOV R0, score
        MOV R2, 82
        MOV R3, 7
        JSR number
        JZ newhi, es_again
        CALL R0, tr, "newhi"
        MOV R1, 98
        MOV R2, 10
        JSR center
es_again: JLT ptimer, 90, es_out
        CALL R0, tr, "again"
        MOV R1, 122
        MOV R2, 6
        JSR center
        CALL R0, btnp, 4
        JZ R0, es_out
        MOV state, 0
        MOV tick, 0
es_out: RTS
