; The KITE-16's own boot screen. Grandma Ada wrote it in a hurry - and now it hangs!
; Run it and read the message. Hint: every loop that waits must let the KITE show a picture.
; R0 = how full the bar is, R1 = row, R4 = address in video memory (0x8000 + y * 240 + x)

        MOV R0, 0
        SYS cls, 1
        SYS text, "KITE-16 STARTING...", 44, 50, 7
bar:    MOV R1, 70
row:    MUL R4, R1, 240
        ADD R4, R4, R0
        ADD R4, R4, 0x8020     ; the bar starts 32 pixels from the left
        STORE R4, 11
        ADD R1, R1, 1
        JLT R1, 76, row
        ADD R0, R0, 1
        FRAME                  ; show the picture, then go on
        JLT R0, 176, bar
        SYS text, "READY!", 96, 90, 11
idle:   JMP idle               ; wait here forever... but without FRAME the KITE gets stuck
