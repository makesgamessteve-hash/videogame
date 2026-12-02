-- The KITE Haskell prelude: everything a KITE Haskell game can use.
-- Most of it is written in KITE Haskell itself; the lines with only a
-- type signature are built into the KITE-16.

-- built in
(+), (-), (*) :: Num a => a -> a -> a
negate, abs :: Num a => a -> a
(/) :: Double -> Double -> Double
div, mod, quot, rem :: Int -> Int -> Int
(^) :: Num a => a -> Int -> a
(**) :: Double -> Double -> Double
(==), (/=) :: Eq a => a -> a -> Bool
(<), (<=), (>), (>=) :: Ord a => a -> a -> Bool
fromIntegral :: Num b => Int -> b
truncate, round, floor, ceiling :: Double -> Int
sqrt, sin, cos :: Double -> Double
atan2 :: Double -> Double -> Double
pi :: Double
show :: Show a => a -> String
error :: String -> a
seq :: a -> b -> b
not :: Bool -> Bool
(&&), (||) :: Bool -> Bool -> Bool

-- Data.Array with Int indices (import Data.Array): listArray (lo, hi) xs, a ! i, a // [(i, x)], bounds, elems.
-- Looking up takes one step, however big the array is. Unlike GHC, // computes the new values right away.
data Array i e = KiteArray
listArray :: (Int, Int) -> [e] -> Array Int e
(!) :: Array Int e -> Int -> e
(//) :: Array Int e -> [(Int, e)] -> Array Int e
bounds :: Array Int e -> (Int, Int)
elems :: Array Int e -> [e]

infixr 9 .
infixr 0 $
infixl 9 !!, !, //
infixr 5 ++

data Maybe a = Nothing | Just a
data Either a b = Left a | Right b

otherwise :: Bool
otherwise = True

id :: a -> a
id x = x

const :: a -> b -> a
const x _ = x

flip :: (a -> b -> c) -> b -> a -> c
flip f x y = f y x

(.) :: (b -> c) -> (a -> b) -> a -> c
(f . g) x = f (g x)

($) :: (a -> b) -> a -> b
f $ x = f x

fst :: (a, b) -> a
fst (x, _) = x

snd :: (a, b) -> b
snd (_, y) = y

min, max :: Ord a => a -> a -> a
min a b = if a <= b then a else b
max a b = if a <= b then b else a

even, odd :: Int -> Bool
even n = n `mod` 2 == 0
odd n = n `mod` 2 /= 0

maybe :: b -> (a -> b) -> Maybe a -> b
maybe d _ Nothing = d
maybe _ f (Just x) = f x

fromMaybe :: a -> Maybe a -> a
fromMaybe d Nothing = d
fromMaybe _ (Just x) = x

map :: (a -> b) -> [a] -> [b]
map _ [] = []
map f (x:xs) = f x : map f xs

filter :: (a -> Bool) -> [a] -> [a]
filter _ [] = []
filter p (x:xs)
  | p x = x : filter p xs
  | otherwise = filter p xs

foldr :: (a -> b -> b) -> b -> [a] -> b
foldr _ z [] = z
foldr f z (x:xs) = f x (foldr f z xs)

foldl :: (b -> a -> b) -> b -> [a] -> b
foldl _ z [] = z
foldl f z (x:xs) = let z' = f z x in z' `seq` foldl f z' xs

(++) :: [a] -> [a] -> [a]
[] ++ ys = ys
(x:xs) ++ ys = x : (xs ++ ys)

concat :: [[a]] -> [a]
concat = foldr (++) []

concatMap :: (a -> [b]) -> [a] -> [b]
concatMap f xs = concat (map f xs)

sum, product :: Num a => [a] -> a
sum = foldl (+) 0
product = foldl (*) 1

length :: [a] -> Int
length = foldl (\n _ -> n + 1) 0

null :: [a] -> Bool
null [] = True
null _ = False

head :: [a] -> a
head (x:_) = x
head [] = error "head of an empty list"

tail :: [a] -> [a]
tail (_:xs) = xs
tail [] = error "tail of an empty list"

last :: [a] -> a
last [x] = x
last (_:xs) = last xs
last [] = error "last of an empty list"

init :: [a] -> [a]
init [_] = []
init (x:xs) = x : init xs
init [] = error "init of an empty list"

(!!) :: [a] -> Int -> a
(x:xs) !! n = if n == 0 then x else xs !! (n - 1)
[] !! _ = error "!! went past the end of the list"

reverse :: [a] -> [a]
reverse = foldl (flip (:)) []

take, drop :: Int -> [a] -> [a]
take n (x:xs) | n > 0 = x : take (n - 1) xs
take _ _ = []
drop n (_:xs) | n > 0 = drop (n - 1) xs
drop _ xs = xs

splitAt :: Int -> [a] -> ([a], [a])
splitAt n xs = (take n xs, drop n xs)

takeWhile, dropWhile :: (a -> Bool) -> [a] -> [a]
takeWhile p (x:xs) | p x = x : takeWhile p xs
takeWhile _ _ = []
dropWhile p (x:xs) | p x = dropWhile p xs
dropWhile _ xs = xs

zip :: [a] -> [b] -> [(a, b)]
zip (x:xs) (y:ys) = (x, y) : zip xs ys
zip _ _ = []

zipWith :: (a -> b -> c) -> [a] -> [b] -> [c]
zipWith f (x:xs) (y:ys) = f x y : zipWith f xs ys
zipWith _ _ _ = []

unzip :: [(a, b)] -> ([a], [b])
unzip ps = (map fst ps, map snd ps)

elem, notElem :: Eq a => a -> [a] -> Bool
elem _ [] = False
elem x (y:ys) = x == y || elem x ys
notElem x ys = not (elem x ys)

lookup :: Eq a => a -> [(a, b)] -> Maybe b
lookup _ [] = Nothing
lookup k ((k', v):rest) = if k == k' then Just v else lookup k rest

-- written as loops (not with foldr) so they run in constant space on long lists
and, or :: [Bool] -> Bool
and [] = True
and (x:xs) = x && and xs
or [] = False
or (x:xs) = x || or xs

any, all :: (a -> Bool) -> [a] -> Bool
any _ [] = False
any p (x:xs) = p x || any p xs
all _ [] = True
all p (x:xs) = p x && all p xs

maximum, minimum :: Ord a => [a] -> a
maximum (x:xs) = foldl max x xs
maximum [] = error "maximum of an empty list"
minimum (x:xs) = foldl min x xs
minimum [] = error "minimum of an empty list"

replicate :: Int -> a -> [a]
replicate n x = take n (repeat x)

repeat :: a -> [a]
repeat x = let xs = x : xs in xs

iterate :: (a -> a) -> a -> [a]
iterate f x = x : iterate f (f x)

cycle :: [a] -> [a]
cycle xs = let ys = xs ++ ys in ys

enumFrom :: Int -> [Int]
enumFrom n = n : enumFrom (n + 1)

enumFromTo :: Int -> Int -> [Int]
enumFromTo a b = if a > b then [] else a : enumFromTo (a + 1) b

enumFromThenTo :: Int -> Int -> Int -> [Int]
enumFromThenTo a n b
  | n >= a = if a > b then [] else a : enumFromThenTo n (2 * n - a) b
  | otherwise = if a < b then [] else a : enumFromThenTo n (2 * n - a) b

unwords :: [String] -> String
unwords [] = ""
unwords [w] = w
unwords (w:ws) = w ++ " " ++ unwords ws

-- The game: what a KITE Haskell cartridge can ask the Game Kit to do.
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
