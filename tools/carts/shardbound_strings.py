#!/usr/bin/env python3
"""Writes Shardbound's cart.json (EN/DE text and music) and the dialogue table in its main.c.
Edit the text here, then run: python3 tools/carts/shardbound_strings.py
Every dialogue page must fit the text box (4 lines of 36 letters) in both languages."""
import json, pathlib, re, textwrap

root = pathlib.Path(__file__).resolve().parent.parent.parent
cart = root / "data" / "core" / "carts" / "shardbound"
WIDTH, LINES = 36, 4

# key: (English, German, longest allowed)
UI = {
    "title": ("SHARDBOUND", "SHARDBOUND", 20),
    "tagline": ("Three shards. One long night.", "Drei Splitter. Eine lange Nacht.", 36),
    "new": ("New journey", "Neue Reise", 18),
    "continue": ("Continue", "Weiterspielen", 18),
    "cleared": ("Cleared:", "Geschafft:", 12),
    "best": ("Fastest:", "Schnellste:", 12),
    "min": ("min", "Min", 4),
    "keys": ("A choose  B back/run  START menu", "A wählen  B zurück/rennen  START Menü", 38),
    "press": ("Press A", "A drücken", 20),
    "time": ("Time:", "Zeit:", 8),
    "end1": ("THE DAWN RETURNS", "DIE MORGENRÖTE KEHRT ZURÜCK", 36),
    "end2": ("Thank you for playing!", "Danke fürs Spielen!", 36),
    "over": ("The party has fallen...", "Die Gruppe ist gefallen ...", 36),
    "over2": ("A: wake at the last inn", "A: im letzten Gasthaus erwachen", 36),
    "over3": ("A: back to the title", "A: zurück zum Titel", 36),
    "rest": ("Rest and save", "Ausruhen und sichern", 22),
    "leave": ("Leave", "Gehen", 22),
    "inn": ("The inn", "Das Gasthaus", 22),
    "rested": ("Rested. Journey saved.", "Ausgeruht. Reise gesichert.", 34),
    "arms_tip": ("Better gear replaces old.", "Neues ersetzt das Alte.", 25),
    "arms_tip2": ("Armour fits all three.", "Rüstung passt allen drei.", 25),
    "g": ("G", "G", 2),
    "atk": ("ATK", "ANG", 3),
    "def": ("DEF", "VER", 3),
    "mag": ("MAG", "MAG", 3),
    "lv": ("Lv", "St", 2),
    "found": ("Found:", "Gefunden:", 12),
    "found_gold": ("Found gold:", "Gold gefunden:", 16),
    "ko": ("KO", "K.O.", 5),
    "crit": ("Critical!", "Volltreffer!", 12),
    "weak": ("Weak!", "Schwach!", 10),
    "miss": ("Miss", "Daneben", 10),
    "sleep": ("Sleep", "Schlaf", 10),
    "cured": ("Cured", "Geheilt", 10),
    "poison": ("Poison", "Gift", 10),
    "bite": ("Venom Bite", "Giftbiss", 16),
    "lull": ("Lullaby", "Schlaflied", 16),
    "breath0": ("Dark Wave", "Dunkle Welle", 16),
    "breath1": ("Fire Breath", "Feueratem", 16),
    "breath2": ("Tidal Wave", "Flutwelle", 16),
    "attack": ("Attack", "Angriff", 12),
    "defend": ("Defend", "Verteidigen", 12),
    "woke": ("wakes up", "wacht auf", 16),
    "asleep": ("is asleep", "schläft", 16),
    "noescape": ("No escape!", "Keine Flucht!", 20),
    "c0": ("Attack", "Angriff", 11),
    "c1": ("Skill", "Technik", 11),
    "c2": ("Item", "Gegenstand", 11),
    "c3": ("Defend", "Verteidigen", 11),
    "c4": ("Run", "Fliehen", 11),
    "appear": ("Monsters", "Monster", 12),
    "appear2": ("appear!", "erscheinen!", 12),
    "guardian": ("A guardian", "Ein Wächter", 12),
    "guardian2": ("blocks you!", "stellt sich!", 12),
    "victory": ("Victory!", "Sieg!", 20),
    "xp": ("XP", "EP", 3),
    "lvup": ("reaches level", "erreicht Stufe", 15),
    "fled": ("You got away!", "Entkommen!", 20),
    "fallen": ("Everyone has fallen...", "Alle sind gefallen ...", 30),
    "n0": ("Brann", "Brann", 6), "n1": ("Lyra", "Lyra", 6), "n2": ("Tamsin", "Tamsin", 6),
    "m0": ("The Vale of Dawn", "Das Tal der Morgenröte", 30),
    "m1": ("Brindle", "Brindle", 30),
    "m2": ("Saltmere", "Saltmere", 30),
    "m3": ("The Mossy Cave", "Die Moos-Höhle", 30),
    "m4": ("The Sunken Temple", "Der versunkene Tempel", 30),
    "m5": ("Ember Peak", "Glutgipfel", 30),
    "m6": ("The Hollow Spire", "Die Hohle Spitze", 30),
    # weapons (warrior, mage, healer by tier), armour, items
    "w0": ("Rusty Blade", "Rostige Klinge", 16), "w1": ("Iron Sword", "Eisenschwert", 16),
    "w2": ("Steel Saber", "Stahlsäbel", 16), "w3": ("Rune Sword", "Runenschwert", 16),
    "w4": ("Ash Wand", "Eschenstab", 16), "w5": ("Oak Staff", "Eichenstab", 16),
    "w6": ("Coral Rod", "Korallenstab", 16), "w7": ("Star Rod", "Sternenstab", 16),
    "w8": ("Wood Mace", "Holzkeule", 16), "w9": ("Bronze Mace", "Bronzekeule", 16),
    "w10": ("Silver Mace", "Silberkeule", 16), "w11": ("Dawn Mace", "Morgenkeule", 16),
    "a0": ("Cloth", "Stoff", 16), "a1": ("Leather Armour", "Lederrüstung", 16),
    "a2": ("Chain Mail", "Kettenhemd", 16), "a3": ("Mithril Mail", "Mithrilhemd", 16),
    "i0": ("Potion", "Heiltrank", 13), "i1": ("Ether", "Äther", 13), "i2": ("Antidote", "Gegengift", 13),
    "i3": ("Hi-Potion", "Großtrank", 13), "i4": ("Feather", "Feder", 13),
    # skills
    "k0": ("Power Hit", "Wuchthieb", 13), "k1": ("Cleave", "Rundschlag", 13), "k2": ("Breaker", "Brecher", 13),
    "k3": ("Fire", "Feuer", 13), "k4": ("Ice", "Eis", 13), "k5": ("Bolt", "Blitz", 13),
    "k6": ("Slumber", "Schlummer", 13), "k7": ("Inferno", "Inferno", 13), "k8": ("Blizzard", "Schneesturm", 13),
    "k9": ("Tempest", "Gewitter", 13), "k10": ("Heal", "Heilen", 13), "k11": ("Cure", "Reinigen", 13),
    "k12": ("Mend All", "Alle heilen", 13), "k13": ("Revive", "Erwecken", 13), "k14": ("Holy", "Heilig", 13),
    # monsters
    "e0": ("Gloop", "Glibber", 13), "e1": ("Thorn Rat", "Dornratte", 13), "e2": ("Dust Moth", "Staubmotte", 13),
    "e3": ("Cave Bat", "Höhlenfleder", 13), "e4": ("Spore Cap", "Sporenhut", 13), "e5": ("Mud Crawler", "Schlammkriech", 13),
    "e6": ("Marsh Toad", "Sumpfkröte", 13), "e7": ("Sand Wisp", "Sandirrlicht", 13), "e8": ("Reed Stalker", "Schilfjäger", 13),
    "e9": ("Coral Crab", "Korallenkrebs", 13), "e10": ("Drowned Guard", "Ertrunkener", 13), "e11": ("Siren Eel", "Sirenenaal", 13),
    "e12": ("Ember Imp", "Glutkobold", 13), "e13": ("Rock Golem", "Felsgolem", 13), "e14": ("Ash Hound", "Aschehund", 13),
    "e15": ("Shade Knight", "Schattenhüter", 13), "e16": ("Void Eye", "Leerenauge", 13), "e17": ("Frost Wraith", "Frostgeist", 13),
    "e18": ("Mossback", "Moosrücken", 13), "e19": ("Tidecaller", "Flutruferin", 13), "e20": ("Cinder Wyrm", "Glutwurm", 13),
    "e21": ("Hollow King", "Hohler König", 13),
    # who speaks
    "sp_elder": ("Elder Maren", "Älteste Maren", 16), "sp_woman": ("Innkeeper Fen", "Wirtin Fen", 16),
    "sp_kid": ("Little Pip", "Klein Pip", 16), "sp_guard": ("Guard Oslo", "Wache Oslo", 16),
    "sp_harbor": ("Harbour Master", "Hafenmeister", 16), "sp_fisher": ("Fisher Ada", "Fischerin Ada", 16),
    "sp_girl": ("Nell", "Nell", 16), "sp_sage": ("Old Sage", "Alter Weiser", 16), "sp_scout": ("Scout Rook", "Späher Rook", 16),
    "sp_sailor": ("Sailor Bo", "Matrose Bo", 16), "sp_boy": ("Tib", "Tib", 16),
    "sp_tide": ("Tidecaller", "Flutruferin", 16), "sp_wyrm": ("Cinder Wyrm", "Glutwurm", 16),
    "sp_king": ("Hollow King", "Hohler König", 16), "sp_brann": ("Brann", "Brann", 16),
}

