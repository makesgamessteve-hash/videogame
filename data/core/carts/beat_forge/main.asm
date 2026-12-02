; =====================================================================
;  BEAT FORGE - a rhythm game for the KITE-32, in assembler
; =====================================================================
;  Notes fall down four lanes onto the anvil line. Press the lane's
;  button as a note lands: LEFT DOWN UP RIGHT (or A B C D). Hold long
;  notes until their tail passes. Five songs, each with an easy and a
;  hard chart. Clear a song to unlock the next; clear all five to win.
;
;  Keeping time
;  ------------
;  The KITE plays music 60 frames a second, and a song step (a 16th
;  note) lasts 900 / bpm frames. Every song here picks a bpm where that
;  is a whole number (the table "songk"), so step s sounds exactly
;  s * k frames after the frame that called music(). The game counts
;  those frames in "songf" and never asks a clock: it stays frame-exact.
;  "now" = songf - ofs is the moment the player hears; ofs is the
;  calibration offset (positive when the sound reaches you late).
;
;  Charts
;  ------
;  Each chart is text below the CHARTS marker, one letter per step:
;  '.' rest, 'a'..'o' tap (a lane mask: 1 LEFT, 2 DOWN, 4 UP, 8 RIGHT),
;  'A'..'O' a hold that starts there, '-' the hold goes on. They are
;  made by tools/carts/beat_forge.py from the songs' own melodies.
;  chart_line turns the text into the note tables.
;
;  Register rules
;  --------------
;  R0-R9    arguments and scratch: any JSR may change them
;  R10-R15  loop counters of the big jobs
;  R16-R19  used by spawn_sparks
;  R30      the answer of rnd (0..32767)
;
;  RAM map
;  -------
;  lanes      glow 9000-9003  flash 9010-9013  pressed 9030-9033
;             held 9040-9043  button 9050-9053 holding 9060-9063 (-1 none)
;             x 9070-9073     colour 9080-9083
;  embers     x 9100-9123     y 9130-9153 (subpx)  speed 9160-9183
;  sparks     x 9200-9231     y 9240-9271 (subpx)  vx 9280-9311
;             vy 9320-9351    life 9360-9391       colour 9400-9431
;  bests      grade 9500-9509 score 9520-9529 (chart = song * 2 + level)
;  songs      k 9540-9544     steps 9550-9554
;  notes      time 22000-23999 (frames)   lane 24000-25999
;             hold 26000-27999 (frames, 0 = tap)
;             state 28000-29999 (0 waiting, 1 held down, 2 done, 3 missed)

; ---------------------------------------------------------------------
; Boot
; ---------------------------------------------------------------------
        MOV seed, 7
        MOV grades, "-FDCBAS"   ; grade 1 F (failed) .. 6 S
        JSR init_tables
        CALL R0, load, "unlocked", 1
        MOV unlocked, R0
        CALL R0, load, "ofs", 0
        MOV ofs, R0
        CALL R0, load, "won", 0
        MOV won, R0
        MOV R10, 0              ; the best grade and score of every chart
bl_loop: CALL R1, str, R10
        ADD R2, "g", R1
        CALL R3, load, R2, 0
        ADD R4, R10, 9500
        STORE R4, R3
        ADD R2, "s", R1
        CALL R3, load, R2, 0
        ADD R4, R10, 9520
        STORE R4, R3
        ADD R10, R10, 1
        JLT R10, 10, bl_loop
        MOV tick, 0
        MOV state, 0            ; 0 title, 1 song list, 2 calibration, 3 playing, 4 results, 5 the end
        MOV sel, 0
        MOV diff, 0
        MOV pulse, 0
        MOV bgflash, 0
        MOV nnotes, 0
        MOV head, 0
        MOV now, 0
        MOV paused, 0

main:   ADD R0, tick, 1
        MOV tick, R0
        JSR read_lanes
        JSR move_embers
        JSR move_sparks
        JEQ state, 3, m_play
        JEQ state, 0, m_title
        JEQ state, 1, m_select
        JEQ state, 2, m_calib
        JEQ state, 4, m_results
        JSR ending
        JMP m_done
m_title: JSR title
        JMP m_done
m_select: JSR song_list
        JMP m_done
m_calib: JSR calibrate
        JMP m_done
m_results: JSR results
        JMP m_done
m_play: JSR play_frame
m_done: FRAME
        JMP main

; ---------------------------------------------------------------------
; init_tables: lane buttons, places and colours; song speeds; embers.
; ---------------------------------------------------------------------
init_tables:
        STORE 9050, 0           ; LEFT
        STORE 9051, 3           ; DOWN
        STORE 9052, 2           ; UP
        STORE 9053, 1           ; RIGHT
        STORE 9080, 14
        STORE 9081, 12
        STORE 9082, 11
        STORE 9083, 9
        MOV R0, 0
it_lane: MUL R1, R0, 28
        ADD R1, R1, 106
        ADD R2, R0, 9070
        STORE R2, R1
        ADD R2, R0, 9060
        STORE R2, -1
        ADD R0, R0, 1
        JLT R0, 4, it_lane
        STORE 9540, 8           ; frames per step: 112.5, 128.6, 150, 150 and 180 bpm
        STORE 9541, 7
        STORE 9542, 6
        STORE 9543, 6
        STORE 9544, 5
        STORE 9550, 704         ; steps in each song
        STORE 9551, 832
        STORE 9552, 960
        STORE 9553, 960
        STORE 9554, 1152
        MOV R10, 0
it_ember: JSR rnd
        MOD R1, R30, 320
        ADD R2, R10, 9100
        STORE R2, R1
        JSR rnd
        MOD R1, R30, 2880
        ADD R2, R10, 9130
        STORE R2, R1
        JSR rnd
        MOD R1, R30, 12
        ADD R1, R1, 6
        ADD R2, R10, 9160
        STORE R2, R1
        ADD R10, R10, 1
        JLT R10, 24, it_ember
        RTS

; rnd: R30 = a random number 0..32767 (multiply, add, keep the remainder).
rnd:    MUL R30, seed, 1103515245
        ADD R30, R30, 12345
        MOD R30, R30, 2147483648
        MOV seed, R30
        IDIV R30, R30, 65536
        RTS

; song_name: R0 song number -> R0 the song's name in cart.json
song_name:
        JEQ R0, 0, sn_0
        JEQ R0, 1, sn_1
        JEQ R0, 2, sn_2
        JEQ R0, 3, sn_3
        MOV R0, "molten"
        RTS
sn_0:   MOV R0, "spark"
        RTS
sn_1:   MOV R0, "pulse"
        RTS
sn_2:   MOV R0, "anvil"
        RTS
sn_3:   MOV R0, "bellows"
        RTS

; preview: play the chosen song in the song list
preview: MOV R0, sel
        JSR song_name
        SYS music, R0
        RTS

; ---------------------------------------------------------------------
; read_lanes: pressed (just now) and held, for each lane, from the
; arrow or the letter button of that lane.
; ---------------------------------------------------------------------
read_lanes:
        MOV R10, 0
rl_loop: ADD R1, R10, 9050
        LOAD R1, R1
        ADD R3, R10, 4
        MOV R5, 0
        CALL R2, btnp, R1
        JZ R2, rl_a
        MOV R5, 1
rl_a:   CALL R2, btnp, R3
        JZ R2, rl_b
        MOV R5, 1
rl_b:   ADD R6, R10, 9030
        STORE R6, R5
        MOV R5, 0
        CALL R2, btn, R1
        JZ R2, rl_c
        MOV R5, 1
rl_c:   CALL R2, btn, R3
        JZ R2, rl_d
        MOV R5, 1
rl_d:   ADD R6, R10, 9040
        STORE R6, R5
        ADD R10, R10, 1
        JLT R10, 4, rl_loop
        RTS

; ---------------------------------------------------------------------
; Title screen
; ---------------------------------------------------------------------
title:  MOD R0, tick, 30        ; a slow heartbeat without music
        MUL R0, R0, -1
        ADD R0, R0, 6
        JGE R0, 0, ti_p
        MOV R0, 0
ti_p:   MOV pulse, R0
        CALL R0, btnp, 4
        CALL R1, btnp, 8
        JNZ R1, ti_go
        JZ R0, ti_draw
ti_go:  SYS sfx, "blip"
        MOV state, 1
        JSR preview
ti_draw: JSR draw_bg
        SYS spr, 16, 144, 14, 0, 2, 2
        MOD R0, tick, 60        ; the hammer swings on the beat
        JGE R0, 8, ti_up
        SYS spr, 18, 166, -6, 0, 2, 2
        SYS circ, 160, 22, R0, 10
        JMP ti_text
ti_up:  SYS spr, 18, 172, -12, 0, 2, 2
ti_text: MUL R0, pulse, 2        ; the logo, stretched 4 times, swells on the beat
        ADD R1, R0, 248         ; width
        IDIV R3, R1, 2
        SUB R3, 160, R3         ; x
        IDIV R4, R0, 2
        SUB R4, 50, R4          ; y
        ADD R5, R0, 27          ; height
        SYS sspr, 64, 32, 62, 9, R3, R4, R1, R5
        CALL R0, tr, "tagline"
        MOV R1, 86
        MOV R2, 7
        JSR center
        CALL R0, tr, "keys1"
        MOV R1, 104
        MOV R2, 6
        JSR center
        CALL R0, tr, "keys2"
        MOV R1, 114
        MOV R2, 6
        JSR center
        CALL R0, tr, "keys3"
        MOV R1, 124
        MOV R2, 6
        JSR center
        CALL R0, tr, "forged"
        SUB R1, unlocked, 1
        ADD R1, R1, won
        CALL R1, str, R1
        ADD R0, R0, "  "
        ADD R0, R0, R1
        ADD R0, R0, "/5"
        MOV R1, 140
        MOV R2, 13
        JSR center
        MOD R0, tick, 60
        JGE R0, 40, ti_out
        CALL R0, tr, "press"
        MOV R1, 156
        MOV R2, 10
        JSR center
