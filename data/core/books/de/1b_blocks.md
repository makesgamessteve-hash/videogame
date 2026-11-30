# KITE-Blöcke

Mit Blöcken baust du am leichtesten ein Spiel. Du tippst nichts: Du ziehst bunte Blöcke und steckst sie zusammen wie Bausteine. Öffne Pixel Garden (Blocks) oder Bug Catcher auf dem KITE zum Ausprobieren.

## So gehen Blöcke

- Wähle oben links eine Farbe: Ereignisse, Spieler, Aussehen, Klang, Steuerung, Variablen, Spiel oder Rechnen.
- Zieh einen Block in die große Fläche rechts.
- Lass ihn unter einem anderen Block los, dann rastet er ein.
- Tippe auf ein weißes Feld, um eine Zahl oder ein Wort zu ändern. Tippe auf ein dunkles Feld, um etwas anderes zu wählen.
- Zieh einen Block zurück nach links oder auf das X, um ihn wegzuwerfen.

Jedes Skript beginnt mit einem orangen Ereignis-Block. Blöcke ohne Ereignis sehen dunkler aus und tun nichts.

Drück auf Python, um den echten Code zu sehen, zu dem deine Blöcke werden. Tippe einen Block an und seine Zeilen leuchten auf! Dieses Programm:

- wenn ein Level startet
- Tempo auf 2
- sage Los!

ist dieses Python:

```python
from kite import *

def on_level_start(number):
    player.speed = 2
    say("Los!")
```

## Ereignisse

Ereignisse sagen, WANN Blöcke laufen.

- wenn ein Level startet: einmal am Anfang jedes Levels.
- jedes Bild: 60-mal in jeder Sekunde.
- wenn A gedrückt: jedes Mal, wenn eine Taste gedrückt wird.
- wie Gegner laufen: für jeden Gegner, in jedem Bild.
- wenn ich etwas einsammle / wenn ein Gegner repariert ist: direkt danach.
- beim Zeichnen: um zusätzliche Dinge über das Spiel zu malen.

```python
from kite import *

def update():
    if btnp(A):
        say("A gedrückt!")
```

## Spieler und Aussehen

Blaue Blöcke verändern dich: Tempo, Herzen, Kraft und wo du stehst. Lila Blöcke verändern, was du siehst: etwas sagen, die Hintergrundfarbe oder das Spielerbild ändern, Text schreiben, Kreise malen.

```python
from kite import *

def on_level_start(number):
    player.max_hp = 5
    player.speed = 2
    game.background = 12
```

## Klang

Rosa Blöcke spielen Töne. Ein Ton braucht eine Höhe (440 ist der Ton A) und wie viele Sekunden er dauert.

```python
from kite import *

def on_collect(thing):
    sfx(880, 0.1, "square")
```

## Steuerung

- wiederhole 3 mal: führt die Blöcke darin dreimal aus.
- falls: führt die Blöcke darin nur aus, wenn der grüne oder gelbe Block in seinem Loch wahr ist.
- falls ... sonst: die eine Gruppe, wenn es wahr ist, die andere, wenn nicht.

```python
from kite import *

def on_level_start(number):
    for count in range(3):
        say("Hurra!")
```

## Variablen

Eine Variable ist eine Kiste mit Namen, die sich eine Zahl merkt. Mach eine mit + Neue Variable. Dann setze sie, ändere sie oder steck sie in einen anderen Block.

```python
from kite import *

caught = 0

def on_collect(thing):
    global caught
    caught += 1
    say(str(caught))
```

## Spiel und Rechnen

Grüne Blöcke wissen über das Spiel Bescheid: Punkte, Herzen, die Levelnummer, wo du bist, wie weit ein Gegner weg ist und ob der Boss noch da ist. Lass Gegner dich jagen, gib Punkte, lass Dinge erscheinen oder spring ins nächste Level.

Hellgrüne Rechen-Blöcke rechnen: + - * /, Zufallszahlen, Vergleiche mit < > = und Wörter verbinden.

```python
from kite import *

def enemy_think(thing):
    if randint(1, 6) == 1:
        chase(thing, 2)
    else:
        wander(thing, 1)
```

## Bereit für Text?

Wenn deine Skripte groß werden, drück auf Wandeln. Deine Kassette wird zu einer Python-Kassette mit genau dem Code, den du in der Python-Ansicht gesehen hast. Lies danach das Buch KITE Python!