# dialogue: (id, speaker key or "", [pages as (English, German)])
DIALOGUE = [
    ("INTRO", "", [
        ("Long ago the Dawn Crystal kept the night short. Then the Hollow King broke it.",
         "Einst hielt der Kristall der Morgenröte die Nächte kurz. Dann zerbrach ihn der Hohle König."),
        ("Its three shards fell to the land: into a mossy cave, a sunken temple and a burning peak.",
         "Drei Splitter fielen ins Land: in eine Moos-Höhle, einen versunkenen Tempel und einen Glutgipfel."),
        ("Now the Hollow King stirs in his Spire, and every night is longer than the last.",
         "Nun regt sich der Hohle König in seiner Spitze, und jede Nacht wird länger."),
        ("In the village of Brindle, three friends answer the Elder's call: Brann, Lyra and Tamsin.",
         "Im Dorf Brindle folgen drei Freunde dem Ruf der Ältesten: Brann, Lyra und Tamsin."),
    ]),
    ("ELDER0", "sp_elder", [
        ("Brann, Lyra, Tamsin. You came. Only the three shards can seal the Spire again.",
         "Brann, Lyra, Tamsin. Ihr seid da. Nur die drei Splitter können die Spitze versiegeln."),
        ("The first lies in the Mossy Cave, north of the village, past the woods.",
         "Der erste liegt in der Moos-Höhle, nördlich vom Dorf, hinter dem Wald."),
        ("Buy gear at the smith and rest at the inn. Fen writes your journey down there.",
         "Kauft Ausrüstung beim Schmied und ruht im Gasthaus. Fen schreibt eure Reise dort auf."),
    ]),
    ("ELDER1", "sp_elder", [
        ("The Earth Shard! The quake cleared the east bridge. Go east to Saltmere by the sea.",
         "Der Erdsplitter! Das Beben hat die Ostbrücke frei gemacht. Geht nach Saltmere am Meer."),
        ("The second shard sleeps in the Sunken Temple, out in the bay past the town.",
         "Der zweite Splitter ruht im versunkenen Tempel, draußen in der Bucht hinter der Stadt."),
    ]),
    ("ELDER2", "sp_elder", [
        ("Two shards! The fire wall on the mountain road must have died down by now.",
         "Zwei Splitter! Die Feuerwand an der Bergstraße muss inzwischen erloschen sein."),
        ("Ember Peak holds the last shard, far up in the north-east highlands.",
         "Der Glutgipfel hütet den letzten Splitter, hoch oben im Nordosten."),
    ]),
    ("ELDER3", "sp_elder", [
        ("All three! The Spire stands in the highlands, past the old fire wall.",
         "Alle drei! Die Spitze steht im Hochland, hinter der alten Feuerwand."),
        ("Bring the morning back, children. Brindle believes in you.",
         "Bringt den Morgen zurück, Kinder. Brindle glaubt an euch."),
    ]),
    ("WOMAN", "sp_woman", [
        ("Tired? Rest at my inn. I write down your journey, so you can always come back to it.",
         "Müde? Ruht in meinem Gasthaus. Ich schreibe eure Reise auf, dann könnt ihr immer zurück."),
    ]),
    ("KID", "sp_kid", [
        ("Lyra, can you really throw fire? The cave monsters are all slimy. Slimy things burn!",
         "Lyra, kannst du echt Feuer werfen? Die Höhlenmonster sind schleimig. Schleim brennt!"),
    ]),
    ("GUARD", "sp_guard", [
        ("Monsters hide in grass and woods. On the roads you can walk in peace.",
         "Monster verstecken sich in Gras und Wald. Auf den Straßen geht man in Ruhe."),
    ]),
    ("BOY", "sp_boy", [
        ("Press START to see your party. Tamsin can heal you there, and you can drink potions!",
         "Drück START für deine Gruppe. Tamsin kann dort heilen, und du kannst Tränke trinken!"),
    ]),
    ("HARBOR", "sp_harbor", [
        ("The Temple sank in a single night. Now a Tidecaller sings there, and ships run aground.",
         "Der Tempel sank in einer Nacht. Nun singt dort eine Flutruferin, und Schiffe laufen auf."),
    ]),
    ("FISHER", "sp_fisher", [
        ("Siren eels sing you to sleep. Tamsin's Cure wakes a sleeper, and so does a good hit.",
         "Sirenenaale singen dich in den Schlaf. Tamsins Reinigen weckt Schläfer, ein Treffer auch."),
    ]),
    ("GIRL", "sp_girl", [
        ("Crabs and drowned knights hate lightning. My dad says so, and he is always right.",
         "Krebse und Ertrunkene hassen Blitze. Sagt mein Papa, und der hat immer recht."),
    ]),
    ("SAGE", "sp_sage", [
        ("Fire lives in the Peak, so its creatures fear the cold.",
         "Im Gipfel wohnt das Feuer, darum fürchten seine Wesen die Kälte."),
        ("And the Hollow King? Only holy light can hurt him. Your healer knows it, in time.",
         "Und der Hohle König? Nur heiliges Licht verletzt ihn. Eure Heilerin lernt es noch."),
    ]),
    ("SCOUT", "sp_scout", [
        ("Past the fire wall lie the highlands. The beasts up there are strong. Train first.",
         "Hinter der Feuerwand liegt das Hochland. Die Bestien dort sind stark. Trainiert vorher."),
    ]),
    ("SAILOR", "sp_sailor", [
        ("No ship sails while the Temple sings. Buy Feathers: they wake friends who fell.",
         "Kein Schiff fährt, solange der Tempel singt. Kauft Federn: Sie wecken gefallene Freunde."),
    ]),
    ("ROCKS", "", [
        ("Fallen rocks block the bridge. Perhaps the power of a shard could move them.",
         "Felsen versperren die Brücke. Vielleicht kann die Kraft eines Splitters sie bewegen."),
    ]),
    ("FIRE", "", [
        ("A wall of fire blocks the mountain road. It burns far too hot to pass.",
         "Eine Feuerwand versperrt die Bergstraße. Sie brennt viel zu heiß."),
    ]),
    ("SEALED", "", [
        ("A seal of black glass closes the Spire. Three lights are missing in it.",
         "Ein Siegel aus schwarzem Glas verschließt die Spitze. Drei Lichter fehlen darin."),
    ]),
    ("OPEN", "", [
        ("The three shards shine. The black seal cracks and falls away.",
         "Die drei Splitter leuchten. Das schwarze Siegel bricht und fällt ab."),
    ]),
    ("BOSS0", "", [
        ("The moss heaves. A huge shell rises from the dark: Mossback, keeper of the Earth Shard!",
         "Das Moos hebt sich. Ein riesiger Panzer steigt auf: Moosrücken, Hüter des Erdsplitters!"),
    ]),
    ("BOSS1", "sp_tide", [
        ("Sleep, little ones... The sea takes everyone who listens to my song.",
         "Schlaft, ihr Kleinen ... Das Meer holt jeden, der meinem Lied lauscht."),
    ]),
    ("BOSS2", "sp_wyrm", [
        ("Ashes! You will be ashes on my mountain, like all who came before!",
         "Asche! Ihr werdet Asche auf meinem Berg, wie alle vor euch!"),
    ]),
    ("BOSS3", "sp_king", [
        ("So the shards came back to me. Give them here, and your night will be gentle.",
         "Die Splitter kommen also zu mir zurück. Gebt sie her, dann wird eure Nacht sanft."),
        ("Never. Lyra, Tamsin: together!", "Niemals. Lyra, Tamsin: zusammen!"),
    ]),
    ("SHARD0", "", [
        ("You found the Earth Shard! Far to the east, the ground trembles.",
         "Ihr habt den Erdsplitter! Weit im Osten bebt die Erde."),
        ("Rocks tumble from the east bridge. The road to Saltmere is open.",
         "Felsen rollen von der Ostbrücke. Der Weg nach Saltmere ist frei."),
    ]),
    ("SHARD1", "", [
        ("You found the Tide Shard! Far away, the fire wall on the mountain road dies down.",
         "Ihr habt den Flutsplitter! Weit weg erlischt die Feuerwand an der Bergstraße."),
    ]),
    ("SHARD2", "", [
        ("You found the Flame Shard! All three shine together now.",
         "Ihr habt den Flammensplitter! Nun leuchten alle drei zusammen."),
        ("The Hollow Spire waits in the highlands, close to the peak.",
         "Die Hohle Spitze wartet im Hochland, nahe beim Gipfel."),
    ]),
    ("END", "", [
        ("The Hollow King fades like a shadow at noon.", "Der Hohle König verblasst wie ein Schatten am Mittag."),
        ("The three shards fly together. The Dawn Crystal is whole again.",
         "Die drei Splitter fliegen zusammen. Der Kristall der Morgenröte ist wieder ganz."),
        ("Morning light pours over Brindle, Saltmere and the highlands.",
         "Morgenlicht flutet über Brindle, Saltmere und das Hochland."),
        ("Brann, Lyra and Tamsin walk home. The nights are short again.",
         "Brann, Lyra und Tamsin gehen heim. Die Nächte sind wieder kurz."),
    ]),
]