ti_out: RTS

; ---------------------------------------------------------------------
; Song list
; ---------------------------------------------------------------------
song_list:
        MOD R0, tick, 30
        MUL R0, R0, -1
        ADD R0, R0, 4
        JGE R0, 0, sl_p
        MOV R0, 0
sl_p:   MOV pulse, R0
        CALL R0, btnp, 2        ; UP
        JZ R0, sl_down
        JLE sel, 0, sl_down
        SUB R0, sel, 1
        MOV sel, R0
        SYS sfx, "blip"
        JSR preview
sl_down: CALL R0, btnp, 3       ; DOWN
        JZ R0, sl_lr
        JGE sel, 4, sl_lr
        ADD R0, sel, 1
        MOV sel, R0
        SYS sfx, "blip"
        JSR preview
sl_lr:  CALL R0, btnp, 0
        CALL R1, btnp, 1
        JNZ R0, sl_flip
        JZ R1, sl_keys
sl_flip: SUB R0, 1, diff
        MOV diff, R0
        SYS sfx, "blip"
sl_keys: CALL R0, btnp, 6       ; C: calibration
        JZ R0, sl_b
        SYS music
        MOV state, 2
        MOV cal_t, 0
        MOV cal_n, 0
        MOV cal_sum, 0
        MOV cal_last, 99
        RTS
sl_b:   CALL R0, btnp, 5        ; B: back to the title
        JZ R0, sl_a
        SYS music
        MOV state, 0
        RTS
sl_a:   CALL R0, btnp, 4        ; A: play, if the song is open
        CALL R1, btnp, 8
        JNZ R1, sl_try
        JZ R0, sl_draw
sl_try: JGE sel, unlocked, sl_draw
        JSR start_song
        RTS
sl_draw: JSR draw_bg
        CALL R0, tr, "select"
        MOV R1, 6
        MOV R2, 10
        JSR center
        MOV R10, 0
sl_row: MUL R11, R10, 22        ; R11: the row's top
        ADD R11, R11, 20
        JNE R10, sel, sl_plain
        MOD R0, tick, 20
        IDIV R0, R0, 10
        ADD R0, R0, 1
        SYS rectfill, 24, R11, 272, 20, R0
        SYS rect, 24, R11, 272, 20, 9
        JMP sl_name
sl_plain: SYS rectfill, 24, R11, 272, 20, 17
sl_name: ADD R12, R11, 2
        ADD R13, R11, 11
        CALL R1, str, R10
        ADD R1, "song", R1
        CALL R0, tr, R1
        JGE R10, unlocked, sl_locked
        SYS text, R0, 32, R12, 7
        ADD R0, R10, 9540       ; tempo: 900 / k
        LOAD R0, R0
        DIV R0, 900, R0
        CALL R0, round, R0
        CALL R0, str, R0
        ADD R0, R0, " BPM"
        SYS text, R0, 32, R13, 13
        CALL R0, tr, "easy"     ; the best grade on each level
        SYS text, R0, 156, R12, 11
        MUL R2, R10, 2
        ADD R2, R2, 9500
        LOAD R2, R2
        GETI R0, grades, R2
        SYS text, R0, 210, R12, 10
        CALL R0, tr, "hard"
        SYS text, R0, 156, R13, 8
        MUL R2, R10, 2
        ADD R2, R2, 9501
        LOAD R2, R2
        GETI R0, grades, R2
        SYS text, R0, 210, R13, 10
        CALL R0, tr, "best"     ; and the best score of the chosen level
        SYS text, R0, 236, R12, 6
        MUL R2, R10, 2
        ADD R2, R2, diff
        ADD R2, R2, 9520
        LOAD R0, R2
        CALL R0, str, R0
        SYS text, R0, 236, R13, 7
        JMP sl_next
sl_locked: SYS text, R0, 32, R12, 5
        CALL R0, tr, "locked"
        SYS text, R0, 32, R13, 5
sl_next: ADD R10, R10, 1
        JLT R10, 5, sl_row
        CALL R0, tr, "easy"     ; the level picker
        MOV R1, 9
        JZ diff, sl_lv
        CALL R0, tr, "hard"
        MOV R1, 8
sl_lv:  ADD R0, "<  ", R0
        ADD R0, R0, "  >"
        MOV R2, R1
        MOV R1, 134
        JSR center
        CALL R0, tr, "sel_keys1"
        MOV R1, 150
        MOV R2, 6
        JSR center
        CALL R0, tr, "sel_keys2"
        MOV R1, 162
        MOV R2, 6
        JSR center
        RTS

; ---------------------------------------------------------------------
; Calibration: a click every 30 frames. Press A on the click; the
; average of how late you press becomes the offset.
; ---------------------------------------------------------------------
calibrate:
        ADD R0, cal_t, 1
        MOV cal_t, R0
        MOD R1, R0, 30
        JNZ R1, ca_keys
        SYS sfx, "tick"
ca_keys: MOD R0, cal_t, 30
        MUL R0, R0, -1
        ADD R0, R0, 6
        JGE R0, 0, ca_p
        MOV R0, 0
ca_p:   MOV pulse, R0
        CALL R0, btnp, 4
        JZ R0, ca_lr
        MOD R1, cal_t, 30       ; how far from the nearest click
        JLE R1, 15, ca_d
        SUB R1, R1, 30
ca_d:   MOV cal_last, R1
        JGT R1, 12, ca_lr
        JLT R1, -12, ca_lr
        ADD R2, cal_sum, R1
        MOV cal_sum, R2
        ADD R3, cal_n, 1
        MOV cal_n, R3
        MUL R2, R2, 2           ; offset = the rounded average
        ADD R2, R2, R3
        MUL R3, R3, 2
        IDIV R2, R2, R3
        MOV ofs, R2
ca_lr:  CALL R0, btnp, 0
        JZ R0, ca_right
        JLE ofs, -20, ca_right
        SUB R0, ofs, 1
        MOV ofs, R0
        MOV cal_n, 0
        MOV cal_sum, 0
ca_right: CALL R0, btnp, 1
        JZ R0, ca_b
        JGE ofs, 20, ca_b
        ADD R0, ofs, 1
        MOV ofs, R0
        MOV cal_n, 0
        MOV cal_sum, 0
ca_b:   CALL R0, btnp, 5
        JZ R0, ca_draw
        SYS save, "ofs", ofs
        MOV state, 1
        JSR preview
        RTS
ca_draw: JSR draw_bg
        CALL R0, tr, "calib"
        MOV R1, 10
        MOV R2, 10
        JSR center
        CALL R0, tr, "cal1"
        MOV R1, 26
        MOV R2, 7
        JSR center
        CALL R0, tr, "cal3"
        MOV R1, 36
        MOV R2, 6
        JSR center
        MUL R1, pulse, 3        ; the anvil rings on every click
        ADD R1, R1, 8
        SYS circfill, 160, 76, R1, 53
        SYS circ, 160, 76, R1, 9
        SYS spr, 16, 144, 62, 0, 2, 2
        MOD R1, cal_t, 30       ; a hammer that lands on the anvil on the click
        JLE R1, 15, ca_ham
        SUB R1, 30, R1
ca_ham: MUL R1, R1, 2
        SUB R1, 50, R1
        SYS spr, 18, 166, R1, 0, 2, 2
        CALL R0, tr, "offset"
        CALL R1, str, ofs
        JLT ofs, 0, ca_neg
        ADD R1, "+", R1
ca_neg: ADD R0, R0, "  "
        ADD R0, R0, R1
        ADD R0, R0, " "
        CALL R1, tr, "frames"
        ADD R0, R0, R1
        MOV R1, 112
        MOV R2, 7
        JSR center
        JEQ cal_last, 99, ca_keys2
        CALL R0, tr, "ontime"
        MOV R2, 11
        JLE cal_last, 1, ca_e
        CALL R0, tr, "late"
        MOV R2, 9
        JMP ca_show
ca_e:   JGE cal_last, -1, ca_show
        CALL R0, tr, "early"
        MOV R2, 12
ca_show: MOV R1, 126
        JSR center
ca_keys2: CALL R0, tr, "cal2"
        MOV R1, 160
        MOV R2, 6
        JSR center
        RTS

; ---------------------------------------------------------------------
; start_song: load the chart of song "sel" on level "diff" and reset.
; ---------------------------------------------------------------------
start_song:
        SYS music
        ADD R0, sel, 9540
        LOAD R0, R0
        MOV songk, R0
        MOV R0, sel
        MOV R1, diff
        JSR load_chart
        MOV R0, songk
        ADD R1, sel, 9550
        LOAD R1, R1
        MUL R1, R1, R0
        SUB R2, R1, 1
        MOV mstop, R2           ; stop the music before it would loop
        ADD R1, R1, 40
        MOV endf, R1
        MOV songf, 0
        MOV now, 0
        MOV head, 0
        MOV score, 0
        MOV combo, 0
        MOV maxc, 0
        MOV mult, 1
        MOV health, 60
        MOV c_perf, 0
        MOV c_great, 0
        MOV c_good, 0
        MOV c_miss, 0
        MOV holdok, 0
        MOV accsum, 0
        MOV judged, 0
        MOV jtype, 0
        MOV jtime, 0
        MOV paused, 0
        MOV appr, 72            ; frames a note takes to fall: easy is slower
        MOV dmg, 7
        JZ diff, ss_lv
        MOV appr, 54
        MOV dmg, 10
