#!/usr/bin/env python3
"""Wrenhaven Letters: the whole story in English and German, and the tool that turns it into the cart.
Usage: python3 tools/carts/wrenhaven_letters_strings.py
Writes data/core/carts/wrenhaven_letters/cart.json (every text) and
tools/blocks_src/wrenhaven_letters_script.py (the story as numbered commands for the Blocks game),
then main.blocks with tools/py2blocks.py.

Every speech is wrapped here into lines of at most 36 letters and cut into pages of up to three lines
(both languages get the same number of pages). Page p<n> has the keys p<n>a, p<n>b and p<n>c in both
languages; unused lines are empty."""
import json, pathlib, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
CART = ROOT / "data" / "core" / "carts" / "wrenhaven_letters"
SCRIPT_PY = ROOT / "tools" / "blocks_src" / "wrenhaven_letters_script.py"
GAME_PY = ROOT / "tools" / "blocks_src" / "wrenhaven_letters.py"
WIDTH, LINES = 36, 3

UI = {
    "title": ("WRENHAVEN LETTERS", "BRIEFE AUS WRENHAVEN"),
    "tagline": ("Every letter is delivered.", "Jeder Brief wird zugestellt."),
    "new": ("New story", "Neue Geschichte"),
    "cont": ("Continue: chapter ", "Weiter: Kapitel "),
    "found": ("Endings found: ", "Gefundene Enden: "),
    "chapter": ("Chapter ", "Kapitel "),
    "log": ("Log", "Log"),
    "log_title": ("Backlog", "Verlauf"),
    "log_help": ("UP/DOWN scroll   B or click: back", "HOCH/RUNTER blättern   B: zurück"),
    "help": ("A/click: next   UP: log", "A/Klick: weiter   HOCH: Log"),
    "ending": ("Ending ", "Ende "),
    "of4": (" of 4", " von 4"),
    "again": ("A: back to the title", "A: zurück zum Titel"),
    "unknown": ("???", "???"),
    "n1": ("Hedda", "Hedda"),
    "n2": ("Elias", "Elias"),
    "n3": ("Mira", "Mira"),
    "n4": ("Jonah", "Jonah"),
    "n5": ("Me", "Ich"),
    "ch1": ("The New Clerk", "Neu im Postamt"),
    "ch2": ("Old Snow", "Alter Schnee"),
    "ch3": ("The Cellar", "Der Keller"),
    "ch4": ("Forty Letters", "Vierzig Briefe"),
    "ch5": ("First Snow", "Der erste Schnee"),
    "end1": ("The Last Delivery", "Die letzte Zustellung"),
    "end2": ("A Quiet Drawer", "Eine stille Schublade"),
    "end3": ("Front Page", "Titelseite"),
    "end4": ("Return to Sender", "Zurück an Absender"),
}

# backgrounds: 0 post office, 1 street, 2 inn, 3 Mira's house, 4 school, 5 cellar, 6 bridge at night
# speakers: N narrator, H Hedda, E Elias, M Mira, J Jonah, Y you; moods 0 calm, 1 glad, 2 sad
# relations and flags: hedda, elias, mira, jonah, told (Elias knows about the sack)
VARS = ["hedda", "elias", "mira", "jonah", "told"]
WHO = {"N": 0, "H": 1, "E": 2, "M": 3, "J": 4, "Y": 5}

S = []


def ch(n): S.append(("chapter", n))
def bg(n): S.append(("bg", n))
def lab(name): S.append(("label", name))
def go(name): S.append(("jump", name))
def add(var, n): S.append(("add", var, n))
def setv(var, n): S.append(("set", var, n))
def ifge(var, n, name): S.append(("ifge", var, n, name))
def flash(): S.append(("flash",))
def end(n): S.append(("end", n))
def choice(*opts): S.append(("choice", opts))  # opts: (key, en, de, label, (var, min) or None)
def say(who, mood, en, de): S.append(("say", WHO[who], mood, en, de))
def N(en, de): say("N", 0, en, de)
def H(m, en, de): say("H", m, en, de)
def E(m, en, de): say("E", m, en, de)
def M(m, en, de): say("M", m, en, de)
def J(m, en, de): say("J", m, en, de)
def Y(en, de): say("Y", 0, en, de)


# ================================================================ chapter 1
ch(1)
bg(1)
N("The bus leaves you where the pass road ends. Below lies Wrenhaven: forty roofs and one church.",
  "Der Bus setzt dich ab, wo die Passstraße endet. Unten liegt Wrenhaven: vierzig Dächer, eine Kirche.")
N("Snow already sits on every peak, though it is only October.",
  "Auf jedem Gipfel liegt schon Schnee, obwohl erst Oktober ist.")
N("Your letter of appointment says: Postal clerk, Wrenhaven. Report to Mrs Hedda Moss.",
  "In deinem Schreiben steht: Postkraft, Wrenhaven. Melden bei Frau Hedda Moss.")
bg(0)
N("The post office smells of ink, wool and wood smoke. A bell rings as the door shuts.",
  "Das Postamt riecht nach Tinte, Wolle und Holzrauch. Eine Glocke bimmelt, als die Tür zufällt.")
H(0, "You're late. The bus is always late, so you're late. Sit.",
  "Du bist spät. Der Bus ist immer spät, also bist du spät. Setz dich.")
H(0, "I am Hedda Moss. I have run this office for forty-one years.",
  "Ich bin Hedda Moss. Ich leite dieses Amt seit einundvierzig Jahren.")
H(0, "The rules are simple. Every letter is delivered. Every letter. No exceptions.",
  "Die Regeln sind einfach. Jeder Brief wird zugestellt. Jeder. Ohne Ausnahme.")
H(0, "That wall is the pigeonholes. One for every house in the valley. Learn them.",
  "Die Wand da sind die Fächer. Eines für jedes Haus im Tal. Lern sie.")
N("Forty little wooden mouths, a name burned above each. The one at the bottom has no name, only a smudge of soot.",
  "Vierzig kleine Holzmäuler, über jedem ein eingebrannter Name. Das unterste hat keinen Namen, nur einen Rußfleck.")
Y("Whose is the empty one?", "Wem gehört das leere?")
H(2, "Nobody's. Leave it.", "Niemandem. Lass es.")
choice(("o_c1_promise", "I'll learn every route by heart.", "Ich lerne jede Route auswendig.", "c1_promise", None),
       ("o_c1_joke", "41 years? Did mail come by goat?", "41 Jahre? Kam die Post per Ziege?", "c1_joke", None))
