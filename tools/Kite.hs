-- The KITE-16 game types for GHC, so tools/fidelity.py can compile every KITE Haskell program
-- with a real Haskell compiler. Keep in sync with the game part of data/core/kite/Prelude.hs.
module Kite where

data Shape = Circle Int Int Int Int | Box Int Int Int Int Int | Text String Int Int Int | Line Int Int Int Int Int
           | Sprite Int Int Int | Flip Int Int Int | Big Int Int Int Int | Fill Int | Frame Int Int Int Int Int
           | Point Int Int Int | Ring Int Int Int Int | Label String String Int Int Int
           | Gore Int Int Int | Phrase [String] Int Int Int | Tone Int Int Int
           | Strip [Int] Int Int
data Effect = Say String | SetSpeed Double | SetHearts Int | Background Int | AddScore Int | Spawn String Int Int
data Move = Chase Double | Wander Double | Stay
data Input = Input Bool Bool Bool Bool Bool Bool Double Double

-- KITE-32 apps (no Game Kit): appStart best, appStep pad world, appDraw world [, appBest world].
-- A Pad holds the buttons held and just pressed (Left Right Up Down A B C D Start), and the mouse.
data Pad = Pad [Bool] [Bool] Int Int Bool

held :: Int -> Pad -> Bool
held i (Pad h _ _ _ _) = h !! i

pressed :: Int -> Pad -> Bool
pressed i (Pad _ p _ _ _) = p !! i

mouseAt :: Pad -> (Int, Int)
mouseAt (Pad _ _ x y _) = (x, y)

clicked :: Pad -> Bool
clicked (Pad _ _ _ _ c) = c

bLeft, bRight, bUp, bDown, bA, bB, bC, bD, bStart :: Int
bLeft = 0
bRight = 1
bUp = 2
bDown = 3
bA = 4
bB = 5
bC = 6
bD = 7
bStart = 8
