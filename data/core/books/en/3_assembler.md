# KITE Assembler

Deep inside, the KITE-16 only understands tiny instructions. Every Python program becomes these instructions. Assembler lets you write them yourself!

## Registers

The KITE-16 has registers R0 to R31. A register is like a very fast variable.

```asm
MOV R0, 5
MOV R1, 7
ADD R2, R0, R1
SYS print, R2
```

## Jumping

A label is a name followed by a colon. JMP jumps to a label. JNZ jumps if a register is not zero.

```asm
        MOV R0, 3
loop:   SYS print, R0
        SUB R0, R0, 1
        JNZ R0, loop
```

## Comparing

JEQ, JNE, JLT, JLE, JGT and JGE compare two values and jump.

```asm
    MOV R0, 10
    JGT R0, 5, big
    SYS print, "small"
    HALT
big: SYS print, "big"
```

## Video memory

The screen lives in memory! Address 32768 is the top left dot. Each row has 240 dots. STORE writes a colour.

```asm
    MOV R0, 32768
    MOV R1, 0
row: STORE R0, 8
    ADD R0, R0, 1
    ADD R1, R1, 1
    JLT R1, 240, row
```

## Waiting for the next frame

FRAME pauses until the next picture. Put it in your main loop.

```asm
    MOV R0, 0
l:  SYS cls, 1
    SYS circ, R0, 60, 5, 9
    ADD R0, R0, 1
    FRAME
    JMP l
```

## Calling KITE functions

SYS calls a KITE function and forgets the answer. CALL keeps it: CALL R3, abs, -5 puts 5 into R3.

```asm
CALL R3, abs, -5
SYS print, R3
```

## Show me the assembly

In the code editor press F7 (or Asm). You will see the instructions your Python became. Try it with a tiny program!