lab("c1_promise")
add("hedda", 1)
H(1, "Hm. We'll see. Words are cheap. Stamps are not.", "Hm. Wir werden sehen. Worte sind billig. Briefmarken nicht.")
go("c1_round")
lab("c1_joke")
H(0, "The goat retired in sixty-eight. Don't be clever with me.",
  "Die Ziege ging achtundsechzig in Rente. Werd nicht frech.")
lab("c1_round")
H(0, "Today you take the morning round. Three letters: the inn, the school, and Mira Vell.",
  "Heute machst du die Morgenrunde. Drei Briefe: das Gasthaus, die Schule und Mira Vell.")
H(2, "And if Mira asks whether there's a letter for her... tell her no. Kindly.",
  "Und wenn Mira fragt, ob ein Brief für sie da ist... sag nein. Freundlich.")
Y("Why would she ask?", "Warum sollte sie fragen?")
H(0, "She always asks. Off you go.", "Sie fragt immer. Und jetzt los.")
bg(2)
N("The Copper Kettle is warm and loud, though only three people sit inside.",
  "Im Kupferkessel ist es warm und laut, obwohl nur drei Leute drinsitzen.")
J(1, "A new face! Jonah Kett, landlord of the Copper Kettle. Coffee? It's on the house.",
  "Ein neues Gesicht! Jonah Kett, Wirt vom Kupferkessel. Kaffee? Geht aufs Haus.")
J(0, "Hedda sent you on the round? She never lets anyone near her sorting table.",
  "Hedda schickt dich auf Runde? Sie lässt sonst keinen an ihren Sortiertisch.")
J(1, "You must have impressed her. Or she's getting old. Don't tell her I said that.",
  "Du hast sie wohl beeindruckt. Oder sie wird alt. Sag ihr nicht, dass ich das sagte.")
choice(("o_c1_coffee", "Gladly. Tell me about the town.", "Gern. Erzähl mir von der Stadt.", "c1_coffee", None),
       ("o_c1_hurry", "Thanks, but I should keep moving.", "Danke, aber ich muss weiter.", "c1_hurry", None))
lab("c1_coffee")
add("jonah", 1)
J(1, "Ha! Not much to tell. Goats, snow, and gossip. Mostly gossip.",
  "Ha! Viel gibt's nicht. Ziegen, Schnee und Klatsch. Vor allem Klatsch.")
J(0, "Elias at the school prints a little paper. Ask him anything, he'll talk for an hour.",
  "Elias in der Schule druckt ein Blättchen. Frag ihn was, und er redet eine Stunde.")
go("c1_school")
lab("c1_hurry")
J(0, "Fair enough. Hedda counts the minutes. Come back when you're thirsty.",
  "Schon gut. Hedda zählt die Minuten. Komm wieder, wenn du Durst hast.")
lab("c1_school")
bg(4)
N("The schoolhouse is empty but for a young man stacking slates.",
  "Das Schulhaus ist leer bis auf einen jungen Mann, der Schiefertafeln stapelt.")
E(1, "Ah, post! Elias Brandt. Teacher, and editor of the Wrenhaven Bell.",
  "Ah, Post! Elias Brandt. Lehrer und Herausgeber der Wrenhavener Glocke.")
E(0, "It's a newspaper. Four pages. Mostly goats and weather.",
  "Das ist eine Zeitung. Vier Seiten. Vor allem Ziegen und Wetter.")
E(1, "Next month is forty winters since the coach was lost on the pass. I'm writing a piece.",
  "Nächsten Monat ist es vierzig Winter her, dass die Kutsche am Pass verschwand. Ich schreibe darüber.")
choice(("o_c1_coach", "What coach?", "Welche Kutsche?", "c1_coach", None),
       ("o_c1_later", "Maybe later, I'm on my round.", "Später, ich bin auf Runde.", "c1_later", None))
lab("c1_coach")
add("elias", 1)
E(2, "The winter mail coach. An avalanche took it: horses, driver, and every letter.",
  "Die Winterpostkutsche. Eine Lawine nahm sie mit: Pferde, Kutscher und alle Briefe.")
E(2, "They found the horses in spring. Never the driver. Never the sack.",
  "Die Pferde fand man im Frühling. Den Kutscher nie. Den Postsack nie.")
E(0, "Strange, what snow can swallow. Well. Thank you for the post!",
  "Seltsam, was Schnee alles verschluckt. Nun ja. Danke für die Post!")
go("c1_mira")
lab("c1_later")
E(0, "Of course. Duty first. The Bell will wait; it always does.",
  "Natürlich. Erst die Pflicht. Die Glocke wartet; das tut sie immer.")
lab("c1_mira")
bg(1)
N("The road to the last house climbs past the church and an old stone by the wayside.",
  "Der Weg zum letzten Haus steigt an der Kirche vorbei und an einem alten Stein am Wegrand.")
N("Someone has left fresh pine twigs on it. The carving reads: LOST ON THE PASS. THE WINTER COACH. REMEMBERED.",
  "Jemand hat frische Kiefernzweige darauf gelegt. Die Inschrift: VERLOREN AM PASS. DIE WINTERKUTSCHE. UNVERGESSEN.")
N("The twigs are tied with postal twine.", "Die Zweige sind mit Postgarn gebunden.")
bg(3)
N("The last house stands alone among the pines, where the road gives up.",
  "Das letzte Haus steht allein zwischen den Kiefern, dort wo der Weg aufgibt.")
N("An old woman opens the door before you knock.", "Eine alte Frau öffnet, bevor du anklopfst.")
N("Behind her, everything is old and very clean. On the table stand two cups. One looks as if it is never used.",
  "Hinter ihr ist alles alt und sehr sauber. Auf dem Tisch stehen zwei Tassen. Eine sieht aus, als würde sie nie benutzt.")
M(0, "You're the new one. Is there a letter for me?", "Du bist die Neue. Ist ein Brief für mich dabei?")
choice(("o_c1_kind", "No letter today. I'm sorry.", "Heute nicht. Es tut mir leid.", "c1_kind", None),
       ("o_c1_why", "Who would write to you?", "Wer sollte dir denn schreiben?", "c1_why", None))