ss_lv:  MOV R0, 0
ss_lane: ADD R1, R0, 9060
        STORE R1, -1
        ADD R1, R0, 9010
        STORE R1, 0
        ADD R0, R0, 1
        JLT R0, 4, ss_lane
        MOV state, 3
        RTS

; ---------------------------------------------------------------------
; chart_line: R0 = chart text for 32 steps from step "cstep".
; ---------------------------------------------------------------------
chart_line:
        LEN R1, R0
        MOV R2, 0
cl_loop: JGE R2, R1, cl_out
        CALL R3, _charat, R0, R2
        JEQ R3, 46, cl_next     ; '.'
        JEQ R3, 45, cl_more     ; '-'
        ADD R4, cstep, R2
        MUL R7, R4, songk  ; the note's frame
        MOV R5, 0               ; hold length
        SUB R6, R3, 96          ; lane mask
        JGT R3, 96, cl_tap
        SUB R6, R3, 64
        MOV R5, songk
        MOV hold_first, nnotes
cl_tap: MOV R8, 0
cl_lane: MOD R9, R6, 2
        JZ R9, cl_skip
        ADD R9, nnotes, 22000
        STORE R9, R7
        ADD R9, nnotes, 24000
        STORE R9, R8
        ADD R9, nnotes, 26000
        STORE R9, R5
        ADD R9, nnotes, 28000
        STORE R9, 0
        ADD R9, nnotes, 1
        MOV nnotes, R9
        JZ R5, cl_skip
        ADD R9, nholds, 1
        MOV nholds, R9
cl_skip: IDIV R6, R6, 2
        ADD R8, R8, 1
        JLT R8, 4, cl_lane
        JMP cl_next
cl_more: MOV R5, hold_first     ; the holds that started last grow by a step
cl_ext: JGE R5, nnotes, cl_next
        ADD R6, R5, 26000
        LOAD R7, R6
        ADD R7, R7, songk
        STORE R6, R7
        ADD R5, R5, 1
        JMP cl_ext
cl_next: ADD R2, R2, 1
        JMP cl_loop
cl_out: ADD R1, cstep, R1
        MOV cstep, R1
        RTS

; ---------------------------------------------------------------------
; play_frame: one frame of a song.
; ---------------------------------------------------------------------
play_frame:
        CALL R0, btnp, 8        ; START pauses (the music stops: it cannot wait)
        JZ R0, pf_run
        JNZ paused, pf_run
        MOV paused, 1
        SYS music
pf_run: JZ paused, pf_go
        CALL R0, btnp, 4
        JZ R0, pf_quit
        JSR start_song
        RTS
pf_quit: CALL R0, btnp, 5
        JZ R0, pf_draw
        MOV state, 1
        JSR preview
        RTS
pf_go:  ADD R0, songf, 1
        MOV songf, R0
        JNE R0, 1, pf_now
        MOV R0, sel             ; step 0 sounds in this very frame
        JSR song_name
        SYS music, R0
pf_now: SUB R0, songf, ofs
        MOV now, R0
        MUL R2, songk, 4
        MOD R1, R0, R2
        MUL R1, R1, -6
        IDIV R1, R1, songk
        ADD R1, R1, 6
        JGE R1, 0, pf_pulse
        MOV R1, 0
pf_pulse: MOV pulse, R1
        JSR judge_input
        JSR update_holds
        JSR check_misses
        JNE songf, mstop, pf_end
        SYS music
pf_end: JGT health, 0, pf_alive
        MOV failed, 1
        SYS music
        JSR finish
        RTS
pf_alive: JLT songf, endf, pf_timers
        MOV failed, 0
        JSR finish
        RTS
pf_timers: JZ jtime, pf_t1
        SUB R0, jtime, 1
        MOV jtime, R0
pf_t1:  JZ bgflash, pf_t2
        SUB R0, bgflash, 1
        MOV bgflash, R0
pf_t2:  MOV R10, 0
pf_lanes: ADD R1, R10, 9000
        LOAD R2, R1
        JZ R2, pf_l1
        SUB R2, R2, 1
        STORE R1, R2
pf_l1:  ADD R1, R10, 9010
        LOAD R2, R1
        JZ R2, pf_l2
        SUB R2, R2, 1
        STORE R1, R2
pf_l2:  ADD R10, R10, 1
        JLT R10, 4, pf_lanes
pf_draw: JSR draw_play
        RTS

; judge_input: a press takes the oldest waiting note of its lane that is
; at most 7 frames away.
judge_input:
        MOV R10, 0
ji_lane: ADD R0, R10, 9030
        LOAD R0, R0
        JZ R0, ji_next
        ADD R0, R10, 9000
        STORE R0, 8
        MOV R11, head
ji_find: JGE R11, nnotes, ji_next
        ADD R0, R11, 22000
        LOAD R0, R0
        SUB R1, R0, now         ; R1: frames until the note lands
        JGT R1, 7, ji_next
        ADD R0, R11, 28000
        LOAD R0, R0
        JNZ R0, ji_skip
        ADD R0, R11, 24000
        LOAD R0, R0
        JNE R0, R10, ji_skip
        CALL R1, abs, R1
        JGT R1, 7, ji_skip
        MOV R0, R11
        JSR judge
        JMP ji_next
ji_skip: ADD R11, R11, 1
        JMP ji_find
ji_next: ADD R10, R10, 1
        JLT R10, 4, ji_lane
        RTS

; judge: note R0 hit R1 frames off, in lane R10.
judge:  MOV R4, R0
        JGT R1, 2, ju_great
        MOV R2, 100             ; accuracy points
        MOV R3, 300             ; score
        MOV jtype, 1
        ADD R5, c_perf, 1
        MOV c_perf, R5
        JMP ju_hit
ju_great: JGT R1, 4, ju_good
        MOV R2, 70
        MOV R3, 200
        MOV jtype, 2
        ADD R5, c_great, 1
        MOV c_great, R5
        JMP ju_hit
ju_good: MOV R2, 40
        MOV R3, 100
        MOV jtype, 3
        ADD R5, c_good, 1
        MOV c_good, R5
ju_hit: ADD R5, accsum, R2
        MOV accsum, R5
        ADD R5, judged, 1
        MOV judged, R5
        JSR add_combo
        MUL R3, R3, mult
        ADD R5, score, R3
        MOV score, R5
        ADD R5, health, 2
        JLE R5, 100, ju_h
        MOV R5, 100
ju_h:   MOV health, R5
        MOV jtime, 24
        ADD R5, R10, 9010
        STORE R5, 12
        ADD R5, R4, 26000       ; a hold stays down until its tail
        LOAD R5, R5
        ADD R6, R4, 28000
        JZ R5, ju_tap
        STORE R6, 1
        ADD R6, R10, 9060
        STORE R6, R4
        JMP ju_fx
ju_tap: STORE R6, 2
ju_fx:  ADD R0, R10, 9070
        LOAD R0, R0
        ADD R0, R0, 12
        MOV R1, 150
        ADD R2, R10, 9080
        LOAD R2, R2
        MOV R3, 6
        JSR spawn_sparks
        RTS

; add_combo: one more in a row; the multiplier grows every 10 to x4.
add_combo:
        ADD R5, combo, 1
        MOV combo, R5
        JLE R5, maxc, ac_m
        MOV maxc, R5
ac_m:   MOD R6, R5, 50
        JNZ R6, ac_mult
        MOV bgflash, 10
ac_mult: JLE R5, 30, ac_c
        MOV R5, 30
ac_c:   IDIV R5, R5, 10
        ADD R5, R5, 1
        MOV mult, R5
        RTS

break_combo:
        MOV combo, 0
        MOV mult, 1
        RTS

; update_holds: a held note pays out at its tail, or breaks if let go early.
update_holds:
        MOV R10, 0
uh_lane: ADD R0, R10, 9060
        LOAD R11, R0
        JLT R11, 0, uh_next
        ADD R1, R11, 22000
        LOAD R1, R1
        ADD R2, R11, 26000
        LOAD R2, R2
        ADD R1, R1, R2          ; R1: the tail's frame
        JGE now, R1, uh_done
        ADD R0, R10, 9010       ; the lane keeps glowing while held
        STORE R0, 4
        ADD R0, R10, 9040
        LOAD R0, R0
        JNZ R0, uh_next
        SUB R1, R1, 5           ; let go in the last 5 frames: still fine
        JGE now, R1, uh_done
        ADD R0, R11, 28000      ; let go too early
        STORE R0, 2
        ADD R0, R10, 9060
        STORE R0, -1
        JSR break_combo
        ADD R0, judged, 1
        MOV judged, R0
        SUB R0, health, 5
        MOV health, R0
        MOV jtype, 6
        MOV jtime, 24
        SYS sfx, "miss"
        JMP uh_next
