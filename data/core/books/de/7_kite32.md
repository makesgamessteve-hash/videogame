# Der KITE-32

Der KITE-32 ist der große Bruder des KITE-16. Große Spiele nutzen ihn: Bauernhöfe, Verliese, Weltraumkämpfe. Ein Cart wünscht ihn sich mit "machine": "kite32" in cart.json.

## Was größer ist

- Der Bildschirm hat 320 mal 180 Pixel.
- Es gibt 64 Farben, und pal ändert jede davon.
- Er ist fünfmal so schnell.
- Drei Knöpfe mehr: C, D und START, und die Maus.
- Spiele können sich mit save und load etwas merken.

```python
pal(40, 0xFFAA00)
cls(40)
best = load("best", 0)
save("best", best + 1)
print(best)
```

## Große Sprites

spr kann ein Sprite zeichnen, das mehrere Felder breit und hoch ist. sspr nimmt einen beliebigen Teil des Sprite-Blatts und streckt ihn.

```python
cls(1)
spr(0, 10, 10, False, 2, 2)
sspr(0, 0, 16, 16, 60, 10,
     48, 48)
```

## Die Maus

mouse_x und mouse_y sagen, wo die Maus ist. mouse_btn(0) ist die linke Taste, mouse_btnp nur im ersten Bild.

```python
def draw():
    cls(0)
    x = mouse_x()
    y = mouse_y()
    circ(x, y, 4, 7)
    if mouse_btn(0):
        pset(x, y, 8)
```

## Zwei Sprachen

tr findet den Text in der Sprache des Spielers in den "strings" des Carts. GORE ist False, wenn der Spieler Blut in den Optionen ausgeschaltet hat, also frag immer zuerst.

```python
print(tr("hello"))
if GORE:
    print("platsch!")
```

## Der Raycaster-Chip

Dieser Chip zeichnet eine Karte aus Buchstaben in der Ich-Perspektive, wie alte Shooter. r3_tile sagt, wie jeder Buchstabe aussieht: Sprites für Wand, Boden und Decke, und ob er eine Tür ist.

```python
r3_tile("#", 2, -1, -1)
r3_tile(".", -1, 0, 1)
r3_map(["#####",
        "#...#",
        "#####"])
r3_cam(1.5, 1.5, 0)
r3_draw()
```

## Herumlaufen

r3_solid sagt dir, ob eine Stelle in einer Wand liegt. r3_ray misst, wie weit du sehen kannst, das ist toll zum Schießen. r3_sprite stellt Monster und Schätze in die Welt.

```python
r3_tile("#", 2, -1, -1)
r3_map(["####", "#..#",
        "####"])
d = r3_ray(1.5, 1.5, 0)
print(d, r3_solid(0, 0))
r3_sprite(2.5, 1.5, 8)
r3_draw()
```

## Der Vektor-Chip

Dieser Chip zeichnet deine eigenen 3D-Modelle. Ein Mesh ist eine Liste von Ecken (v3_vert) und Dreiecken dazwischen (v3_face). Geh um jedes Dreieck gegen den Uhrzeigersinn, von außen gesehen.

```python
s = v3_mesh()
a = v3_vert(s, 0, 1, 0)
b = v3_vert(s, -1, -1, 0)
c = v3_vert(s, 1, -1, 0)
v3_face(s, a, b, c, 12)
v3_cam(0, 0, -4)
v3_draw(s, 0, 0, 0)
v3_render()
```

## Laser und Sterne

v3_line zeichnet eine 3D-Linie und v3_point einen einzelnen Stern. v3_sx und v3_sy sagen, wo ein Punkt auf dem Bildschirm landet, für Zielrahmen.

```python
cls(0)
v3_cam(0, 0, -5)
v3_point(1, 1, 3, 7)
v3_line(0, -1, 0,
        0, -1, 20, 8)
v3_render()
print(v3_sx(0, 0, 0))
```
