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
