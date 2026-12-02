# KITE Haskell

Haskell is a language of pure functions: a function always gives the same answer for the same question, and nothing ever changes behind your back. It is strict about types and lazy about work. KITE Haskell is a real part of Haskell 2010.

## Functions and types

A type signature says what goes in and what comes out. Int -> Int means: give me a whole number and I give you one back. start is one of the Game Kit hooks: it gets the level number and answers with a list of effects.

```haskell
import Kite

double :: Int -> Int
double x = x * 2

start :: Int -> [Effect]
start n =
  [Say (show (double n))]
```

## Patterns

A function can have several equations. The KITE tries them from top to bottom and uses the first one whose pattern fits.

```haskell
fact :: Int -> Int
fact 0 = 1
fact n = n * fact (n - 1)
```

## Guards

Guards (the | lines) choose between answers with tests. otherwise always fits.

```haskell
grade :: Int -> String
grade score
  | score > 90 = "Super!"
  | score > 50 = "Good"
  | otherwise = "Again?"
```

## Lists

map changes every item, filter keeps some items, and a list comprehension builds a list from rules: all (x, y) with x from 1 to 3 and y from x to 3.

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

## Laziness

Haskell only computes what is really needed. [1..] never ends, but taking the first big value from it is quick: the rest is never computed.

```haskell
nats :: [Int]
nats = [1..]

firstBig :: Int
firstBig =
  head (filter (> 50)
    (map (* 3) nats))
```

## Your own data

data makes a new type with its own constructors. deriving Show lets show turn a value into text.

```haskell
data Pet = Cat | Dog Int
  deriving Show

sound :: Pet -> String
sound Cat = "Meow"
sound (Dog age)
  | age < 2 = "Yip"
  | otherwise = "Woof"
```

## The Game Kit

enemy gets an enemy's distance to you (in tiles) and answers with a Move: Chase, Wander or Stay. collect gets the name of what you picked up and answers with effects: Say, AddScore, SetSpeed, SetHearts, Background or Spawn.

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

## A game world

A game can keep a world: initial is how it starts, step makes the next world from the buttons (Input), and view turns the world into shapes to draw (Circle, Box, Line, Text). The KITE calls step 60 times a second.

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

A list is slow to look into far down. An array (import Data.Array) finds any element at once: listArray makes one, a ! i reads place i, a // [(i, x)] makes a copy with new places, and bounds and elems tell what is inside.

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

## What KITE Haskell leaves out

Your own type classes, do and IO, records with { } and modules other than Kite and Data.Array. Games here are pure functions, so you won't miss them.