uh_done: ADD R0, R11, 28000
        STORE R0, 2
        ADD R0, R10, 9060
        STORE R0, -1
        ADD R0, accsum, 100
        MOV accsum, R0
        ADD R0, judged, 1
        MOV judged, R0
        ADD R0, holdok, 1
        MOV holdok, R0
        JSR add_combo
        MUL R0, mult, 150
        ADD R0, R0, score
        MOV score, R0
        MOV jtype, 5
        MOV jtime, 24
        ADD R0, R10, 9070
        LOAD R0, R0
        ADD R0, R0, 12
        MOV R1, 150
        MOV R2, 10
        MOV R3, 10
        JSR spawn_sparks
uh_next: ADD R10, R10, 1
        JLT R10, 4, uh_lane
        RTS

; check_misses: notes more than 7 frames late are missed; then the
; first note still in play becomes the new "head".
check_misses:
        MOV R11, head
cm_loop: JGE R11, nnotes, cm_head
        ADD R0, R11, 22000
        LOAD R0, R0
        SUB R1, now, 7
        JGE R0, R1, cm_head
        ADD R0, R11, 28000
        LOAD R1, R0
        JNZ R1, cm_skip
        STORE R0, 3
        JSR break_combo
        ADD R0, c_miss, 1
        MOV c_miss, R0
        ADD R0, judged, 1
        MOV judged, R0
        SUB R0, health, dmg
        MOV health, R0
        MOV jtype, 4
        MOV jtime, 24
        SYS sfx, "miss"
cm_skip: ADD R11, R11, 1
        JMP cm_loop
cm_head: MOV R11, head
cm_h:   JGE R11, nnotes, cm_out
        ADD R0, R11, 28000
        LOAD R0, R0
        JLT R0, 2, cm_out
        ADD R11, R11, 1
        JMP cm_h
cm_out: MOV head, R11
        RTS

; finish: the song is over (failed = 1 if the fire went out).
finish: MOV state, 4
        MOV res_t, 0
        MOV newbest, 0
        MOV newsong, 0
        MOV to_end, 0
        MUL R0, nnotes, 100
        MUL R1, nholds, 100
        ADD R0, R0, R1
        JGT R0, 0, fi_acc
        MOV R0, 1
fi_acc: MUL R1, accsum, 100
        IDIV R1, R1, R0
        MOV acc, R1
        MOV grade, 1
        JNZ failed, fi_save
        MOV grade, 2
        JLT R1, 70, fi_save
        MOV grade, 3
        JLT R1, 80, fi_save
        MOV grade, 4
        JLT R1, 90, fi_save
        MOV grade, 5
        JLT R1, 96, fi_save
        MOV grade, 6
fi_save: MUL R10, sel, 2
        ADD R10, R10, diff      ; R10: the chart number
        CALL R11, str, R10
        ADD R0, R10, 9500
        LOAD R1, R0
        JGE R1, grade, fi_score
        STORE R0, grade
        ADD R2, "g", R11
        SYS save, R2, grade
fi_score: ADD R0, R10, 9520
        LOAD R1, R0
        JGE R1, score, fi_open
        STORE R0, score
        ADD R2, "s", R11
        SYS save, R2, score
        MOV newbest, 1
fi_open: JNZ failed, fi_sound
        ADD R0, sel, 1          ; the next song opens
        JNE R0, unlocked, fi_last
        JGE unlocked, 5, fi_last
        ADD R0, unlocked, 1
        MOV unlocked, R0
        SYS save, "unlocked", R0
        MOV newsong, 1
fi_last: JNE sel, 4, fi_sound
        MOV to_end, 1
        MOV won, 1
        SYS save, "won", 1
fi_sound: JNZ failed, fi_fail
        SYS sfx, "clear"
        RTS
fi_fail: SYS sfx, "fail"
        RTS

; ---------------------------------------------------------------------
; Results and the end
; ---------------------------------------------------------------------
results:
        ADD R0, res_t, 1
        MOV res_t, R0
        MOV pulse, 0
        JLT R0, 40, re_draw
        CALL R0, btnp, 4
        JZ R0, re_b
        JZ to_end, re_list
        MOV state, 5
        MOV res_t, 0
        MOV bgflash, 20
        RTS
re_list: MOV state, 1
        JSR preview
        RTS
re_b:   CALL R0, btnp, 5
        JZ R0, re_draw
        JSR start_song
        RTS
re_draw: JSR draw_bg
        SYS rectfill, 50, 12, 220, 150, 16
        SYS rect, 50, 12, 220, 150, 9
        MOV R0, sel
        CALL R1, str, R0
        ADD R1, "song", R1
        CALL R0, tr, R1
        CALL R1, tr, "easy"
        JZ diff, re_lv
        CALL R1, tr, "hard"
re_lv:  ADD R0, R0, " - "
        ADD R0, R0, R1
        MOV R1, 18
        MOV R2, 7
        JSR center
        CALL R0, tr, "cleared"
        MOV R2, 11
        JZ failed, re_head
        CALL R0, tr, "failed"
        MOV R2, 8
re_head: MOV R1, 30
        JSR center
        CALL R0, tr, "grade"    ; the grade, big
        SYS text, R0, 66, 50, 6
        SYS rectfill, 66, 60, 44, 44, 0
        SYS rect, 66, 60, 44, 44, 10
        GETI R0, grades, grade
        CALL R1, text, R0, -999, -999, 0
        MOD R2, res_t, 16
        IDIV R2, R2, 8
        ADD R2, R2, 9
        SYS text, R0, 85, 78, R2
        SYS text, R0, 86, 78, R2
        SYS rect, 76, 70, 24, 24, R2
        CALL R0, tr, "score"    ; the numbers
        SYS text, R0, 124, 50, 6
        MOV R0, score
        MOV R1, 210
        MOV R2, 50
        MOV R3, 7
        JSR number
        CALL R0, tr, "acc"
        SYS text, R0, 124, 62, 6
        CALL R0, str, acc
        ADD R0, R0, "%"
        SYS text, R0, 210, 62, 7
        CALL R0, tr, "maxcombo"
        SYS text, R0, 124, 74, 6
        MOV R0, maxc
        MOV R1, 210
        MOV R2, 74
        MOV R3, 7
        JSR number
        CALL R0, tr, "holds"
        SYS text, R0, 124, 86, 6
        CALL R0, str, holdok
        ADD R0, R0, "/"
        CALL R1, str, nholds
        ADD R0, R0, R1
        SYS text, R0, 210, 86, 7
        CALL R0, str, c_perf    ; perfect / great / good / miss
        SYS text, R0, 124, 98, 10
        CALL R0, str, c_great
        SYS text, R0, 156, 98, 11
        CALL R0, str, c_good
        SYS text, R0, 188, 98, 12
        CALL R0, str, c_miss
        SYS text, R0, 220, 98, 8
        JZ newbest, re_new
        CALL R0, tr, "newbest"
        MOV R1, 114
        MOV R2, 10
        JSR center
re_new: JZ newsong, re_keys
        CALL R0, tr, "unlocked"
        MOV R1, 126
        MOV R2, 14
        JSR center
re_keys: JLT res_t, 40, re_out
        CALL R0, tr, "res_keys"
        MOV R1, 146
        MOV R2, 6
        JSR center
re_out: RTS

ending: ADD R0, res_t, 1
        MOV res_t, R0
        MOD R0, tick, 15        ; the forge beats fast now
        MUL R0, R0, -1
        ADD R0, R0, 6
        JGE R0, 0, en_p
        MOV R0, 0
en_p:   MOV pulse, R0
        MOD R0, tick, 6         ; sparks rain from the anvil
        JNZ R0, en_keys
        JSR rnd
        MOD R0, R30, 200
        ADD R0, R0, 60
        MOV R1, 60
        JSR rnd
        MOD R2, R30, 3
        ADD R2, R2, 8
        MOV R3, 4
        JSR spawn_sparks
en_keys: JLT res_t, 60, en_draw
        CALL R0, btnp, 4
        JZ R0, en_draw
        MOV state, 1
        JSR preview
        RTS
en_draw: JSR draw_bg
        SYS spr, 16, 144, 30, 0, 2, 2
        SYS spr, 18, 166, 10, 0, 2, 2
        JSR draw_sparks
        CALL R0, tr, "end1"
        MOV R1, 80
        MOD R2, tick, 20
        IDIV R2, R2, 10
        ADD R2, R2, 9
        JSR center
        CALL R0, tr, "end2"
        MOV R1, 100
        MOV R2, 7
        JSR center
        CALL R0, tr, "end3"
        MOV R1, 112
        MOV R2, 7
        JSR center
        JLT res_t, 60, en_out
        CALL R0, tr, "end4"
        MOV R1, 150
        MOV R2, 6
        JSR center
en_out: RTS

; ---------------------------------------------------------------------
; Sparks and embers
; ---------------------------------------------------------------------
; spawn_sparks: R3 sparks at (R0, R1) in colour R2.
spawn_sparks:
        MOV R16, 0
        MOV R17, R3
sp_find: JLE R17, 0, sp_out
        JGE R16, 32, sp_out
        ADD R18, R16, 9360
        LOAD R19, R18
        JNZ R19, sp_next
        JSR rnd
        MOD R19, R30, 14
        ADD R19, R19, 10
        STORE R18, R19
        MUL R19, R0, 16
        ADD R18, R16, 9200
        STORE R18, R19
        MUL R19, R1, 16
        ADD R18, R16, 9240
        STORE R18, R19
        JSR rnd
        MOD R19, R30, 49
        SUB R19, R19, 24
        ADD R18, R16, 9280
        STORE R18, R19
        JSR rnd
        MOD R19, R30, 32
        ADD R19, R19, 16
        MUL R19, R19, -1
        ADD R18, R16, 9320
        STORE R18, R19
        ADD R18, R16, 9400
        STORE R18, R2
        SUB R17, R17, 1