def wrap(s):
    lines = textwrap.wrap(s, WIDTH)
    assert len(lines) <= LINES, f"page too long ({len(lines)} lines): {s}"
    return "\n".join(lines)


en, de = {}, {}
for k, (e, d, n) in UI.items():
    assert len(e) <= n and len(d) <= n, f"{k} is longer than {n} letters: {e!r} / {d!r}"
    en[k], de[k] = e, d
pages, first, count, whom = [], [], [], []
for did, sp, ps in DIALOGUE:
    assert sp == "" or sp in UI, sp
    first.append(len(pages))
    count.append(len(ps))
    whom.append(sp)
    for i, (e, d) in enumerate(ps):
        key = f"p_{did.lower()}{i + 1}"
        assert key not in en, f"{key} is used twice"
        en[key], de[key] = wrap(e), wrap(d)
        pages.append(key)


# ---- music: notes as "pitch/steps", pitch like C4 (MIDI 60), "-" is a rest ----
def notes(s):
    out, t = [], 0
    for tok in s.split():
        p, d = tok.split("/")
        d = int(d)
        if p != "-":
            name, octave = p[:-1], int(p[-1])
            pitch = 12 * (octave + 1) + ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"].index(name)
            out.append([t, pitch, d])
        t += d
    return out, t