lab("c1_kind")
add("mira", 1)
M(2, "Today, tomorrow. Forty years of todays.", "Heute, morgen. Vierzig Jahre voller Heute.")
M(1, "You have kind eyes. Come for tea some time. The pot is always on.",
  "Du hast freundliche Augen. Komm mal auf einen Tee. Die Kanne steht immer bereit.")
go("c1_night")
lab("c1_why")
M(2, "Someone who promised to write. Long ago.", "Jemand, der versprach zu schreiben. Vor langer Zeit.")
M(0, "Never mind an old woman. Off you go, before your feet freeze.",
  "Vergiss die alte Frau. Geh, bevor dir die Füße frieren.")
lab("c1_night")
bg(0)
H(0, "Well?", "Und?")
Y("All delivered. Mira asked about a letter.", "Alles zugestellt. Mira hat nach einem Brief gefragt.")
H(2, "She always does.", "Das tut sie immer.")
N("For a moment Hedda looks at the dark window, as if someone stood outside.",
  "Einen Moment lang schaut Hedda zum dunklen Fenster, als stünde jemand draußen.")
H(0, "Go home. Tomorrow at six.", "Geh nach Hause. Morgen um sechs.")
N("That night you dream of snow, falling on letters nobody ever read.",
  "In der Nacht träumst du von Schnee, der auf Briefe fällt, die nie jemand las.")
N("Somewhere in the dream, a man is singing, badly, to a team of horses.",
  "Irgendwo im Traum singt ein Mann, ziemlich falsch, für ein Pferdegespann.")

# ================================================================ chapter 2
ch(2)
bg(0)
N("The first frost has painted the pass road white. The bus did not come today.",
  "Der erste Frost hat die Passstraße weiß gemalt. Der Bus ist heute nicht gekommen.")
N("Without the bus, Wrenhaven is an island in the mountains. The post office is its only bridge.",
  "Ohne den Bus ist Wrenhaven eine Insel in den Bergen. Das Postamt ist ihre einzige Brücke.")
N("Morning. Frost on the inside of the windows. Hedda is already at her table.",
  "Morgen. Frost an der Innenseite der Fenster. Hedda sitzt schon an ihrem Tisch.")
H(0, "The Bell wants the old ledgers for its anniversary nonsense. I said no.",
  "Die Glocke will die alten Bücher für ihren Jubiläumsunsinn. Ich habe nein gesagt.")
H(0, "The inn needs its parcel and the school its chalk. Go.", "Das Gasthaus braucht sein Paket, die Schule ihre Kreide. Los.")
choice(("o_c2_ledger", "May I help with the ledgers first?", "Soll ich erst die Bücher ordnen?", "c2_ledger", None),
       ("o_c2_go", "On my way.", "Bin schon unterwegs.", "c2_go", None))
lab("c2_ledger")
add("hedda", 1)
H(1, "...You may sort the forms by year. Carefully.", "...Du darfst die Formulare nach Jahren ordnen. Sorgfältig.")
N("You work in silence. In the ledger of that lost winter, one line is scratched out so hard the paper tore.",
  "Ihr arbeitet schweigend. Im Buch jenes verlorenen Winters ist eine Zeile so fest durchgestrichen, dass das Papier riss.")
H(2, "That's enough. Go on your round.", "Das reicht. Geh deine Runde.")
go("c2_inn")
lab("c2_go")
H(0, "Good. Speed is a virtue.", "Gut. Schnelligkeit ist eine Tugend.")
lab("c2_inn")
bg(2)
J(0, "Hedda's ledgers? Ha. She guards them like a dragon guards gold.",
  "Heddas Bücher? Ha. Die bewacht sie wie ein Drache sein Gold.")
J(2, "My father went over that pass the winter the coach was lost. He'd found work in the city.",
  "Mein Vater ging in dem Winter über den Pass, als die Kutsche verschwand. Er hatte Arbeit in der Stadt.")
J(2, "He wrote every week. Then, nothing. My mother waited for a letter until the day she died.",
  "Er schrieb jede Woche. Dann nichts mehr. Meine Mutter wartete bis zu ihrem Tod auf einen Brief.")
J(0, "Strange winter, that one. Hedda and Mira were thick as thieves before it. Then they stopped talking.",
  "Seltsamer Winter, damals. Hedda und Mira waren vorher ein Herz und eine Seele. Dann redeten sie nicht mehr.")
J(0, "Forty years of silence, in a town where you can hear your neighbour sneeze. Nobody knows why. Or nobody says.",
  "Vierzig Jahre Schweigen, in einem Ort, wo man den Nachbarn niesen hört. Keiner weiß warum. Oder keiner sagt es.")
choice(("o_c2_listen", "That must have been hard.", "Das muss schwer gewesen sein.", "c2_listen", None),
       ("o_c2_quiet", "(Say nothing and drink.)", "(Nichts sagen und trinken.)", "c2_quiet", None))
lab("c2_listen")
add("jonah", 1)
J(1, "It was. But the inn kept us busy. Thank you for asking. Nobody asks.",
  "Das war es. Aber das Gasthaus hielt uns auf Trab. Danke, dass du fragst. Keiner fragt.")
go("c2_school")
lab("c2_quiet")
J(0, "Well. Here's the parcel. Mind the ice on the steps.", "Na gut. Hier ist das Paket. Pass auf, die Stufen sind vereist.")
lab("c2_school")
bg(4)
E(0, "Did Hedda say no? She always says no.", "Hat Hedda nein gesagt? Sie sagt immer nein.")
E(1, "The article is nearly done. I only need a witness. Hedda was the clerk that night.",
  "Der Artikel ist fast fertig. Mir fehlt nur eine Zeugin. Hedda hatte in der Nacht Dienst.")
E(2, "She won't speak of it. Not one word, in forty years. Will you ask her for me?",
  "Sie spricht nicht darüber. Kein Wort, in vierzig Jahren. Fragst du sie für mich?")
E(0, "Here's what bothers me. In spring they found the coach smashed, and the horses. But a mail sack is heavy.",
  "Was mich stört: Im Frühling fand man die Kutsche zertrümmert, und die Pferde. Aber ein Postsack ist schwer.")
E(0, "Snow buries things. It doesn't carry them off. So where did the sack go?",
  "Schnee begräbt Dinge. Er trägt sie nicht fort. Wo also ist der Sack hin?")
choice(("o_c2_ask", "I'll try, if the moment is right.", "Ich versuch es, wenn es passt.", "c2_ask", None),
       ("o_c2_no", "It's not my place.", "Das steht mir nicht zu.", "c2_no", None))
