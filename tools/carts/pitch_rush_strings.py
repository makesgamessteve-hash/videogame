#!/usr/bin/env python3
"""Writes Pitch Rush's cart.json (EN/DE text and music).
Edit the text here, then run: python3 tools/carts/pitch_rush_strings.py"""
import json, pathlib

root = pathlib.Path(__file__).resolve().parent.parent.parent
cart = root / "data" / "core" / "carts" / "pitch_rush"

# key: (English, German, longest allowed)
TEXT = {
    "title": ("PITCH RUSH", "PITCH RUSH", 20),
    "tagline": ("Five a side. One cup.", "Fünf gegen fünf. Ein Pokal.", 30),
    "choose": ("Choose your team", "Wähle dein Team", 26),
    "cups": ("Cups won:", "Pokale:", 10),
    "bestround": ("Best run:", "Bestes Ergebnis:", 16),
    "won": ("Cup winners", "Pokalsieger", 13),
    "keys1": ("A pass/tackle B shoot C sprint", "A Pass/Grätsche B Schuss C Sprint", 34),
    "press": ("Press A", "A drücken", 12),
    "cup": ("THE CUP", "DER POKAL", 20),
    "next": ("Next:", "Als Nächstes:", 13),
    "vs": ("against", "gegen", 13),
    "r0": ("Quarter-final", "Viertelfinale", 13),
    "r1": ("Semi-final", "Halbfinale", 13),
    "r2": ("Final", "Finale", 13),
    "kickoff": ("KICK-OFF", "ANSTOSS", 11),
    "goal": ("GOAL!", "TOR!", 12),
    "scored_you": ("What a strike!", "Was für ein Schuss!", 24),
    "scored_them": ("They score...", "Gegentor ...", 24),
    "replay": ("REPLAY", "WIEDERHOLUNG", 12),
    "skip": ("A: skip", "A: weiter", 12),
    "halftime": ("HALF TIME", "HALBZEIT", 18),
    "fulltime": ("FULL TIME", "ABPFIFF", 18),
    "paused": ("PAUSED", "PAUSE", 11),
    "pens": ("Penalties", "Elfmeter", 17),
    "pk_shoot": ("Up/Down: aim   B: shoot", "Hoch/Runter: zielen   B: schießen", 37),
    "pk_save": ("Up/Down: dive before the kick", "Hoch/Runter: vor dem Schuss hechten", 37),
    "pk_goal": ("Scored!", "Drin!", 37),
    "pk_saved": ("Saved!", "Gehalten!", 37),
    "pk_miss": ("Missed!", "Daneben!", 37),
    "s0": ("Speed", "Tempo", 8), "s1": ("Shooting", "Schuss", 8), "s2": ("Passing", "Passen", 8),
    "s3": ("Tackling", "Zweikampf", 9), "s4": ("Keeper", "Torwart", 8),
    "win": ("You go through!", "Du bist weiter!", 26),
    "lose": ("Knocked out.", "Ausgeschieden.", 26),
    "champions": ("CUP WINNERS!", "POKALSIEGER!", 26),
    "out": ("Out of the cup in the", "Raus aus dem Pokal im", 37),
    "t0": ("Riverside Rockets", "Riverside Raketen", 23), "t1": ("Northgate Foxes", "Northgate Füchse", 23),
    "t2": ("Ironbridge Owls", "Ironbridge Eulen", 23), "t3": ("Harbour Hawks", "Hafen-Falken", 23),
    "t4": ("Meadow Lions", "Wiesen-Löwen", 23), "t5": ("Volt City", "Volt City", 23),
    "t6": ("Granite Bears", "Granit-Bären", 23), "t7": ("Dynamo Stars", "Dynamo Sterne", 23),
    "a0": ("RIV", "RIV", 3), "a1": ("NOR", "NOR", 3), "a2": ("IRO", "IRO", 3), "a3": ("HAR", "HAF", 3),
    "a4": ("MEA", "WIE", 3), "a5": ("VOL", "VOL", 3), "a6": ("GRA", "GRA", 3), "a7": ("DYN", "DYN", 3),
}

en, de = {}, {}
for k, (e, d, n) in TEXT.items():
    assert len(e) <= n and len(d) <= n, f"{k} is longer than {n} letters: {e!r} / {d!r}"
    en[k], de[k] = e, d


def notes(s):
    out, t = [], 0
    for tok in s.split():
        p, d = tok.split("/")
        d = int(d)
        if p != "-":
            name, octave = p[:-1], int(p[-1])
            out.append([t, 12 * (octave + 1) + ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"].index(name), d])
        t += d
    return out, t


def song(bpm, *tracks):
    ts, steps = [], 0
    for inst, s in tracks:
        n, t = notes(s)
        steps = max(steps, t)
        ts.append({"instrument": inst, "notes": n})
    return {"bpm": bpm, "steps": steps, "tracks": ts}


SONGS = {
    # the title: a bright stadium anthem
    "title": song(128,
                  ("lead", "C5/2 C5/2 E5/2 G5/4 E5/2 G5/2 A5/4 G5/4 F5/2 E5/2 D5/4 E5/2 F5/2 G5/8 "
                           "C5/2 C5/2 E5/2 G5/4 E5/2 G5/2 C6/4 B5/4 A5/2 G5/2 F5/2 D5/2 C5/8"),
                  ("bass", "C3/4 C3/4 E3/4 G3/4 F3/4 F3/4 G3/4 G3/4 " * 2),
                  ("drum", "C2/4 D4/4 C2/2 C2/2 D4/4 " * 8)),
    # the crowd in the stands: clapping and a low chant
    "crowd": song(110,
                  ("chant", "G3/4 G3/4 -/4 E3/4 G3/4 G3/4 A3/8 -/4 " * 2),
                  ("clap", "D5/2 -/2 D5/2 -/2 D5/2 D5/2 D5/2 -/2 " * 4)),
}
INSTRUMENTS = {
    "lead": {"wave": "square", "vol": 0.08, "duty": 0.25, "a": 0.01, "d": 0.08, "s": 0.6, "r": 0.08},
    "bass": {"wave": "triangle", "vol": 0.16, "a": 0.005, "d": 0.06, "s": 0.7, "r": 0.05},
    "drum": {"wave": "noise", "vol": 0.08, "a": 0.001, "d": 0.04, "s": 0.0, "r": 0.02},
    "chant": {"wave": "saw", "vol": 0.04, "a": 0.08, "d": 0.2, "s": 0.5, "r": 0.2},
    "clap": {"wave": "noise", "vol": 0.05, "a": 0.001, "d": 0.03, "s": 0.0, "r": 0.02},
}

info = {
    "title": "Pitch Rush",
    "author": "Byte Storm team",
    "language": "c",
    "code": "main.c",
    "machine": "kite32",
    "genre": "sports",
    "sprites": "sprites.png",
    "strings": {"en": en, "de": de},
    "songs": SONGS,
    "instruments": INSTRUMENTS,
}
(cart / "cart.json").write_text(json.dumps(info, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(f"pitch_rush: {len(en)} strings")
