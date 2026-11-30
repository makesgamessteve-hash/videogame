# KITE Scheme

Scheme ist eine winzige, schöne Sprache von 1975. Alles ist eine Liste in Klammern, und Funktionen können andere Funktionen bauen. KITE Scheme ist ein echter Teil von R7RS Scheme.

## Zuerst die Klammern

In Scheme kommt die Funktion zuerst, dann ihre Argumente, alles in ( ). Also ist 1 + 2 gleich (+ 1 2).

```scheme
(define (update)
  (when (btnp A)
    (say "Hallo!")))
```

## define

define gibt einem Wert oder einer Funktion einen Namen. Zeilen mit ; am Anfang sind Notizen.

```scheme
(define lives 3)

(define (twice n)
  (* n 2))

; läuft, wenn ein
; Level startet
(define (on_level_start n)
  (set! lives
        (twice lives)))
```

## Entscheidungen

if hat einen Test, einen Ja-Teil und einen Nein-Teil. cond prüft viele Tests der Reihe nach. In Scheme ist nur #f falsch: 0 und '() zählen als wahr!

```scheme
(define (size-of n)
  (cond ((< n 10) "klein")
        ((< n 100) "groß")
        (else "riesig")))

(define (update)
  (if (btnp A)
      (say (size-of 42))
      #f))
```

## Listen

'(1 2 3) ist eine Liste. car ist das erste Element, cdr der Rest, cons setzt ein Element nach vorn. map, filter und fold-left arbeiten mit ganzen Listen.

```scheme
(define nums '(1 2 3 4))

(define (on_level_start n)
  (say (number->string
        (fold-left + 0
         (map square
              nums)))))
```

## Rekursion

Eine Funktion darf sich selbst aufrufen. Jeder Aufruf löst ein kleineres Problem, bis das Problem winzig ist.

```scheme
(define (count-down n)
  (if (= n 0)
      "Los!"
      (count-down
       (- n 1))))

(define (update)
  (when (btnp A)
    (say (count-down 3))))
```

## Schleifen mit benanntem let

Ein benanntes let ist eine Schleife, die sich mit neuen Werten selbst aufruft. Der KITE führt sie aus, ohne den Speicher zu füllen, also kann sie ewig laufen.

```scheme
(define (draw)
  (let loop ((i 0))
    (when (< i 5)
      (circfill
       (+ 20 (* i 20))
       20 6 8)
      (loop (+ i 1)))))
```

## Funktionen, die Funktionen bauen

lambda baut eine Funktion ohne Namen. Eine Funktion merkt sich die Variablen um sie herum: Das ist ein Closure.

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

## Der Spielbaukasten

Der Baukasten ruft on_level_start, update, draw, enemy_think, on_collect und on_defeat auf, wenn du sie definierst. Dinge wie player liest du mit get und änderst sie mit put!.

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

## Ein Fraktalbaum

Jeder Ast dieses Baums ist ein kleinerer Baum. Das ist Rekursion, die man sehen kann! Öffne die Kassette Fractal Forest und sieh ihm beim Wachsen zu.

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

## Was KITE Scheme weglässt

call/cc, Makros (define-syntax), Brüche (hier ist (/ 7 2) gleich 3.5) und Paare mit Punkt wie (a . b). Symbole wie 'speed sind Texte.