lab("c2_ask")
add("elias", 1)
E(1, "That's all I ask. You're a good sort, for a clerk.", "Mehr will ich nicht. Du bist in Ordnung, für eine Postkraft.")
go("c2_mira")
lab("c2_no")
E(0, "Fair. A postal clerk with principles. I'll put that in the Bell.",
  "Fair. Eine Postkraft mit Prinzipien. Das schreibe ich in die Glocke.")
lab("c2_mira")
bg(3)
M(1, "You came back. Sit. The tea is too strong, as always.", "Du bist wiedergekommen. Setz dich. Der Tee ist zu stark, wie immer.")
M(0, "Forty years ago I was engaged to the coach driver. Aurel Danner. He had the best laugh in the valley.",
  "Vor vierzig Jahren war ich mit dem Kutscher verlobt. Aurel Danner. Er hatte das schönste Lachen im Tal.")
M(2, "The night before his last run he said: 'I'll write from the city. Wait for my letter.'",
  "In der Nacht vor seiner letzten Fahrt sagte er: 'Ich schreibe dir aus der Stadt. Warte auf meinen Brief.'")
M(2, "Then the avalanche. They found the horses in spring. Never him. Never the sack.",
  "Dann kam die Lawine. Im Frühling fand man die Pferde. Ihn nie. Den Sack nie.")
M(1, "He sang terribly. He sang to the horses on the pass, and they ran faster just to get away from it.",
  "Er sang fürchterlich. Er sang den Pferden am Pass vor, und sie liefen schneller, nur um davonzukommen.")
M(1, "Hedda laughed at his songs too. We were three, back then. Hedda, Aurel and me.",
  "Hedda lachte auch über seine Lieder. Wir waren damals zu dritt. Hedda, Aurel und ich.")
M(0, "So I ask every clerk: is there a letter. It's foolish. But it's mine.",
  "Also frage ich jede Postkraft: Ist ein Brief da. Das ist albern. Aber es gehört mir.")
choice(("o_c2_bridge", "What do you do at first snow?", "Was tust du beim ersten Schnee?", "c2_bridge", None),
       ("o_c2_sorry", "I'm so sorry.", "Das tut mir so leid.", "c2_sorry", None))
lab("c2_bridge")
add("mira", 1)
M(1, "You noticed the old shawl by the door. We used to meet at the old bridge at first snow.",
  "Dir ist der alte Schal an der Tür aufgefallen. Beim ersten Schnee trafen wir uns an der alten Brücke.")
M(1, "I still go, every year. The bridge doesn't laugh at me.", "Ich gehe immer noch hin, jedes Jahr. Die Brücke lacht nicht über mich.")
go("c2_night")
lab("c2_sorry")
M(0, "Don't be. Sorry is a heavy coat to wear. I've worn it long enough for both of us.",
  "Lass das. Leid ist ein schwerer Mantel. Ich trage ihn schon lange genug für uns beide.")
lab("c2_night")
bg(0)
H(2, "You were at Mira's a long time.", "Du warst lange bei Mira.")
choice(("o_c2_honest", "She told me about Aurel.", "Sie hat mir von Aurel erzählt.", "c2_honest", None),
       ("o_c2_lie", "Just tea.", "Nur Tee.", "c2_lie", None))
lab("c2_honest")
add("hedda", 1)
H(2, "...Did she.", "...So.")
N("Hedda's hands stop over the sorting table. Then they go on, a little slower.",
  "Heddas Hände halten über dem Sortiertisch inne. Dann machen sie weiter, etwas langsamer.")
H(0, "Aurel was a fine driver. The best. Don't let anyone tell you otherwise.",
  "Aurel war ein guter Kutscher. Der beste. Lass dir nichts anderes erzählen.")
go("c2_end")
lab("c2_lie")
H(0, "Hm. Tea. Of course.", "Hm. Tee. Natürlich.")
lab("c2_end")
H(0, "Go home. And fetch twine from the cellar first thing tomorrow.",
  "Geh nach Hause. Und hol morgen als Erstes Garn aus dem Keller.")

# ================================================================ chapter 3
ch(3)
bg(5)
N("The cellar smells of damp paper and lamp oil. Crates of forms, broken scales, a sledge with no runners.",
  "Der Keller riecht nach feuchtem Papier und Lampenöl. Kisten voller Formulare, kaputte Waagen, ein Schlitten ohne Kufen.")
N("You find the twine. Then, behind a shelf, a small cabinet bound in iron.",
  "Du findest das Garn. Dann, hinter einem Regal, einen kleinen eisenbeschlagenen Schrank.")
N("Its lock is freshly oiled. Someone opens it often.", "Das Schloss ist frisch geölt. Jemand öffnet ihn oft.")
choice(("o_c3_pry", "Pry it open with the letter knife.", "Mit dem Brieföffner aufhebeln.", "c3_pry", None),
       ("o_c3_ask", "Leave it, and ask Hedda.", "Lassen und Hedda fragen.", "c3_ask", None))
lab("c3_pry")
add("hedda", -1)
flash()
N("The lock gives with a crack that echoes through the cellar.", "Das Schloss bricht mit einem Knacken, das durch den Keller hallt.")
N("Inside lies a canvas mail sack. On it, faded: WRENHAVEN WINTER COACH.",
  "Darin liegt ein Postsack aus Segeltuch. Darauf, verblasst: WRENHAVEN WINTERKUTSCHE.")
H(2, "...What have you done?", "...Was hast du getan?")
H(2, "Put it down. Please. Gently.", "Leg ihn hin. Bitte. Vorsichtig.")
go("c3_truth")
lab("c3_ask")
add("hedda", 1)
bg(0)
Y("There's a locked cabinet in the cellar.", "Im Keller steht ein verschlossener Schrank.")
H(2, "Old forms. Nothing for you.", "Alte Formulare. Nichts für dich.")
ifge("hedda", 3, "c3_trust")
N("She turns away. But that night you see lamplight under the cellar door, very late.",
  "Sie dreht sich weg. Doch nachts siehst du Licht unter der Kellertür, sehr spät.")
N("In the morning, the cabinet key lies on your desk. No note. No word.",
  "Am Morgen liegt der Schrankschlüssel auf deinem Tisch. Kein Zettel. Kein Wort.")
