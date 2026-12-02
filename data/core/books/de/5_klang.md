# Musik und Klang

Spiele ohne Klang fühlen sich leer an. Der KITE-16 hat einen Synthesizer: Er macht Klänge aus Wellen.

## Wellen

- square klingt wie alte Videospiele
- triangle ist weicher
- saw ist summend
- sine ist rein wie ein Pfiff
- noise ist für Explosionen und Trommeln

## Soundeffekte

sfx spielt einen Ton: Tonhöhe in Hertz, Länge in Sekunden und eine Welle.

```python
sfx(440, 0.2, "square")
sfx(880, 0.1, "triangle")
```

## Die Klang-App

Mach Klänge mit Namen wie jump oder coin. Drück new für eine neue Idee und mutate, um sie ein wenig zu verändern. Dann spiel sie im Code mit ihrem Namen ab, zum Beispiel sfx("jump").

## Hüllkurve

a, d, s und r formen einen Klang: attack sagt, wie schnell er beginnt, decay, wie schnell er fällt, sustain, wie laut er bleibt, release, wie langsam er verklingt.

## Musik

Die Musik-App ist eine Notenrolle. Jede Zeile ist ein Ton, jede Spalte ein Schritt. Klick, um Noten hinzuzufügen. Ein Lied hat bis zu vier Spuren: Melodie, Bass und Schlagzeug klingen zusammen toll.

```python
def update():
    if btnp(A):
        sfx(660, 0.1)
```

## Ein Lied abspielen

Ein Modul spielt eines seiner Lieder mit music und hält es mit music() an.

Musik hält Schritt mit den Bildern: bei 60 Bildern pro Sekunde dauert ein Schritt 900 / bpm Bilder. Nimm ein bpm wie 150 (6 Bilder) oder 180 (5 Bilder), dann kann ein Rhythmusspiel Bilder zählen und bleibt im Takt.
