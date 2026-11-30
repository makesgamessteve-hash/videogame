# Spieldesign

Jedes gute Spiel hat vier Dinge: Level, Gegner, einen Endgegner und Beute oder Verbesserungen. Der KITE-16 prüft, ob dein Modul alle vier hat, bevor der Blitz dich hineinziehen kann.

## Level

Ein Level besteht aus Zeilen von Buchstaben in der Level-App. # kann eine Wand sein, P ist der Start, X der Ausgang. Mach das erste Level leicht und das letzte schwer.

## Gegner

Gegner machen ein Spiel spannend. Gib ihnen hp (wie viele Treffer sie aushalten), speed und power (wie sehr sie wehtun). Ein langsamer Gegner mit viel hp fühlt sich ganz anders an als ein schneller, schwacher!

## Der Endgegner

Der Endgegner bewacht den Ausgang. Man muss ihn zuerst besiegen. Mach ihn größer, gib ihm mehr hp und gib ihm einen Namen!

## Beute und Verbesserungen

Münzen erhöhen die Punkte. Verbesserungen machen dich stärker: hp gibt mehr Herzen, speed macht schneller, power trifft härter. Versteck sie an Orten, die es wert sind, erkundet zu werden.

## Gleichgewicht

Ist ein Spiel zu schwer, geben Spieler auf. Ist es zu leicht, wird es langweilig. Lies die Bewertungen im KITE-Net: Die Spieler sagen es dir!

## Die Regeln ändern

Dein Code kann das Kit verändern. on_level_start läuft am Anfang jedes Levels.

```python
def on_level_start(n):
    print("Level", n + 1)
```

Mit enemy_think schreibst du dein eigenes Gegnerhirn. Schau dir Dungeon Dash als Beispiel an!
