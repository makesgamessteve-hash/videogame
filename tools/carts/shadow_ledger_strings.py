#!/usr/bin/env python3
"""Writes data/core/carts/shadow_ledger/cart.json with its English and German texts (length-checked).

Run from the repository root:  python3 tools/carts/shadow_ledger_strings.py
Each entry is (English, German, most letters that fit where the game shows it).
"""
import json
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")

S = {
    "title": ("SHADOW LEDGER", "DAS SCHATTENBUCH", 25),
    "tagline": ("Steal back what was stolen.", "Hol zurück, was gestohlen wurde.", 37),
    "keys1": ("Arrows: pick a place   A: go", "Pfeile: Ort wählen   A: los", 37),
    "press": ("Press A", "Drück A", 14),
    "locked": ("locked", "gesperrt", 10),
    "chapter": ("Part", "Teil", 6),
    "lvl0": ("Hale Gardens", "Hales Gärten", 13),
    "lvl1": ("The Study", "Das Kontor", 13),
    "lvl2": ("The Docks", "Der Hafen", 13),
    "lvl3": ("Customs House", "Das Zollhaus", 13),
    "lvl4": ("Bank Hall", "Die Bankhalle", 13),
    "lvl5": ("The Vault", "Der Tresor", 13),
    "story0_0": ("Magistrate Corvin Hale stole the", "Magistrat Corvin Hale stahl das", 37),
    "story0_1": ("city ledger: every debt the poor", "Stadtbuch: jede Schuld der Armen", 37),
    "story0_2": ("owe, and the power to call it in.", "und die Macht, sie einzutreiben.", 37),
    "story0_3": ("Sable slips over his garden wall.", "Sable klettert über seine Mauer.", 37),
    "story0_4": ("A torn page waits in his pavilion.", "Im Pavillon wartet eine Seite.", 37),
    "hint0": ("Stay in shadow. Light gives you away.", "Bleib im Schatten. Licht verrät dich.", 37),
    "story1_0": ("The page names his study: Hale", "Die Seite nennt sein Kontor: Hale", 37),
    "story1_1": ("keeps his ledger notes in there.", "verwahrt dort seine Notizen.", 37),
    "story1_2": ("Find a key. A locked door opens", "Finde einen Schlüssel. Eine Tür", 37),
    "story1_3": ("when you walk into it with one.", "geht auf, wenn du hineinläufst.", 37),
    "story1_4": ("Then slip out by the cellar.", "Dann raus durch den Keller.", 37),
    "hint1": ("C throws a coin: guards go to look.", "C wirft Münzen: Wachen sehen nach.", 37),
    "story2_0": ("The notes say the ledger left by", "Laut den Notizen ging das Buch per", 37),
    "story2_1": ("boat. At the docks, Hale's men", "Schiff. Am Hafen bewachen Hales", 37),
    "story2_2": ("guard the harbour master's chest.", "Leute die Kiste des Hafenmeisters.", 37),
    "story2_3": ("Lamps burn on the piers and the", "Lampen brennen auf den Stegen, das", 37),
    "story2_4": ("water is cold. Keep to the crates.", "Wasser ist kalt. Bleib bei Kisten.", 37),
    "hint2": ("Hold B to run. Running is loud!", "B halten: rennen. Rennen ist laut!", 37),
    "story3_0": ("The chest held a customs seal: the", "In der Kiste lag ein Zollsiegel.", 37),
    "story3_1": ("ledger was weighed and stamped at", "Das Buch wurde im Zollhaus gewogen", 37),
    "story3_2": ("the Customs House, then sent on.", "und gestempelt, dann weitergeschickt.", 37),
    "story3_3": ("Two keys, two doors. Take the", "Zwei Schlüssel, zwei Türen. Hol die", 37),
    "story3_4": ("receipt that says where it went.", "Quittung, die sagt, wohin es ging.", 37),
    "hint3": ("D drops smoke. No eye sees through.", "D: Rauch. Niemand sieht hindurch.", 37),
    "story4_0": ("The receipt: the Merchants' Bank.", "Die Quittung: die Händlerbank.", 37),
    "story4_1": ("Its hall is bright marble with few", "Ihre Halle ist heller Marmor mit", 37),
    "story4_2": ("shadows, and Hale's guards walk it", "wenig Schatten. Hales Wachen gehen", 37),
    "story4_3": ("all night. The vault plan lies in", "die ganze Nacht. Der Tresorplan", 37),
    "story4_4": ("the clerk's locked office.", "liegt im Schreiberzimmer.", 37),
    "hint4": ("A from behind: a guard sleeps it off.", "A von hinten: die Wache schläft ein.", 37),
    "story5_0": ("Under the bank lies the vault.", "Unter der Bank liegt der Tresor.", 37),
    "story5_1": ("The Shadow Ledger rests there,", "Dort ruht das Schattenbuch, hinter", 37),
    "story5_2": ("behind one locked door and six", "einer Tür und sechs von Hales", 37),
    "story5_3": ("of Hale's best. Take it, and the", "Besten. Nimm es, und die Schulden", 37),
    "story5_4": ("city's debts are its own again.", "der Stadt gehören wieder ihr.", 37),
    "hint5": ("A guard found asleep alarms the rest.", "Schlafende Wachen wecken Verdacht.", 37),
    "hint_keys": ("Arrows sneak  B run  A knock out", "Pfeile schleichen B rennen A K.o.", 37),
    "hint_keys2": ("C coin  D smoke  START pause", "C Münze  D Rauch  START Pause", 37),
    "goal": ("Take what you came for, then get out.", "Hol, weshalb du kamst, dann raus.", 38),
    "got_key": ("A key!", "Ein Schlüssel!", 38),
    "got_loot": ("Loot!", "Beute!", 38),
    "got_page": ("Got it! Now find the way out.", "Hab sie! Jetzt zum Ausgang.", 38),
    "got_ledger": ("The Shadow Ledger! Now get out!", "Das Schattenbuch! Jetzt raus!", 38),
    "need_page": ("Not yet: get what you came for.", "Noch nicht: erst das Ziel holen.", 38),
    "takedown": ("Out cold. Sleep well.", "K.o. Schlaf gut.", 38),
    "caught": ("CAUGHT!", "ERWISCHT!", 28),
    "caught2": ("Hale's men drag you out.", "Hales Leute führen dich ab.", 28),
    "caught3": ("A: try again   B: title", "A: nochmal   B: Titel", 28),
    "paused": ("PAUSED", "PAUSE", 23),
    "pause2": ("START: go on  B: title", "START: weiter B: Titel", 23),
    "done": ("YOU GOT OUT!", "DU BIST RAUS!", 30),
    "done_last": ("THE LEDGER IS YOURS!", "DAS BUCH GEHÖRT DIR!", 30),
    "r_time": ("Time", "Zeit", 12),
    "r_seen": ("Spotted", "Entdeckt", 12),
    "r_loot": ("Loot", "Beute", 12),
    "r_takedowns": ("Knocked out", "K.o. gesetzt", 12),
    "r_best": ("Best", "Beste", 12),
    "rank1": ("Rank: Clumsy", "Rang: Tollpatsch", 19),
    "rank2": ("Rank: Pickpocket", "Rang: Taschendieb", 19),
    "rank3": ("Rank: Shadow", "Rang: Schatten", 19),
    "rank4": ("Rank: Ghost", "Rang: Geist", 19),
    "end0": ("Sable opens the Shadow Ledger by", "Sable öffnet das Schattenbuch am", 37),
    "end1": ("the harbour fire, page by page.", "Hafenfeuer, Seite für Seite.", 37),
    "end2": ("Every debt Hale bought, every name", "Jede Schuld, die Hale kaufte, jeder", 37),
    "end3": ("he meant to ruin: ash by morning.", "Name, den er brechen wollte: Asche.", 37),
    "end4": ("The city wakes owing no one.", "Die Stadt erwacht schuldenfrei.", 37),
    "end5": ("Hale wakes owing a thief.", "Hale schuldet nun einer Diebin.", 37),
    "end_stars": ("Stars", "Sterne", 30),
    "end_press": ("Press A", "Drück A", 37),
}


def main():
    strings = {"en": {}, "de": {}}
    for key, (en, de, most) in S.items():
        assert len(en) <= most and len(de) <= most, (key, len(en), len(de), most)
        strings["en"][key], strings["de"][key] = en, de
    cart = {"title": "Shadow Ledger", "author": "Byte Storm team", "language": "haskell", "code": "main.hs",
            "machine": "kite32", "genre": "stealth", "sprites": "sprites.png", "strings": strings}
    path = os.path.join(ROOT, "data", "core", "carts", "shadow_ledger", "cart.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(cart, f, ensure_ascii=False, indent=2)
        f.write("\n")


if __name__ == "__main__":
    main()
