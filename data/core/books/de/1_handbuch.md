# KITE-16 Handbuch

Mein liebes Enkelkind, dieser Computer gehört jetzt dir. Ich habe viele Jahre lang Spiele darauf gebaut. Diese Bücher bringen dir alles bei, was ich weiß. Fang hier an!

## Einschalten

Setz dich an den Schreibtisch und drück die Benutzen-Taste. Der KITE-16 begrüßt dich mit seinem Desktop. Jedes Bild ist ein Programm:

- Module: alle deine Spielmodule
- Code: schreib das Programm eines Moduls
- Grafik und Anim: zeichne Sprites
- Level: baue die Räume
- Klang und Musik: mach Krach!
- Bibliothek: leih dir etwas aus meiner Sammlung
- Start: spiel das Modul

## Dein erstes Modul

Öffne Module und wähle Pixel Garden (Blocks). Du siehst seine Blöcke. Ändere eine Zahl und drück Start. Spiel ein bisschen, dann drück Esc, um zurückzukommen. So funktioniert alles Spielemachen: ändern, starten, schauen, wiederholen.

## Der Bildschirm

Ein Modul malt auf einen Bildschirm, der 240 Punkte breit und 135 Punkte hoch ist. Die Ecke oben links ist x = 0, y = 0. Farben sind Zahlen von 0 bis 31.

```python
cls(1)
rectfill(10, 10, 50, 30, 8)
text("HALLO", 14, 20, 7)
```

## Speichern

Drück Sichern (oder Strg+S). Beispiele werden in ein Modul namens my_ und der Name kopiert, so kannst du die Originale nie kaputt machen. Probier so viel aus, wie du willst!

## Wenn etwas kaputtgeht

Jeder Programmierer macht den ganzen Tag Fehler. Das ist normal! Der KITE-16 markiert die Zeile rot und sagt dir, was schiefging. Lies die Meldung, repariere die Zeile, starte noch einmal.
