# KITE Python

Python ist eine freundliche Sprache. Echte Programmierer benutzen sie jeden Tag. Alles, was du hier lernst, funktioniert auch auf einem echten Computer!

## Ausgeben

print zeigt eine Nachricht in der Konsole unten am KITE.

```python
print("Hallo!")
print(2 + 3)
```

## Variablen

Eine Variable ist eine Kiste mit einem Namen. Leg einen Wert hinein und hol ihn später wieder heraus.

```python
muenzen = 3
muenzen = muenzen + 1
print(muenzen)
```

## Entscheidungen

if prüft etwas. Die Zeilen, die dazugehören, sind um vier Leerzeichen eingerückt.

```python
hp = 2
if hp <= 0:
    print("Game over")
else:
    print("Noch am Leben")
```

## Schleifen

for wiederholt etwas. range(5) zählt 0, 1, 2, 3, 4.

```python
for i in range(5):
    print(i * i)
```

while wiederholt, solange etwas wahr ist.

```python
n = 1
while n < 100:
    n = n * 2
print(n)
```

## Listen

Eine Liste enthält viele Werte in einer Reihenfolge. Zähl ab 0!

```python
tiere = ["Katze", "Hund"]
tiere.append("Fisch")
print(tiere[0], len(tiere))
```

## Funktionen

def macht deinen eigenen Befehl. return gibt einen Wert zurück.

```python
def doppelt(x):
    return x * 2

print(doppelt(21))
```

## In jedem Bild zeichnen

Wenn dein Modul eine Funktion namens draw hat, führt der KITE sie 60 Mal pro Sekunde aus. update läuft davor.

```python
x = 0

def update():
    global x
    x = (x + 1) % 240

def draw():
    cls(1)
    circfill(x, 60, 6, 10)
```

## Tasten

btn(LEFT), btn(RIGHT), btn(UP) und btn(DOWN) sind die Pfeiltasten. btn(A) ist Z oder Leertaste. btnp ist nur im ersten Bild eines Tastendrucks wahr.

```python
y = 60

def update():
    global y
    if btn(UP):
        y -= 1
    if btn(DOWN):
        y += 1

def draw():
    cls(0)
    spr(0, 100, y)
```

## Was KITE Python weglässt

class, lambda, try und ein paar andere große Dinge gibt es in KITE Python noch nicht. Für deine ersten Spiele brauchst du sie nicht.