sp_next: ADD R16, R16, 1
        JMP sp_find
sp_out: RTS

move_sparks:
        MOV R10, 0
ms_loop: ADD R0, R10, 9360
        LOAD R1, R0
        JZ R1, ms_next
        SUB R1, R1, 1
        STORE R0, R1
        ADD R0, R10, 9200
        LOAD R1, R0
        ADD R2, R10, 9280
        LOAD R2, R2
        ADD R1, R1, R2
        STORE R0, R1
        ADD R0, R10, 9320       ; gravity
        LOAD R2, R0
        ADD R2, R2, 3
        STORE R0, R2
        ADD R0, R10, 9240
        LOAD R1, R0
        ADD R1, R1, R2
        STORE R0, R1
ms_next: ADD R10, R10, 1
        JLT R10, 32, ms_loop
        RTS

draw_sparks:
        MOV R10, 0
ds_loop: ADD R0, R10, 9360
        LOAD R3, R0
        JZ R3, ds_next
        ADD R0, R10, 9200
        LOAD R1, R0
        IDIV R1, R1, 16
        ADD R0, R10, 9240
        LOAD R2, R0
        IDIV R2, R2, 16
        ADD R0, R10, 9400
        LOAD R0, R0
        JGT R3, 6, ds_big
        SYS pset, R1, R2, R0
        JMP ds_next
ds_big: SYS rectfill, R1, R2, 2, 2, R0
ds_next: ADD R10, R10, 1
        JLT R10, 32, ds_loop
        RTS

; move_embers: they rise faster on the beat
move_embers:
        MOV R10, 0
me_loop: ADD R0, R10, 9130
        LOAD R1, R0
        ADD R2, R10, 9160
        LOAD R2, R2
        ADD R2, R2, pulse
        SUB R1, R1, R2
        JGE R1, 0, me_keep
        ADD R1, R1, 2880
        JSR rnd
        MOD R3, R30, 320
        ADD R4, R10, 9100
        STORE R4, R3
me_keep: STORE R0, R1
        ADD R10, R10, 1
        JLT R10, 24, me_loop
        RTS

; ---------------------------------------------------------------------
; Drawing
; ---------------------------------------------------------------------
; draw_bg: a brick forge wall over a glow that swells with the beat.
draw_bg:
        SYS cls, 16
        MUL R1, pulse, 4
        ADD R1, R1, 40
        SUB R2, 180, R1
        SYS rectfill, 0, R2, 320, R1, 52
        IDIV R3, R1, 2
        SUB R2, 180, R3
        SYS rectfill, 0, R2, 320, R3, 53
        IDIV R3, R1, 5
        SUB R2, 180, R3
        SYS rectfill, 0, R2, 320, R3, 54
        MOV R10, 0              ; bricks: rows of 30 x 12, every other row shifted
db_row: MUL R11, R10, 12
        MOD R12, R10, 2
        MUL R12, R12, -15
db_brick: SYS rect, R12, R11, 31, 13, 21
        ADD R12, R12, 30
        JLT R12, 320, db_brick
        ADD R10, R10, 1
        JLT R10, 15, db_row
        MOV R10, 0              ; embers
db_ember: ADD R0, R10, 9100
        LOAD R1, R0
        ADD R0, R10, 9130
        LOAD R2, R0
        IDIV R2, R2, 16
        MOD R3, R10, 3
        ADD R3, R3, 8
        SYS pset, R1, R2, R3
        ADD R10, R10, 1
        JLT R10, 24, db_ember
        JZ bgflash, db_out      ; a flash of light at combo milestones
        SYS rect, 0, 0, 320, 180, 10
        SYS rect, 1, 1, 318, 178, 9
        SYS rect, 2, 2, 316, 176, 25
db_out: RTS

draw_play:
        JSR draw_bg
        MOV R10, 0              ; lanes, the anvil line and sockets
dp_lane: ADD R11, R10, 9070
        LOAD R11, R11           ; R11: lane x
        ADD R0, R10, 9000
        LOAD R0, R0
        MOV R1, 17
        JZ R0, dp_lbg
        MOV R1, 1
dp_lbg: SYS rectfill, R11, 0, 24, 180, R1
        SYS line, R11, 0, R11, 179, 1
        ADD R11, R11, 4
        ADD R0, R10, 9040
        LOAD R0, R0
        ADD R1, R10, 4
        JZ R0, dp_sock
        ADD R1, R10, 8
dp_sock: SYS spr, R1, R11, 142
        ADD R0, R10, 9010       ; a hit makes a ring around the socket
        LOAD R0, R0
        JZ R0, dp_next
        ADD R1, R11, 8
        SUB R2, 16, R0
        ADD R3, R10, 9080
        LOAD R3, R3
        SYS circ, R1, 150, R2, R3
        SUB R2, R2, 3
        SYS circ, R1, 150, R2, 7
dp_next: ADD R10, R10, 1
        JLT R10, 4, dp_lane
        ADD R1, pulse, 9        ; the anvil line, brighter on the beat
        JLT pulse, 4, dp_line
        MOV R1, 10
dp_line: SYS rectfill, 104, 149, 114, 2, R1
        MOV R11, head           ; the notes
dp_note: JGE R11, nnotes, dp_hud
        ADD R0, R11, 22000
        LOAD R0, R0
        SUB R12, R0, now        ; R12: frames until it lands
        JGT R12, appr, dp_hud
        ADD R0, R11, 28000
        LOAD R13, R0            ; R13: state
        JGE R13, 2, dp_nnext
        ADD R0, R11, 24000
        LOAD R0, R0
        MOV R14, R0             ; R14: lane
        ADD R0, R0, 9070
        LOAD R15, R0            ; R15: lane x
        MUL R0, R12, 160        ; y of the head
        IDIV R0, R0, appr
        SUB R0, 150, R0
        JZ R13, dp_y
        MOV R0, 150             ; held: the head sits on the line
dp_y:   ADD R1, R11, 26000
        LOAD R1, R1
        JZ R1, dp_tap
        ADD R2, R12, R1         ; the hold's tail
        MUL R2, R2, 160
        IDIV R2, R2, appr
        SUB R2, 150, R2
        JGE R2, -8, dp_tail
        MOV R2, -8
dp_tail: SUB R3, R0, R2
        ADD R4, R15, 8
        ADD R5, R14, 9080
        LOAD R5, R5
        SYS rectfill, R4, R2, 8, R3, R5
        ADD R4, R15, 10
        SYS rectfill, R4, R2, 4, R3, 7
        ADD R4, R15, 6
        SYS rectfill, R4, R2, 12, 3, R5
dp_tap: SUB R0, R0, 8
        ADD R1, R15, 4
        SYS spr, R14, R1, R0
dp_nnext: ADD R11, R11, 1
        JMP dp_note
dp_hud: JSR draw_sparks
        SYS rectfill, 0, 0, 100, 96, 0
        SYS rect, 0, 0, 100, 96, 21
        MOV R0, sel
        CALL R1, str, R0
        ADD R1, "song", R1
        CALL R0, tr, R1
        SYS text, R0, 4, 4, 10
        CALL R0, tr, "easy"
        MOV R1, 11
        JZ diff, dp_lv
        CALL R0, tr, "hard"
        MOV R1, 8
dp_lv:  SYS text, R0, 4, 14, R1
        CALL R0, tr, "score"
        SYS text, R0, 4, 30, 6
        MOV R0, score
        MOV R1, 4
        MOV R2, 40
        MOV R3, 7
        JSR number
        CALL R0, tr, "combo"
        SYS text, R0, 4, 56, 6
        MOV R0, combo
        MOV R1, 4
        MOV R2, 66
        MOV R3, 10
        JSR number
        CALL R0, str, mult
        ADD R0, "x", R0
        SYS text, R0, 4, 80, 9
        SYS rectfill, 220, 0, 100, 96, 0
        SYS rect, 220, 0, 100, 96, 21
        CALL R0, tr, "heat"
        SYS text, R0, 224, 4, 6
        SYS rectfill, 224, 14, 80, 6, 33
        MUL R1, health, 80
        IDIV R1, R1, 100
        MOV R2, 9
        JGE health, 30, dp_heat
        MOD R2, tick, 10
        IDIV R2, R2, 5
        ADD R2, R2, 8
dp_heat: SYS rectfill, 224, 14, R1, 6, R2
        ADD R1, R1, 216
        SYS spr, 13, R1, 9
        CALL R0, tr, "acc"
        SYS text, R0, 224, 30, 6
        MOV R0, 100
        JZ judged, dp_acc
        MUL R0, judged, 100
        MUL R1, accsum, 100
        IDIV R0, R1, R0