def song(bpm, *tracks):
    ts, steps = [], 0
    for inst, s in tracks:
        n, t = notes(s)
        steps = max(steps, t)
        ts.append({"instrument": inst, "notes": n})
    return {"bpm": bpm, "steps": steps, "tracks": ts}


def drums(bars, pattern="C2/4 D4/4 C2/4 D4/4"):
    return " ".join([pattern] * bars)


SONGS = {
    "title": song(84,
                  ("lead", "E5/4 G5/4 B5/8 A5/4 G5/4 E5/8 D5/4 E5/4 G5/4 A5/4 G5/16 "
                           "E5/4 G5/4 B5/8 D6/4 B5/4 A5/8 G5/4 A5/4 B5/4 G5/4 E5/16"),
                  ("bass", "E3/16 C3/16 D3/16 E3/16 E3/16 C3/16 D3/16 E3/16")),
    "field": song(116,
                  ("lead", "G4/2 C5/2 E5/4 D5/2 C5/2 D5/4 E5/2 G5/2 A5/4 G5/8 "
                           "A5/2 G5/2 E5/4 D5/2 C5/2 D5/4 E5/2 D5/2 C5/4 C5/8 "
                           "E5/2 F5/2 G5/4 A5/2 G5/2 E5/4 F5/2 E5/2 D5/4 D5/8 "
                           "C5/2 D5/2 E5/4 G5/2 E5/2 D5/4 C5/4 B4/4 C5/8"),
                  ("bass", "C3/4 G3/4 C3/4 G3/4 F3/4 C4/4 G3/4 D3/4 " * 4),
                  ("drum", drums(16))),
    "town": song(96,
                 ("lead", "C5/3 D5/1 E5/4 G5/4 E5/4 F5/3 E5/1 D5/4 C5/8 "
                          "A4/3 B4/1 C5/4 E5/4 D5/4 C5/3 B4/1 C5/12"),
                 ("bass", "C3/8 A2/8 F2/8 G2/8 A2/8 F2/8 G2/8 C3/8")),
    "dungeon": song(88,
                    ("lead", "A4/4 C5/4 B4/4 E4/4 A4/4 C5/2 D5/2 E5/8 "
                             "F5/4 E5/4 D5/4 C5/4 B4/4 G#4/4 A4/8"),
                    ("bass", "A2/8 A2/8 F2/8 E2/8 D2/8 E2/8 E2/8 A2/8")),
    "battle": song(150,
                   ("lead", "A4/2 A4/2 C5/2 E5/2 D5/2 C5/2 B4/2 G4/2 A4/2 A4/2 C5/2 E5/2 G5/4 E5/4 "
                            "F5/2 F5/2 E5/2 D5/2 C5/2 D5/2 E5/2 C5/2 B4/2 G#4/2 B4/2 D5/2 E5/8"),
                   ("bass", "A2/2 A3/2 A2/2 A3/2 " * 4 + "F2/2 F3/2 F2/2 F3/2 F2/2 F3/2 F2/2 F3/2 E2/2 E3/2 E2/2 E3/2 E2/2 E3/2 E2/2 E3/2"),
                   ("drum", drums(8, "C2/2 C2/2 D4/2 C2/2"))),
    "boss": song(160,
                 ("lead", "D5/2 D5/2 F5/2 D5/2 G#5/4 A5/4 D5/2 D5/2 F5/2 D5/2 C6/4 A5/4 "
                          "A#5/2 A5/2 G5/2 F5/2 E5/2 F5/2 G5/2 E5/2 D5/2 C#5/2 D5/2 E5/2 D5/8"),
                 ("bass", "D2/2 D3/2 " * 8 + "A#1/2 A#2/2 A#1/2 A#2/2 A1/2 A2/2 A1/2 A2/2 D2/2 D3/2 D2/2 D3/2 D2/2 D3/2 D2/2 D3/2"),
                 ("drum", drums(8, "C2/2 D4/2 C2/2 D4/2"))),
}
INSTRUMENTS = {
    "lead": {"wave": "square", "vol": 0.08, "duty": 0.25, "a": 0.01, "d": 0.08, "s": 0.6, "r": 0.08},
    "bass": {"wave": "triangle", "vol": 0.18, "a": 0.005, "d": 0.06, "s": 0.7, "r": 0.05},
    "drum": {"wave": "noise", "vol": 0.08, "a": 0.001, "d": 0.04, "s": 0.0, "r": 0.02},
}

