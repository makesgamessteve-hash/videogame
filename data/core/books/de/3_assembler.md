# KITE Assembler

Ganz tief drinnen versteht der KITE-16 nur winzige Befehle. Jedes Python-Programm wird zu solchen Befehlen. Mit Assembler schreibst du sie selbst!

## Register

Der KITE-16 hat die Register R0 bis R31. Ein Register ist wie eine sehr schnelle Variable.

```asm
MOV R0, 5
MOV R1, 7
ADD R2, R0, R1
SYS print, R2
```

## Springen

Eine Marke ist ein Name mit einem Doppelpunkt. JMP springt zu einer Marke. JNZ springt, wenn ein Register nicht null ist.

```asm
        MOV R0, 3
loop:   SYS print, R0
        SUB R0, R0, 1
        JNZ R0, loop
```

## Vergleichen

JEQ, JNE, JLT, JLE, JGT und JGE vergleichen zwei Werte und springen.

```asm
    MOV R0, 10
    JGT R0, 5, gross
    SYS print, "klein"
    HALT
gross: SYS print, "gross"
```

## Bildspeicher

Der Bildschirm wohnt im Speicher! Adresse 32768 ist der Punkt oben links. Jede Zeile hat 240 Punkte. STORE schreibt eine Farbe.

```asm
    MOV R0, 32768
    MOV R1, 0
row: STORE R0, 8
    ADD R0, R0, 1
    ADD R1, R1, 1
    JLT R1, 240, row
```

## Auf das nächste Bild warten

FRAME wartet bis zum nächsten Bild. Schreib es in deine Hauptschleife.

```asm
    MOV R0, 0
l:  SYS cls, 1
    SYS circ, R0, 60, 5, 9
    ADD R0, R0, 1
    FRAME
    JMP l
```

## KITE-Funktionen aufrufen

SYS ruft eine KITE-Funktion auf und vergisst die Antwort. CALL behält sie: CALL R3, abs, -5 legt 5 in R3.

```asm
CALL R3, abs, -5
SYS print, R3
```

## Zeig mir den Assembler

Drück im Code-Editor F7 (oder Asm). Dann siehst du die Befehle, zu denen dein Python wurde. Probier es mit einem kleinen Programm!
