# KITE Scheme

Scheme is a tiny, beautiful language from 1975. Everything is a list in parentheses, and functions can make other functions. KITE Scheme is a real part of R7RS Scheme.

## Parentheses first

In Scheme the function comes first, then its arguments, all inside ( ). So 1 + 2 is (+ 1 2).

```scheme
(define (update)
  (when (btnp A)
    (say "Hi, Scheme!")))
```

## define

define names a value or a function. Lines starting with ; are notes.

```scheme
(define lives 3)

(define (twice n)
  (* n 2))

; runs when a level
; starts
(define (on_level_start n)
  (set! lives
        (twice lives)))
```

## Decisions

if has a test, a yes part and a no part. cond checks many tests in order. In Scheme only #f is false: 0 and '() count as true!

```scheme
(define (size-of n)
  (cond ((< n 10) "small")
        ((< n 100) "big")
        (else "huge")))

(define (update)
  (if (btnp A)
      (say (size-of 42))
      #f))
```

## Lists

'(1 2 3) is a list. car is the first item, cdr is the rest, cons puts an item in front. map, filter and fold-left work on whole lists.

```scheme
(define nums '(1 2 3 4))

(define (on_level_start n)
  (say (number->string
        (fold-left + 0
         (map square
              nums)))))
```

## Recursion

A function may call itself. Each call works on a smaller problem until the problem is tiny.

```scheme
(define (count-down n)
  (if (= n 0)
      "Go!"
      (count-down
       (- n 1))))

(define (update)
  (when (btnp A)
    (say (count-down 3))))
```

## Loops with named let

A named let is a loop that calls itself with new values. The KITE runs it without filling up memory, so it can go on forever.

```scheme
(define (draw)
  (let loop ((i 0))
    (when (< i 5)
      (circfill
       (+ 20 (* i 20))
       20 6 8)
      (loop (+ i 1)))))
```

## Functions that make functions

lambda makes a function without a name. A function remembers the variables around it: that is a closure.

```scheme
(define (make-counter)
  (let ((n 0))
    (lambda ()
      (set! n (+ n 1))
      n)))

(define tick
  (make-counter))

(define (update) (tick))
```

## The Game Kit

The kit calls on_level_start, update, draw, enemy_think, on_collect and on_defeat if you define them. Things like player are read with get and changed with put!.

```scheme
(define (enemy_think e)
  (define d
    (distance e player))
  (define s (get e 'speed))
  (if (< d 64)
      (chase e s)
      (wander e 0.3)))

(define (on_level_start n)
  (put! player 'speed 2))
```

## A fractal tree

Each branch of this tree is a smaller tree. That is recursion you can see! Open the Fractal Forest cartridge to watch it grow.

```scheme
(define (px v)
  (exact (round v)))
(define (tx x a s)
  (+ x (* s (cos a))))
(define (ty y a s)
  (+ y (* s (sin a))))

(define (tree x y a s d)
  (when (> d 0)
    (let ((u (tx x a s))
          (v (ty y a s))
          (s2 (* s 0.7)))
      (line (px x) (px y)
       (px u) (px v) 11)
      (tree u v (- a 0.5)
       s2 (- d 1))
      (tree u v (+ a 0.5)
       s2 (- d 1)))))

(define (draw)
  (tree 120 130
        -1.57 20 6))
```

## What KITE Scheme leaves out

call/cc, macros (define-syntax), fractions (here (/ 7 2) is 3.5) and dotted pairs written as (a . b). Symbols like 'speed are texts.