dp_acc: CALL R0, str, R0
        ADD R0, R0, "%"
        SYS text, R0, 224, 40, 7
        SYS rectfill, 224, 56, 88, 3, 33  ; how far into the song
        MUL R1, songf, 88
        IDIV R1, R1, endf
        SYS rectfill, 224, 56, R1, 3, 13
        CALL R0, str, c_perf
        SYS text, R0, 224, 66, 10
        CALL R0, str, c_great
        SYS text, R0, 268, 66, 11
        CALL R0, str, c_good
        SYS text, R0, 224, 78, 12
        CALL R0, str, c_miss
        SYS text, R0, 268, 78, 8
        JZ jtime, dp_combo      ; the last judgement pops up and rises
        JEQ jtype, 1, dp_j1
        JEQ jtype, 2, dp_j2
        JEQ jtype, 3, dp_j3
        JEQ jtype, 4, dp_j4
        JEQ jtype, 5, dp_j5
        CALL R0, tr, "broken"
        MOV R2, 8
        JMP dp_jshow
dp_j1:  CALL R0, tr, "perfect"
        MOD R2, tick, 4
        IDIV R2, R2, 2
        ADD R2, R2, 9
        JMP dp_jshow
dp_j2:  CALL R0, tr, "great"
        MOV R2, 11
        JMP dp_jshow
dp_j3:  CALL R0, tr, "good"
        MOV R2, 12
        JMP dp_jshow
dp_j4:  CALL R0, tr, "miss"
        MOV R2, 8
        JMP dp_jshow
dp_j5:  CALL R0, tr, "held"
        MOV R2, 9
dp_jshow: IDIV R1, jtime, 3
        ADD R1, R1, 82
        PUSH R2
        PUSH R1
        PUSH R0
        ADD R1, R1, 1           ; a dark shadow first
        MOV R2, 0
        JSR center
        POP R0
        POP R1
        POP R2
        JSR center
dp_combo: JLT combo, 5, dp_ready
        CALL R0, str, combo
        MOV R1, 104
        MOV R2, 7
        JSR center
dp_ready: JGT songf, 70, dp_pause
        CALL R0, tr, "ready"
        MOV R1, 60
        MOV R2, 10
        JSR center
dp_pause: JZ paused, dp_out
        SYS rectfill, 60, 64, 200, 40, 0
        SYS rect, 60, 64, 200, 40, 9
        CALL R0, tr, "paused"
        MOV R1, 72
        MOV R2, 10
        JSR center
        CALL R0, tr, "pause_keys"
        MOV R1, 88
        MOV R2, 7
        JSR center
dp_out: RTS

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

; ==== CHARTS: generated by tools/carts/beat_forge.py, do not edit below ====

; load_chart: song R0 (0-4), level R1 (0 easy, 1 hard) -> the note tables
load_chart:
        MOV cstep, 0
        MOV nnotes, 0
        MOV nholds, 0
        MUL R2, R0, 2
        ADD R2, R2, R1
        JEQ R2, 0, ch_0
        JEQ R2, 1, ch_1
        JEQ R2, 2, ch_2
        JEQ R2, 3, ch_3
        JEQ R2, 4, ch_4
        JEQ R2, 5, ch_5
        JEQ R2, 6, ch_6
        JEQ R2, 7, ch_7
        JEQ R2, 8, ch_8
        JEQ R2, 9, ch_9
        RTS

; spark, easy: 123 notes
ch_0:
        MOV R0, "................b.......a......."
        JSR chart_line
        MOV R0, "b.......a.......d.......h......."
        JSR chart_line
        MOV R0, "b...d...h...b...a...a...B------."
        JSR chart_line
        MOV R0, "d...b...d...d...b...b...B------."
        JSR chart_line
        MOV R0, "a...b...d...h...d...d...H------."
        JSR chart_line
        MOV R0, "b...a...b...b...a...a...A------."
        JSR chart_line
        MOV R0, "D------.H------.H------.D------."
        JSR chart_line
        MOV R0, "H------.D------.B------.B------."
        JSR chart_line
        MOV R0, "d...d...h...d...h...b...A------."
        JSR chart_line
        MOV R0, "b...a...b...b...a...a...A------."
        JSR chart_line
        MOV R0, "b...b...d...b...d...h...D------."
        JSR chart_line
        MOV R0, "h...d...h...h...d...d...D------."
        JSR chart_line
        MOV R0, "b...d...h...b...a...a...B------."
        JSR chart_line
        MOV R0, "d...b...d...d...b...b...B------."
        JSR chart_line
        MOV R0, "A------.B------.B------.A------."
        JSR chart_line
        MOV R0, "B------.A------.D------.D------."
        JSR chart_line
        MOV R0, "h...h...b...a...b...d...B------."
        JSR chart_line
        MOV R0, "d...b...d...d...b...b...B------."
        JSR chart_line
        MOV R0, "d...d...h...d...h...b...A------."
        JSR chart_line
        MOV R0, "b...a...b...b...a...a...A------."
        JSR chart_line
        MOV R0, "D--------------.H--------------."
        JSR chart_line
        MOV R0, "D----------------------........."
        JSR chart_line
        RTS

; spark, hard: 151 notes
ch_1:
        MOV R0, "................b...d...b...d..."
        JSR chart_line
        MOV R0, "h...d...h...b...a...b...d...b..."
        JSR chart_line
        MOV R0, "D--.H--.b.a.B--.A--.A--.B------."
        JSR chart_line
        MOV R0, "D--.B--.d.d.D--.B--.B--.B------."
        JSR chart_line
        MOV R0, "A--.B--.d.b.D--.B--.B--.D------."
        JSR chart_line
        MOV R0, "H--.D--.h.h.H--.D--.D--.D------."
        JSR chart_line
        MOV R0, "B------.D------.D------.B------."
        JSR chart_line
        MOV R0, "D------.B------.A------.A------."
        JSR chart_line
        MOV R0, "f.a.B--.d.b.A--.B--.D--.B------."
        JSR chart_line
        MOV R0, "f.b.A--.b.d.B--.A--.A--.A------."
        JSR chart_line
        MOV R0, "f.a.B--.d.b.A--.B--.D--.B------."
        JSR chart_line
        MOV R0, "f.b.A--.b.d.B--.A--.A--.A------."
        JSR chart_line
        MOV R0, "D--.H--.b.a.B--.A--.A--.B------."
        JSR chart_line
        MOV R0, "D--.B--.d.d.D--.B--.B--.B------."
        JSR chart_line
        MOV R0, "A------.B------.B------.A------."
        JSR chart_line
        MOV R0, "B------.A------.D------.D------."
        JSR chart_line
        MOV R0, "i.d.H--.b.a.D--.H--.B--.A------."
        JSR chart_line
        MOV R0, "f.a.D--.h.b.A--.D--.D--.D------."
        JSR chart_line
        MOV R0, "i.d.H--.b.a.D--.H--.B--.A------."
        JSR chart_line
        MOV R0, "f.a.D--.h.b.A--.D--.D--.D------."
        JSR chart_line
        MOV R0, "B--------------.D--------------."
        JSR chart_line
        MOV R0, "B----------------------........."
        JSR chart_line
        RTS

; pulse, easy: 133 notes
ch_2:
        MOV R0, "................b.......a......."
        JSR chart_line
        MOV R0, "b.......a.......d.......h......."
        JSR chart_line
        MOV R0, "b.......d...d...h...d...H------."
        JSR chart_line
        MOV R0, "d.......b...b...b...d...H------."
        JSR chart_line
        MOV R0, "d.......h...h...b...a...B------."
        JSR chart_line
        MOV R0, "a.......d...d...d...h...B------."
        JSR chart_line
        MOV R0, "a.......B------.D------.B------."
        JSR chart_line
        MOV R0, "a.......A------.D------.H------."
        JSR chart_line
        MOV R0, "h...d...d.......b...d...H------."
        JSR chart_line
        MOV R0, "d...h...h.......b...a...D------."
        JSR chart_line
        MOV R0, "b...a...a.......d...h...B------."
        JSR chart_line
        MOV R0, "a...b...b.......d...b...A------."
        JSR chart_line
        MOV R0, "d.......h...h...b...a...B------."
        JSR chart_line
        MOV R0, "a.......d...d...d...h...B------."
        JSR chart_line
        MOV R0, "a.......B------.D------.B------."
        JSR chart_line
        MOV R0, "a.......A------.D------.H------."
        JSR chart_line
        MOV R0, "h...d...d.......b...d...H------."
        JSR chart_line
        MOV R0, "d...h...h.......b...a...D------."
        JSR chart_line
        MOV R0, "b...a...a.......d...h...B------."
        JSR chart_line
        MOV R0, "a...b...b.......d...b...A------."
        JSR chart_line
        MOV R0, "d.......h...h...b...a...B------."
        JSR chart_line
        MOV R0, "a.......d...d...d...h...B------."
        JSR chart_line
        MOV R0, "a.......b...b...d...b...D------."
        JSR chart_line
        MOV R0, "b.......a...a...a...b...D------."
        JSR chart_line
        MOV R0, "B--------------.D--------------."
        JSR chart_line
        MOV R0, "B----------------------........."
        JSR chart_line
        RTS

