# KITE Haskell

Haskell ist eine Sprache aus reinen Funktionen: Eine Funktion gibt auf dieselbe Frage immer dieselbe Antwort, und nichts ändert sich heimlich. Sie ist streng bei Typen und faul bei der Arbeit. KITE Haskell ist ein echter Teil von Haskell 2010.

## Funktionen und Typen

Eine Typsignatur sagt, was hineingeht und was herauskommt. Int -> Int heißt: Gib mir eine ganze Zahl, und ich gebe dir eine zurück. start ist eine Funktion des Spielbaukastens: Sie bekommt die Levelnummer und antwortet mit einer Liste von Effekten.

```haskell
import Kite

double :: Int -> Int
double x = x * 2

start :: Int -> [Effect]
start n =
  [Say (show (double n))]
```

## Muster

Eine Funktion kann mehrere Gleichungen haben. Der KITE probiert sie von oben nach unten und nimmt die erste, deren Muster passt.

```haskell
fact :: Int -> Int
fact 0 = 1
fact n = n * fact (n - 1)
```

## Wächter

Wächter (die Zeilen mit |) wählen mit Tests zwischen Antworten. otherwise passt immer.

```haskell
grade :: Int -> String
grade score
  | score > 90 = "Super!"
  | score > 50 = "Gut"
  | otherwise = "Nochmal?"
```

## Listen

map ändert jedes Element, filter behält manche, und eine Listenbeschreibung baut eine Liste aus Regeln: alle (x, y) mit x von 1 bis 3 und y von x bis 3.

```haskell
squares :: [Int]
squares =
  map (\x -> x * x) [1..5]

evens :: [Int]
evens = filter even [1..10]

pairs :: [(Int, Int)]
pairs = [ (x, y)
        | x <- [1..3]
        , y <- [x..3] ]
```

## Faulheit

Haskell rechnet nur, was wirklich gebraucht wird. [1..] endet nie, aber den ersten großen Wert daraus zu nehmen geht schnell: Der Rest wird nie berechnet.

```haskell
nats :: [Int]
nats = [1..]

firstBig :: Int
firstBig =
  head (filter (> 50)
    (map (* 3) nats))
```

## Eigene Daten

data baut einen neuen Typ mit eigenen Konstruktoren. deriving Show erlaubt show, einen Wert in Text zu verwandeln.

```haskell
data Pet = Cat | Dog Int
  deriving Show

sound :: Pet -> String
sound Cat = "Miau"
sound (Dog age)
  | age < 2 = "Kläff"
  | otherwise = "Wuff"
```

## Der Spielbaukasten

enemy bekommt den Abstand eines Gegners zu dir (in Feldern) und antwortet mit einer Bewegung: Chase, Wander oder Stay. collect bekommt den Namen dessen, was du aufgesammelt hast, und antwortet mit Effekten: Say, AddScore, SetSpeed, SetHearts, Background oder Spawn.

```haskell
import Kite

enemy :: Double -> Move
enemy d
  | d < 5 = Chase 1.0
  | otherwise = Wander 0.3

collect
  :: String -> [Effect]
collect "Coin" =
  [AddScore 1]
collect _ = []
```

## Eine Spielwelt

Ein Spiel kann eine Welt haben: initial ist ihr Anfang, step baut aus den Knöpfen (Input) die nächste Welt, und view verwandelt die Welt in Formen zum Zeichnen (Circle, Box, Line, Text). Der KITE ruft step 60-mal pro Sekunde auf.

```haskell
import Kite

data World = World Int

initial :: World
initial = World 0

step :: Input -> World
     -> World
step _ (World n) =
  World (n + 1)

view :: World -> [Shape]
view (World n) =
  [ Circle 120 60 r 8 ]
  where r = n `mod` 20
```

## Arrays

In einer Liste weit hinten nachzusehen dauert. Ein Array (import Data.Array) findet jedes Element sofort: listArray baut eins, a ! i liest Platz i, a // [(i, x)] macht eine Kopie mit neuen Plätzen, und bounds und elems sagen, was drin ist.

```haskell
import Kite
import Data.Array

room :: Array Int Char
room =
  listArray (0, 4) "#...#"

opened :: Array Int Char
opened = room // [(0, '.')]

look :: Int -> Char
look i = opened ! i
```

## Was KITE Haskell weglässt

Eigene Typklassen, do und IO, Records mit { } und andere Module als Kite und Data.Array. Spiele sind hier reine Funktionen, also wirst du sie nicht vermissen.
