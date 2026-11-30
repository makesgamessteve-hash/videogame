; Hello, Assembler!  A bouncing pixel, drawn by writing straight into video memory.
; Video memory starts at address 32768 (0x8000): one number per pixel, 240 per row.
; R0 = x, R1 = y, R2 = x speed, R3 = y speed

        MOV R0, 20
        MOV R1, 30
        MOV R2, 1
        MOV R3, 1
        SYS cls, 1
        SYS text, "HELLO, ASSEMBLER!", 52, 60, 10
loop:   MUL R4, R1, 240        ; address = 0x8000 + y * 240 + x
        ADD R4, R4, R0
        ADD R4, R4, 0x8000
        STORE R4, 12           ; light blue pixel
        ADD R0, R0, R2
        ADD R1, R1, R3
        JLT R0, 1, flipx       ; bounce off the edges
        JGT R0, 238, flipx
check_y: JLT R1, 1, flipy
        JGT R1, 133, flipy
        FRAME                  ; wait for the next frame
        JMP loop
flipx:  NEG R2, R2
        JMP check_y
flipy:  NEG R3, R3
        FRAME
        JMP loop