bg(5)
N("Inside the cabinet lies a canvas mail sack. On it, faded: WRENHAVEN WINTER COACH.",
  "Im Schrank liegt ein Postsack aus Segeltuch. Darauf, verblasst: WRENHAVEN WINTERKUTSCHE.")
N("Hedda is standing on the stairs behind you.", "Hedda steht hinter dir auf der Treppe.")
go("c3_truth")
lab("c3_trust")
H(2, "...No. You've earned better than a lie.", "...Nein. Du hast Besseres verdient als eine Lüge.")
H(0, "Come down with me.", "Komm mit nach unten.")
bg(5)
N("She opens the cabinet herself. Inside lies a canvas mail sack: WRENHAVEN WINTER COACH.",
  "Sie öffnet den Schrank selbst. Darin liegt ein Postsack: WRENHAVEN WINTERKUTSCHE.")
lab("c3_truth")
H(2, "Aurel reached this office that night. Half frozen, the sack on his back.",
  "Aurel hat es in jener Nacht bis hierher geschafft. Halb erfroren, den Sack auf dem Rücken.")
H(2, "He carried it through the storm on foot. Three days later the cold took him.",
  "Er trug ihn zu Fuß durch den Sturm. Drei Tage später nahm ihn die Kälte.")
H(2, "He came in with ice in his beard and said: 'Every letter, Hedda. I promised.' Then he fell asleep by the stove.",
  "Er kam herein, Eis im Bart, und sagte: 'Jeder Brief, Hedda. Ich hab's versprochen.' Dann schlief er am Ofen ein.")
H(2, "I sent for the doctor. The road was gone. The doctor came on the third day. Too late.",
  "Ich ließ den Arzt holen. Die Straße war weg. Der Arzt kam am dritten Tag. Zu spät.")
H(2, "I was twenty, and alone on duty. Nobody else knew he'd made it.",
  "Ich war zwanzig und allein im Dienst. Niemand sonst wusste, dass er es geschafft hatte.")
H(2, "I loved him too, you see. And in the sack was a letter to Mira, in his hand.",
  "Ich habe ihn auch geliebt, weißt du. Und im Sack war ein Brief an Mira, in seiner Schrift.")
H(2, "I opened the sack to dry the letters by the fire. His was on top. And I read it. God forgive me, I read it.",
  "Ich öffnete den Sack, um die Briefe am Feuer zu trocknen. Seiner lag obenauf. Und ich las ihn. Gott vergib mir, ich las ihn.")
H(2, "I couldn't hand it over. Then days passed, then years. Then it was too late.",
  "Ich konnte ihn nicht hergeben. Dann vergingen Tage, dann Jahre. Dann war es zu spät.")
H(0, "So I kept them all. Every letter in that sack. Forty years.", "Also habe ich sie alle behalten. Jeden Brief im Sack. Vierzig Jahre.")
choice(("o_c3_gentle", "You've carried this alone too long.", "Das trägst du zu lange allein.", "c3_gentle", None),
       ("o_c3_harsh", "You let Mira wait her whole life!", "Mira hat ein Leben lang gewartet!", "c3_harsh", None))
lab("c3_gentle")
add("hedda", 1)
H(2, "...Yes. Yes, I have.", "...Ja. Ja, das tue ich.")
go("c3_end")
lab("c3_harsh")
add("hedda", -1)
H(2, "I know. Do you think I don't know? I hear her ask every morning.",
  "Ich weiß. Glaubst du, das weiß ich nicht? Ich höre sie jeden Morgen fragen.")
lab("c3_end")
H(0, "The letters are yours now, clerk. Every letter is delivered. That was always the rule.",
  "Die Briefe gehören jetzt dir, Postkraft. Jeder Brief wird zugestellt. Das war immer die Regel.")
N("She climbs the stairs slowly and leaves you with the sack, and forty years of silence.",
  "Sie steigt langsam die Treppe hinauf und lässt dich mit dem Sack allein, und mit vierzig Jahren Schweigen.")
bg(0)
N("That evening the office is very quiet. The clock ticks. The stove ticks back.",
  "Am Abend ist es im Amt sehr still. Die Uhr tickt. Der Ofen tickt zurück.")
N("You think of Mira's two cups, and of the empty pigeonhole with no name.",
  "Du denkst an Miras zwei Tassen, und an das leere Fach ohne Namen.")

# ================================================================ chapter 4
ch(4)
bg(0)
N("You spread the letters on the sorting table. The ink is brown with age. Some names you know.",
  "Du breitest die Briefe auf dem Sortiertisch aus. Die Tinte ist braun vor Alter. Manche Namen kennst du.")
N("One to 'Mrs Kett, Copper Kettle'. One to the school board. Dozens to people long gone.",
  "Einer an 'Frau Kett, Kupferkessel'. Einer an den Schulrat. Dutzende an Leute, die längst fort sind.")
N("The school board's letter holds a banker's note: a gift for a new school roof, from a family long gone. The roof still leaks.",
  "Im Brief an den Schulrat steckt eine Bankanweisung: eine Spende für ein neues Schuldach, von einer längst fortgezogenen Familie. Das Dach tropft immer noch.")
N("One more, thinner than the rest: 'Hedda Moss, Post Office'. It has never been opened.",
  "Noch einer, dünner als die anderen: 'Hedda Moss, Postamt'. Er wurde nie geöffnet.")
N("And one, in a careful hand: 'Mira Vell, by the pines.'", "Und einer, in sorgfältiger Schrift: 'Mira Vell, bei den Kiefern.'")
N("The bell over the door rings. Elias, snow on his scarf.", "Die Glocke über der Tür bimmelt. Elias, Schnee auf dem Schal.")
E(0, "Hedda went home early, Jonah says. She never goes home early. What's happening?",
  "Hedda ist früh heimgegangen, sagt Jonah. Das tut sie nie. Was ist los?")
choice(("o_c4_tell", "Show Elias the sack.", "Elias den Sack zeigen.", "c4_tell", None),
       ("o_c4_hide", "Say it's just old forms.", "Sagen, es seien alte Formulare.", "c4_hide", None))
lab("c4_tell")
add("elias", 1)
setv("told", 1)
E(2, "My God. The winter mail. It was here all along?", "Mein Gott. Die Winterpost. Sie war die ganze Zeit hier?")
E(1, "This is the story of the century. Well, of the valley. Give it to me, and the Bell prints every name on Sunday.",
  "Das ist die Geschichte des Jahrhunderts. Na ja, des Tals. Gib sie mir, und die Glocke druckt am Sonntag jeden Namen.")