; pulse, hard: 205 notes
ch_3:
        MOV R0, "................b...d...b...d..."
        JSR chart_line
        MOV R0, "h...d...h...b...a...b...d...b..."
        JSR chart_line
        MOV R0, "d..b..d.H--.h.d.H--.D--.H------."
        JSR chart_line
        MOV R0, "d..h..b.A--.a.d.H--.B--.D------."
        JSR chart_line
        MOV R0, "b..a..b.D--.d.b.D--.B--.D------."
        JSR chart_line
        MOV R0, "b..d..h.D--.d.b.D--.H--.B------."
        JSR chart_line
        MOV R0, "A----.a.B------.D------.B------."
        JSR chart_line
        MOV R0, "A----.b.A------.D------.H------."
        JSR chart_line
        MOV R0, "i.d.h.d.h..d..b.D--.H--.B------."
        JSR chart_line
        MOV R0, "i.b.d.b.d..b..d.H--.D--.B------."
        JSR chart_line
        MOV R0, "i.d.h.d.h..d..b.D--.H--.B------."
        JSR chart_line
        MOV R0, "i.b.d.b.d..b..d.H--.D--.B------."
        JSR chart_line
        MOV R0, "a..d..h.B--.b.a.B--.A--.B------."
        JSR chart_line
        MOV R0, "a..b..d.B--.b.a.B--.D--.H------."
        JSR chart_line
        MOV R0, "D----.d.H------.B------.A------."
        JSR chart_line
        MOV R0, "D----.h.D------.B------.D------."
        JSR chart_line
        MOV R0, "f.b.d.b.d..b..a.B--.D--.H------."
        JSR chart_line
        MOV R0, "f.h.b.a.b..a..b.D--.B--.A------."
        JSR chart_line
        MOV R0, "f.b.d.b.d..b..a.B--.D--.H------."
        JSR chart_line
        MOV R0, "f.h.b.a.b..a..b.D--.B--.A------."
        JSR chart_line
        MOV R0, "d..b..d.H--.h.d.H--.D--.H------."
        JSR chart_line
        MOV R0, "d..h..b.A--.a.d.H--.B--.D------."
        JSR chart_line
        MOV R0, "b..a..b.D--.d.b.D--.B--.D------."
        JSR chart_line
        MOV R0, "b..d..h.D--.d.b.D--.H--.B------."
        JSR chart_line
        MOV R0, "A--------------.B--------------."
        JSR chart_line
        MOV R0, "A----------------------........."
        JSR chart_line
        RTS

; anvil, easy: 179 notes
ch_4:
        MOV R0, "................b.......a......."
        JSR chart_line
        MOV R0, "b.......a.......d.......h......."
        JSR chart_line
        MOV R0, "b...d...b...d...h...h...B------."
        JSR chart_line
        MOV R0, "b...d...h...d...h...b...A------."
        JSR chart_line
        MOV R0, "d...h...d...h...b...b...D------."
        JSR chart_line
        MOV R0, "d...h...b...a...b...d...B------."
        JSR chart_line
        MOV R0, "A------.a...d...H------.D------."
        JSR chart_line
        MOV R0, "B------.d...b...D------.B------."
        JSR chart_line
        MOV R0, "b...a...b...d...b...d...D------."
        JSR chart_line
        MOV R0, "b...d...b...a...b...d...B------."
        JSR chart_line
        MOV R0, "a...d...h...b...a...b...B------."
        JSR chart_line
        MOV R0, "a...b...a...d...h...b...A------."
        JSR chart_line
        MOV R0, "d...h...d...h...b...b...D------."
        JSR chart_line
        MOV R0, "d...h...b...a...b...d...B------."
        JSR chart_line
        MOV R0, "A------.a...d...H------.D------."
        JSR chart_line
        MOV R0, "B------.d...b...D------.B------."
        JSR chart_line
        MOV R0, "b...a...b...d...b...d...D------."
        JSR chart_line
        MOV R0, "b...d...b...a...b...d...B------."
        JSR chart_line
        MOV R0, "a...d...h...b...a...b...B------."
        JSR chart_line
        MOV R0, "a...b...a...d...h...b...A------."
        JSR chart_line
        MOV R0, "d...h...d...h...b...b...D------."
        JSR chart_line
        MOV R0, "d...h...b...a...b...d...B------."
        JSR chart_line
        MOV R0, "a...b...a...b...d...d...H------."
        JSR chart_line
        MOV R0, "h...b...d...b...d...h...D------."
        JSR chart_line
        MOV R0, "B------.b...a...B------.A------."
        JSR chart_line
        MOV R0, "D------.h...d...H------.D------."
        JSR chart_line
        MOV R0, "d...b...d...h...d...h...H------."
        JSR chart_line
        MOV R0, "d...h...d...b...d...h...D------."
        JSR chart_line
        MOV R0, "B--------------.D--------------."
        JSR chart_line
        MOV R0, "B----------------------........."
        JSR chart_line
        RTS

; anvil, hard: 275 notes
ch_5:
        MOV R0, "................b...d...b...d..."
        JSR chart_line
        MOV R0, "h...d...h...b...a...b...d...b..."
        JSR chart_line
        MOV R0, "d.h.b.a.D--.h.b.d.d.D--.H------."
        JSR chart_line
        MOV R0, "h.b.d.h.H--.d.h.d.b.D--.B------."
        JSR chart_line
        MOV R0, "a.b.d.b.A--.b.d.h.h.H--.B------."
        JSR chart_line
        MOV R0, "b.d.h.b.B--.a.b.a.d.H--.D------."
        JSR chart_line
        MOV R0, "B------.B--.A--.B------.A------."
        JSR chart_line
        MOV R0, "D------.H--.D--.H------.D------."
        JSR chart_line
        MOV R0, "f.b.a.b.d.h.B--.i.d.h.d.H------."
        JSR chart_line
        MOV R0, "f.d.h.d.b.b.A--.f.d.h.d.D------."
        JSR chart_line
        MOV R0, "f.a.d.h.b.d.H--.f.b.d.b.D------."
        JSR chart_line
        MOV R0, "f.b.d.b.a.a.D--.i.b.d.b.B------."
        JSR chart_line
        MOV R0, "a.b.d.b.A--.b.d.h.h.H--.B------."
        JSR chart_line
        MOV R0, "b.d.h.b.B--.a.b.a.d.H--.D------."
        JSR chart_line
        MOV R0, "B------.B--.A--.B------.A------."
        JSR chart_line
        MOV R0, "D------.H--.D--.H------.D------."
        JSR chart_line
        MOV R0, "f.b.a.b.d.h.B--.i.d.h.d.H------."
        JSR chart_line
        MOV R0, "f.d.h.d.b.b.A--.f.d.h.d.D------."
        JSR chart_line
        MOV R0, "f.a.d.h.b.d.H--.f.b.d.b.D------."
        JSR chart_line
        MOV R0, "f.b.d.b.a.a.D--.i.b.d.b.B------."
        JSR chart_line
        MOV R0, "a.b.d.b.A--.b.d.h.h.H--.B------."
        JSR chart_line
        MOV R0, "b.d.h.b.B--.a.b.a.d.H--.D------."
        JSR chart_line
        MOV R0, "b.d.h.d.B--.d.h.b.b.B--.D------."
        JSR chart_line
        MOV R0, "d.h.b.d.D--.b.d.b.a.B--.A------."
        JSR chart_line
        MOV R0, "D------.D--.B--.D------.B------."
        JSR chart_line
        MOV R0, "A------.B--.A--.B------.A------."
        JSR chart_line
        MOV R0, "i.d.b.d.h.b.D--.f.a.b.a.B------."
        JSR chart_line
        MOV R0, "i.a.b.a.d.d.B--.f.h.b.a.A------."
        JSR chart_line
        MOV R0, "D--------------.H--------------."
        JSR chart_line
        MOV R0, "D----------------------........."
        JSR chart_line
        RTS

; bellows, easy: 153 notes
ch_6:
        MOV R0, "................b.......a......."
        JSR chart_line
        MOV R0, "b.......a.......d.......h......."
        JSR chart_line
        MOV R0, "b.......b.......d...b...D------."
        JSR chart_line
        MOV R0, "b.......d.......b...a...D------."
        JSR chart_line
        MOV R0, "h.......h.......b...a...B------."
        JSR chart_line
        MOV R0, "a.......b.......a...d...B------."
        JSR chart_line
        MOV R0, "b...........a...B------.A------."
        JSR chart_line
        MOV R0, "b...........d...B------.A------."
        JSR chart_line
        MOV R0, "b...b...a...b...a...b...B------."
        JSR chart_line
        MOV R0, "a...b...a...b...a...a...A------."
        JSR chart_line
        MOV R0, "b...b...a...b...a...b...B------."
        JSR chart_line
        MOV R0, "a...b...a...b...a...a...A------."
        JSR chart_line
        MOV R0, "a.......a.......b...a...B------."
        JSR chart_line
        MOV R0, "a.......b.......a...d...B------."
        JSR chart_line
        MOV R0, "b...........a...B------.A------."
        JSR chart_line
        MOV R0, "b...........d...B------.A------."
        JSR chart_line
        MOV R0, "b...b...a...b...a...b...B------."
        JSR chart_line
        MOV R0, "a...b...a...b...a...a...A------."
        JSR chart_line
        MOV R0, "b...b...a...b...a...b...B------."
        JSR chart_line
        MOV R0, "a...b...a...b...a...a...A------."
        JSR chart_line
        MOV R0, "a.......a.......b...a...B------."
        JSR chart_line
        MOV R0, "a.......b.......a...d...B------."
        JSR chart_line
        MOV R0, "d.......d.......h...d...H------."
        JSR chart_line
        MOV R0, "d.......h.......d...b...A------."
        JSR chart_line
        MOV R0, "a...........d...H------.D------."
        JSR chart_line
        MOV R0, "h...........b...A------.D------."
        JSR chart_line
        MOV R0, "h...h...d...h...d...h...H------."
        JSR chart_line
        MOV R0, "d...h...d...h...d...d...D------."
        JSR chart_line
        MOV R0, "B--------------.D--------------."
        JSR chart_line
        MOV R0, "B----------------------........."
        JSR chart_line
        RTS