info = {
    "title": "Shardbound",
    "author": "Byte Storm team",
    "language": "c",
    "code": "main.c",
    "machine": "kite32",
    "genre": "rpg",
    "sprites": "sprites.png",
    "strings": {"en": en, "de": de},
    "songs": SONGS,
    "instruments": INSTRUMENTS,
}
(cart / "cart.json").write_text(json.dumps(info, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

# the dialogue table in main.c
c = ["/* BEGIN DIALOGUE (written by tools/carts/shardbound_strings.py) */"]
for i, (did, _, _) in enumerate(DIALOGUE):
    c.append(f"#define D_{did} {i}")
c.append("const char *PAGES[] = {" + ", ".join(f'"{p}"' for p in pages) + "};")
c.append("int DLG_FIRST[] = {" + ", ".join(map(str, first)) + "};")
c.append("int DLG_COUNT[] = {" + ", ".join(map(str, count)) + "};")
c.append("const char *DLG_WHO[] = {" + ", ".join(f'"{w}"' for w in whom) + "};")
c.append("/* END DIALOGUE */")
main = cart / "main.c"
src = main.read_text(encoding="utf-8")
src = re.sub(r"/\* BEGIN DIALOGUE.*?/\* END DIALOGUE \*/", lambda _: "\n".join(c), src, flags=re.S)
main.write_text(src, encoding="utf-8")
print(f"shardbound: {len(en)} strings, {len(pages)} dialogue pages")