E(0, "Think about it. People deserve to know.", "Denk drüber nach. Die Leute haben ein Recht darauf.")
go("c4_inn")
lab("c4_hide")
E(0, "Hm. Old forms. Then I'll stop bothering you.", "Hm. Alte Formulare. Dann störe ich nicht weiter.")
N("He doesn't believe you. But he goes.", "Er glaubt dir nicht. Aber er geht.")
lab("c4_inn")
bg(2)
N("At the Copper Kettle, Jonah is polishing the same glass for the fifth time.",
  "Im Kupferkessel poliert Jonah dasselbe Glas zum fünften Mal.")
J(0, "You look like you've seen a ghost. Sit. Coffee.", "Du siehst aus, als hättest du ein Gespenst gesehen. Setz dich. Kaffee.")
choice(("o_c4_jonah", "Give Jonah his father's letter.", "Jonah den Brief des Vaters geben.", "c4_jonah", None),
       ("o_c4_wait", "Wait until you've decided.", "Warten, bis du entschieden hast.", "c4_wait", None))
lab("c4_jonah")
add("jonah", 1)
J(2, "This is... his writing. How?", "Das ist... seine Schrift. Wie?")
J(2, "'I am coming home for Christmas. I have saved enough. Tell the boy.'",
  "'Ich komme zu Weihnachten heim. Ich habe genug gespart. Sag es dem Jungen.'")
J(1, "He was coming home. All these years I thought he'd left us.",
  "Er wollte heimkommen. All die Jahre dachte ich, er hätte uns verlassen.")
J(0, "Whoever kept this... no. Don't tell me yet. Let me have this first.",
  "Wer immer das behalten hat... nein. Sag es mir noch nicht. Lass mir erst das hier.")
go("c4_mira")
lab("c4_wait")
N("You keep the letter in your coat. It weighs more than paper should.",
  "Du behältst den Brief im Mantel. Er wiegt mehr, als Papier wiegen sollte.")
lab("c4_mira")
bg(3)
M(0, "You look like someone carrying something heavy.", "Du siehst aus wie jemand, der etwas Schweres trägt.")
choice(("o_c4_tea", "Stay for tea and listen.", "Zum Tee bleiben und zuhören.", "c4_tea", None),
       ("o_c4_leave", "Say goodbye and go.", "Auf Wiedersehen sagen und gehen.", "c4_leave", None))
lab("c4_tea")
add("mira", 1)
M(1, "The radio says first snow tomorrow. I'll go to the bridge, as always.",
  "Das Radio sagt, morgen kommt der erste Schnee. Ich gehe zur Brücke, wie immer.")
M(0, "Hedda used to come too, you know. When we were girls. Before.",
  "Hedda kam früher auch mit, weißt du. Als wir Mädchen waren. Davor.")
M(2, "Then she stopped speaking to me. I never knew why.", "Dann sprach sie nicht mehr mit mir. Ich wusste nie, warum.")
go("c4_night")
lab("c4_leave")
M(0, "Mind the ice. And come back when your coat is lighter.", "Pass auf das Eis auf. Und komm wieder, wenn dein Mantel leichter ist.")
lab("c4_night")
bg(0)
N("Night. The sack sits on the sorting table. Tomorrow is the first snow.",
  "Nacht. Der Sack liegt auf dem Sortiertisch. Morgen fällt der erste Schnee.")
N("The bell over the door rings once, softly. Hedda, in her nightgown and boots, a shawl over her head.",
  "Die Glocke über der Tür bimmelt einmal, leise. Hedda, im Nachthemd und Stiefeln, ein Tuch über dem Kopf.")
H(2, "I couldn't sleep. Forty years, and tonight I couldn't sleep.", "Ich konnte nicht schlafen. Vierzig Jahre, und heute Nacht kann ich nicht schlafen.")
H(0, "Whatever you choose, clerk, I won't stop you. It isn't mine to choose any more.",
  "Was immer du entscheidest, Postkraft, ich halte dich nicht auf. Es ist nicht mehr an mir.")
Y("There's a letter here for you, too. From Aurel.", "Hier ist auch ein Brief für dich. Von Aurel.")
H(2, "...For me? No. Keep it. I don't deserve to read it. Not yet.",
  "...Für mich? Nein. Behalte ihn. Ich verdiene es nicht, ihn zu lesen. Noch nicht.")
N("You have to decide what Wrenhaven's postal clerk does with forty years of letters.",
  "Du musst entscheiden, was die Postkraft von Wrenhaven mit vierzig Jahren Briefen tut.")

# ================================================================ chapter 5
ch(5)
bg(1)
N("Snow falls on Wrenhaven, soft and certain, as if it had been waiting too.",
  "Schnee fällt auf Wrenhaven, leise und sicher, als hätte auch er gewartet.")
N("In your bag: one letter, addressed to 'Mira Vell, by the pines'.",
  "In deiner Tasche: ein Brief, adressiert an 'Mira Vell, bei den Kiefern'.")
choice(("o_c5_together", "Ask Hedda to deliver it with you.", "Hedda bitten, mitzukommen.", "c5_together", ("hedda", 2)),
       ("o_c5_self", "Deliver Mira's letter yourself.", "Miras Brief selbst zustellen.", "c5_self", None),
       ("o_c5_bell", "Give the sack to the Bell.", "Den Sack der Glocke geben.", "c5_bell", ("told", 1)),
       ("o_c5_back", "Lock the sack away again.", "Den Sack wieder wegschließen.", "c5_back", None))
lab("c5_together")
bg(0)
H(2, "Me? She'll hate me. She should hate me.", "Ich? Sie wird mich hassen. Sie sollte mich hassen.")
Y("Maybe. But she should hear it from you.", "Vielleicht. Aber sie sollte es von dir hören.")
ifge("hedda", 3, "c5_hedda_yes")
H(2, "I can't. Forgive me. Go without me.", "Ich kann nicht. Verzeih mir. Geh ohne mich.")
go("c5_self")
lab("c5_hedda_yes")
N("For a long time Hedda says nothing. Then she takes her coat from the hook.",
  "Lange sagt Hedda nichts. Dann nimmt sie ihren Mantel vom Haken.")
H(0, "Every letter is delivered. Even the late ones. Especially the late ones.",
  "Jeder Brief wird zugestellt. Auch die späten. Gerade die späten.")
