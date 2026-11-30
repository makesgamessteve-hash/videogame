# Pixel, Voxel und Animation

Ein Spiel braucht Bilder! Der KITE-16 malt mit Sprites: kleinen Bildern aus 16 mal 16 Punkten.

## Die Grafik-App

Öffne ein Modul und wähle Grafik. Das große Quadrat ist das Sprite, das du malst. Rechts ist das ganze Sprite-Blatt. Klick dort auf ein Feld, um ein Sprite auszuwählen.

- pen malt einen Punkt
- fill gießt Farbe in eine Fläche
- erase macht Punkte durchsichtig
- pick nimmt eine Farbe aus dem Sprite

## Gute Pixelkunst

Fang mit einem dunklen Umriss an. Nimm wenige Farben. Gib deiner Heldin große Augen, damit man sieht, wohin sie schaut. Gegner sollen anders aussehen als Freunde!

## Animation

Öffne Anim. Eine Animation ist eine Liste von Sprite-Nummern und eine Geschwindigkeit. Drück new und dann add. Zwei Bilder, die sich ein bisschen unterscheiden, wirken schon lebendig.

## Sprites im Code

spr malt das Sprite Nummer n an x, y.

```python
def draw():
    cls(3)
    spr(8, 100, 60)
```

## Voxel

Voxel sind 3D-Pixel, wie winzige Bauklötze. In der Bibliothek gibt es Voxel-Modelle: Bäume, Truhen, Kristalle. Eines Tages, wenn du in deine Spiele hineingehst, wirst du sie überall um dich herum sehen ...