; bellows, hard: 245 notes
ch_7:
        MOV R0, "................b...d...b...d..."
        JSR chart_line
        MOV R0, "h...d...h...b...a...b...d...b..."
        JSR chart_line
        MOV R0, "d..b..d.h..b..d.H--.D--.H------."
        JSR chart_line
        MOV R0, "d..h..b.d..b..a.D--.B--.A------."
        JSR chart_line
        MOV R0, "b..a..b.d..h..b.D--.B--.D------."
        JSR chart_line
        MOV R0, "b..d..h.b..a..d.B--.A--.D------."
        JSR chart_line
        MOV R0, "D----.B----.A--.B------.A------."
        JSR chart_line
        MOV R0, "B----.D----.B--.A------.D------."
        JSR chart_line
        MOV R0, "i..ba.d.b..dB--.i.b.B--.B------."
        JSR chart_line
        MOV R0, "i..bd.b.d..hB--.i.b.A--.A------."
        JSR chart_line
        MOV R0, "f..db.a.d..hD--.f.d.D--.D------."
        JSR chart_line
        MOV R0, "f..dh.d.h..bD--.f.d.B--.B------."
        JSR chart_line
        MOV R0, "b..a..b.d..h..b.D--.B--.D------."
        JSR chart_line
        MOV R0, "b..d..h.b..a..d.B--.A--.D------."
        JSR chart_line
        MOV R0, "D----.B----.A--.B------.A------."
        JSR chart_line
        MOV R0, "B----.D----.B--.A------.D------."
        JSR chart_line
        MOV R0, "i..ba.d.b..dB--.i.b.B--.B------."
        JSR chart_line
        MOV R0, "i..bd.b.d..hB--.i.b.A--.A------."
        JSR chart_line
        MOV R0, "f..db.a.d..hD--.f.d.D--.D------."
        JSR chart_line
        MOV R0, "f..dh.d.h..bD--.f.d.B--.B------."
        JSR chart_line
        MOV R0, "b..a..b.d..h..b.D--.B--.D------."
        JSR chart_line
        MOV R0, "b..d..h.b..a..d.B--.A--.D------."
        JSR chart_line
        MOV R0, "h..d..h.b..d..h.B--.A--.B------."
        JSR chart_line
        MOV R0, "a..b..d.h..d..b.A--.D--.B------."
        JSR chart_line
        MOV R0, "B----.A----.D--.H------.D------."
        JSR chart_line
        MOV R0, "H----.B----.A--.D------.B------."
        JSR chart_line
        MOV R0, "f..hd.b.a..bA--.f.h.H--.H------."
        JSR chart_line
        MOV R0, "f..hb.a.b..dH--.f.h.D--.D------."
        JSR chart_line
        MOV R0, "B--------------.D--------------."
        JSR chart_line
        MOV R0, "B----------------------........."
        JSR chart_line
        RTS

; molten, easy: 217 notes
ch_8:
        MOV R0, "................b.......a......."
        JSR chart_line
        MOV R0, "b.......a.......d.......h......."
        JSR chart_line
        MOV R0, "b...b...a...d...h...b...A------."
        JSR chart_line
        MOV R0, "a...b...a...b...a...a...A------."
        JSR chart_line
        MOV R0, "a...a...d...b...d...h...D------."
        JSR chart_line
        MOV R0, "d...h...d...h...d...d...D------."
        JSR chart_line
        MOV R0, "b...b...A------.B------.D------."
        JSR chart_line
        MOV R0, "h...d...B------.D------.B------."
        JSR chart_line
        MOV R0, "a...d...h...b...d...h...D------."
        JSR chart_line
        MOV R0, "b...a...b...a...b...d...B------."
        JSR chart_line
        MOV R0, "a...d...h...b...d...h...D------."
        JSR chart_line
        MOV R0, "b...a...b...a...b...d...B------."
        JSR chart_line
        MOV R0, "a...a...d...b...d...h...D------."
        JSR chart_line
        MOV R0, "d...h...d...h...d...d...D------."
        JSR chart_line
        MOV R0, "b...b...A------.B------.D------."
        JSR chart_line
        MOV R0, "h...d...B------.D------.B------."
        JSR chart_line
        MOV R0, "a...d...h...b...d...h...D------."
        JSR chart_line
        MOV R0, "b...a...b...a...b...d...B------."
        JSR chart_line
        MOV R0, "a...d...h...b...d...h...D------."
        JSR chart_line
        MOV R0, "b...a...b...a...b...d...B------."
        JSR chart_line
        MOV R0, "a...a...d...b...d...h...D------."
        JSR chart_line
        MOV R0, "d...h...d...h...d...d...D------."
        JSR chart_line
        MOV R0, "d...d...b...a...b...d...B------."
        JSR chart_line
        MOV R0, "b...d...b...d...b...b...B------."
        JSR chart_line
        MOV R0, "a...a...D------.H------.B------."
        JSR chart_line
        MOV R0, "d...b...A------.B------.A------."
        JSR chart_line
        MOV R0, "d...b...d...h...b...d...B------."
        JSR chart_line
        MOV R0, "a...d...h...d...h...b...A------."
        JSR chart_line
        MOV R0, "d...b...d...h...b...d...B------."
        JSR chart_line
        MOV R0, "a...d...h...d...h...b...A------."
        JSR chart_line
        MOV R0, "d...d...B------.D------.H------."
        JSR chart_line
        MOV R0, "b...a...D------.H------.D------."
        JSR chart_line
        MOV R0, "b...a...b...d...h...b...A------."
        JSR chart_line
        MOV R0, "d...b...d...b...d...h...D------."
        JSR chart_line
        MOV R0, "B--------------.D--------------."
        JSR chart_line
        MOV R0, "B----------------------........."
        JSR chart_line
        RTS

; molten, hard: 357 notes
ch_9:
        MOV R0, "................b...d...b...d..."
        JSR chart_line
        MOV R0, "h...d...h...b...a...b...d...b..."
        JSR chart_line
        MOV R0, "d.b.d.h.d.b.D--.h.d.h.d.D------."
        JSR chart_line
        MOV R0, "d.h.b.a.d.h.B--.a.d.h.b.A------."
        JSR chart_line
        MOV R0, "a.d.h.b.a.d.H--.b.a.b.a.A------."
        JSR chart_line
        MOV R0, "a.b.d.b.a.b.D--.b.a.b.d.B------."
        JSR chart_line
        MOV R0, "A--.A--.D------.H------.B------."
        JSR chart_line
        MOV R0, "D--.B--.A------.B------.A------."
        JSR chart_line
        MOV R0, "f.hdb.d.b.d.h.h.B--.d.b.D------."
        JSR chart_line
        MOV R0, "f.dba.b.d.b.d.h.B--.d.h.D------."
        JSR chart_line
        MOV R0, "f.dba.b.a.b.d.d.H--.b.a.B------."
        JSR chart_line
        MOV R0, "i.bad.h.b.a.b.d.H--.b.d.B------."
        JSR chart_line
        MOV R0, "a.d.h.b.a.d.H--.b.a.b.a.A------."
        JSR chart_line
        MOV R0, "a.b.d.b.a.b.D--.b.a.b.d.B------."
        JSR chart_line
        MOV R0, "A--.A--.D------.H------.B------."
        JSR chart_line
        MOV R0, "D--.B--.A------.B------.A------."
        JSR chart_line
        MOV R0, "f.hdb.d.b.d.h.h.B--.d.b.D------."
        JSR chart_line
        MOV R0, "f.dba.b.d.b.d.h.B--.d.h.D------."
        JSR chart_line
        MOV R0, "f.dba.b.a.b.d.d.H--.b.a.B------."
        JSR chart_line
        MOV R0, "i.bad.h.b.a.b.d.H--.b.d.B------."
        JSR chart_line
        MOV R0, "a.d.h.b.a.d.H--.b.a.b.a.A------."
        JSR chart_line
        MOV R0, "a.b.d.b.a.b.D--.b.a.b.d.B------."
        JSR chart_line
        MOV R0, "b.a.b.d.b.a.B--.d.b.d.b.B------."
        JSR chart_line
        MOV R0, "b.d.h.d.b.d.H--.d.b.d.h.D------."
        JSR chart_line
        MOV R0, "B--.B--.A------.B------.D------."
        JSR chart_line
        MOV R0, "H--.D--.B------.D------.B------."
        JSR chart_line
        MOV R0, "i.bad.h.d.h.b.b.D--.h.d.H------."
        JSR chart_line
        MOV R0, "f.hdb.d.h.d.h.b.D--.h.b.A------."
        JSR chart_line
        MOV R0, "f.hdb.d.b.d.h.h.B--.d.b.D------."
        JSR chart_line
        MOV R0, "f.dba.b.d.b.d.h.B--.d.h.D------."
        JSR chart_line
        MOV R0, "B--.B--.A------.B------.D------."
        JSR chart_line
        MOV R0, "H--.D--.B------.D------.B------."
        JSR chart_line
        MOV R0, "i.bad.h.d.h.b.b.D--.h.d.H------."
        JSR chart_line
        MOV R0, "f.hdb.d.h.d.h.b.D--.h.b.A------."
        JSR chart_line
        MOV R0, "D--------------.H--------------."
        JSR chart_line
        MOV R0, "D----------------------........."
        JSR chart_line
        RTS