ifge("mira", 2, "c5_best")
bg(3)
N("At the cottage, Mira opens the door, sees Hedda, and her face closes like a shutter.",
  "An der Hütte öffnet Mira, sieht Hedda, und ihr Gesicht schließt sich wie ein Fensterladen.")
M(2, "Whatever she has to say, I don't want it. Leave the letter and go.",
  "Was immer sie zu sagen hat, ich will es nicht. Lass den Brief da und geh.")
go("c5_alone")
lab("c5_best")
bg(6)
N("At the old bridge a small figure waits in the snow, a shawl over her white hair.",
  "An der alten Brücke wartet eine kleine Gestalt im Schnee, ein Schal über dem weißen Haar.")
M(0, "Hedda? And the new clerk? What is this?", "Hedda? Und die neue Postkraft? Was soll das?")
H(2, "Mira. I have a letter for you. I've had it for forty years.", "Mira. Ich habe einen Brief für dich. Ich habe ihn seit vierzig Jahren.")
N("Mira's hands shake as she opens it. She reads it aloud, slowly, to the snow.",
  "Miras Hände zittern beim Öffnen. Sie liest ihn laut vor, langsam, dem Schnee.")
M(2, "'Meet me at the bridge at first snow. If you come, my answer to everything is yes.'",
  "'Triff mich beim ersten Schnee an der Brücke. Wenn du kommst, ist meine Antwort auf alles ja.'")
flash()
M(2, "He wrote. He did write.", "Er hat geschrieben. Er hat wirklich geschrieben.")
M(0, "...And you kept it from me.", "...Und du hast ihn mir vorenthalten.")
H(2, "Yes. I loved him too. That is no excuse. There is none.", "Ja. Ich habe ihn auch geliebt. Das ist keine Entschuldigung. Es gibt keine.")
N("The snow falls between them for a long time.", "Lange fällt der Schnee zwischen ihnen.")
M(0, "Then stand here with me, Hedda. It's cold, and I have waited long enough alone.",
  "Dann steh hier mit mir, Hedda. Es ist kalt, und ich habe lange genug allein gewartet.")
Y("Hedda. There's one more letter. It's yours.", "Hedda. Da ist noch ein Brief. Er ist für dich.")
N("Hedda opens it with stiff fingers. She reads, and then she laughs, a small broken laugh.",
  "Hedda öffnet ihn mit steifen Fingern. Sie liest, und dann lacht sie, ein kleines, zerbrochenes Lachen.")
H(1, "'Stand beside us at the wedding, Hedda. There's nobody we would rather have.'",
  "'Steh bei der Hochzeit neben uns, Hedda. Wir wollen niemanden lieber dabeihaben.'")
M(1, "That fool. He asked us both on the same night, and never told either of us.",
  "Dieser Narr. Er hat uns beide in derselben Nacht gefragt und es keiner von uns gesagt.")
N("Two old women stand on the bridge in the snow, and for the first time in forty years, they laugh together.",
  "Zwei alte Frauen stehen im Schnee auf der Brücke, und zum ersten Mal seit vierzig Jahren lachen sie zusammen.")
N("That week, every letter from the sack is delivered. Jonah frames his father's above the bar.",
  "In der Woche wird jeder Brief aus dem Sack zugestellt. Jonah rahmt den seines Vaters über der Theke.")
N("Elias prints the names in the Bell, gently, with Hedda's own words beside them.",
  "Elias druckt die Namen in der Glocke, behutsam, mit Heddas eigenen Worten daneben.")
N("The school gets its new roof. The empty pigeonhole gets a name: AUREL DANNER, DRIVER.",
  "Die Schule bekommt ihr neues Dach. Das leere Fach bekommt einen Namen: AUREL DANNER, KUTSCHER.")
N("And at every first snow after, two old women walk to the bridge together.",
  "Und bei jedem ersten Schnee danach gehen zwei alte Frauen gemeinsam zur Brücke.")
end(1)
lab("c5_self")
bg(3)
N("You walk to the cottage among the pines alone, the letter in your glove.",
  "Du gehst allein zur Hütte zwischen den Kiefern, den Brief im Handschuh.")
lab("c5_alone")
M(0, "Is there a letter for me?", "Ist ein Brief für mich da?")
Y("Yes. There is. I'm sorry it's so late.", "Ja. Diesmal ja. Es tut mir leid, dass er so spät kommt.")
M(2, "His hand. His words. Forty years late.", "Seine Schrift. Seine Worte. Vierzig Jahre zu spät.")
M(0, "Who kept it?", "Wer hat ihn behalten?")
N("You tell her the truth. She closes her eyes.", "Du sagst ihr die Wahrheit. Sie schließt die Augen.")
M(2, "Hedda. Of course. Of course it was Hedda.", "Hedda. Natürlich. Natürlich war es Hedda.")
N("Mira reads the letter on the bridge until the snow covers the page.",
  "Mira liest den Brief auf der Brücke, bis der Schnee die Seite bedeckt.")
M(0, "Thank you, clerk. You did your job. I only wish it had been done forty years ago.",
  "Danke, Postkraft. Du hast deine Arbeit getan. Ich wünschte nur, jemand hätte sie vor vierzig Jahren getan.")
N("The other letters are delivered too. But Hedda leaves the post office that spring, and does not say goodbye.",
  "Auch die anderen Briefe werden zugestellt. Doch Hedda verlässt das Postamt im Frühling, ohne Abschied.")
end(4)
lab("c5_bell")
bg(4)
E(1, "You're sure? Then Sunday's Bell will sell out!", "Bist du sicher? Dann ist die Glocke am Sonntag ausverkauft!")
flash()
N("THE LOST WINTER MAIL: FOUND IN POST OFFICE CELLAR.", "DIE VERLORENE WINTERPOST: IM KELLER DES POSTAMTS GEFUNDEN.")
N("Reporters come over the pass. Photographs of the sack. Hedda's name in every city paper.",
  "Reporter kommen über den Pass. Fotos vom Sack. Heddas Name in jeder Stadtzeitung.")
N("Jonah stops serving coffee to anyone who asks about it. Elias stops coming to the inn.",
  "Jonah schenkt keinem mehr Kaffee aus, der danach fragt. Elias kommt nicht mehr ins Gasthaus.")
