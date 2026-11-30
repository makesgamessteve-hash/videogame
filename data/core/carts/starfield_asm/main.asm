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