N("Mira gets her letter from a stranger holding a camera.", "Mira bekommt ihren Brief von einem Fremden mit Kamera.")
bg(0)
H(2, "Every letter is delivered. That was the rule. I suppose it still is.",
  "Jeder Brief wird zugestellt. Das war die Regel. Ich nehme an, das ist sie noch.")
N("Hedda hands you the keys to the office and takes the morning bus over the pass.",
  "Hedda gibt dir die Schlüssel des Amts und nimmt den Morgenbus über den Pass.")
N("The truth is out, and every letter is delivered. But in Wrenhaven, nobody sings at first snow that year.",
  "Die Wahrheit ist heraus, und jeder Brief ist zugestellt. Doch in Wrenhaven singt in jenem Jahr beim ersten Schnee niemand.")
end(3)
lab("c5_back")
bg(5)
N("You put the sack back in the cabinet and turn the key. The lock is still well oiled.",
  "Du legst den Sack zurück in den Schrank und drehst den Schlüssel. Das Schloss ist noch gut geölt.")
bg(6)
N("At first snow Mira walks to the bridge alone, as she has for forty years.",
  "Beim ersten Schnee geht Mira allein zur Brücke, wie seit vierzig Jahren.")
N("Next morning she comes to the counter as always. 'Is there a letter for me?'",
  "Am nächsten Morgen kommt sie wie immer an den Schalter. 'Ist ein Brief für mich da?'")
Y("No. No letter today. I'm sorry.", "Nein. Heute kein Brief. Es tut mir leid.")
N("Hedda says nothing. Neither do you. The cellar keeps its secret, and the snow keeps falling.",
  "Hedda sagt nichts. Du auch nicht. Der Keller behält sein Geheimnis, und der Schnee fällt weiter.")
end(2)


# ================================================================ build
def wrap(s):
    out, line = [], ""
    for w in s.split(" "):
        if line == "":
            line = w
        elif len(line) + 1 + len(w) <= WIDTH:
            line += " " + w
        else:
            out.append(line)
            line = w
    out.append(line)
    assert all(len(l) <= WIDTH for l in out), f"word too long: {s}"
    return out


def pages(en, de):
    """[(en lines, de lines)] for one speech: as few pages as the longer language needs."""
    le, ld = wrap(en), wrap(de)
    n = -(-max(len(le), len(ld)) // LINES)
    cut = lambda ls, i: (ls[round(i * len(ls) / n):round((i + 1) * len(ls) / n)] + [""] * LINES)[:LINES]
    return [(cut(le, i), cut(ld, i)) for i in range(n)]


def build():
    en, de = {}, {}
    for k, (e, d) in UI.items():
        assert len(e) <= 37 and len(d) <= 37, k
        en[k], de[k] = e, d
    cmds, labels, page = [], {}, 0
    for c in S:  # first pass: commands (a long speech takes several) and label positions
        if c[0] == "label":
            labels[c[1]] = len(cmds)
        elif c[0] == "choice":
            cmds.append(c)
            cmds.extend(("opt",) + o for o in c[1])
        elif c[0] == "say":
            cmds.extend([c] * len(pages(c[3], c[4])))
        else:
            cmds.append(c)
    rows = []  # (op, a, b, s)
    prev = None
    for c in cmds:
        k = c[0]
        if c is prev:
            continue
        prev = c
        if k == "say":
            for le, ld in pages(c[3], c[4]):
                page += 1
                p = f"p{page}"
                for suffix, a, b in zip("abc", le, ld):
                    en[p + suffix], de[p + suffix] = a, b
                rows.append((1, c[1], c[2], p))
        elif k == "bg":
            rows.append((2, c[1], 0, 0))
        elif k == "choice":
            rows.append((3, len(c[1]), 0, 0))
        elif k == "opt":
            key, oe, od, target, cond = c[1:]
            assert len(oe) <= 35 and len(od) <= 35, f"{key}: option longer than 35 letters"
            en[key], de[key] = oe, od
            rows.append((4, labels[target], -1 if cond is None else VARS.index(cond[0]) * 100 + cond[1], key))
        elif k == "jump":
            rows.append((5, labels[c[1]], 0, 0))
        elif k == "add":
            rows.append((6, VARS.index(c[1]), c[2], 0))
        elif k == "ifge":
            rows.append((7, VARS.index(c[1]), c[2], labels[c[3]]))
        elif k == "chapter":
            rows.append((8, c[1], 0, 0))
        elif k == "end":
            rows.append((9, c[1], 0, 0))
        elif k == "set":
            rows.append((12, VARS.index(c[1]), c[2], 0))
        elif k == "flash":
            rows.append((13, 0, 0, 0))
    for k in en:
        assert k in de
    return en, de, rows, page


def main():
    en, de, rows, pages = build()
    info = {"title": "Wrenhaven Letters", "author": "Byte Storm team", "language": "blocks", "code": "main.blocks",
            "machine": "kite32", "genre": "visual novel", "sprites": "sprites.png", "strings": {"en": en, "de": de}}
    (CART / "cart.json").write_text(json.dumps(info, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    out = ["# Wrenhaven Letters: the story as commands. Made by tools/carts/wrenhaven_letters_strings.py; do not edit.",
           "# sc_op: 1 say (a speaker, b mood, s page), 2 background, 3 choice (a options), 4 option (a target,",
           "# b condition var*100+min or -1, s text), 5 jump, 6 add (a var, b amount), 7 jump to s if var a >= b,",
           "# 8 chapter, 9 ending, 12 set var a to b, 13 flash.", "", "",
           "def load_script():", "    global sc_op, sc_a, sc_b, sc_s",
           "    sc_op = []", "    sc_a = []", "    sc_b = []", "    sc_s = []"]
    for op, a, b, s in rows:
        out.append(f"    sc_op.append({op})")
        out.append(f"    sc_a.append({a})")
        out.append(f"    sc_b.append({b})")
        out.append(f"    sc_s.append({json.dumps(s)})")
    SCRIPT_PY.write_text("\n".join(out) + "\n", encoding="utf-8")
    subprocess.run([sys.executable, str(ROOT / "tools" / "py2blocks.py"), str(GAME_PY), str(SCRIPT_PY),
                    str(CART / "main.blocks")], check=True)
    words = sum(len((en[k]).split()) for k in en if k.startswith("p"))
    print(f"{len(rows)} commands, {pages} pages, {words} words (English), {len(en)} strings")


if __name__ == "__main__":
    main()
