;; Fractal Forest - a KITE Scheme game.
;; The trees in the corner draw themselves: each branch is a smaller tree!

(define (tree x y angle size depth)
  (when (> depth 0)
    (let ((x2 (+ x (* size (cos angle))))
          (y2 (+ y (* size (sin angle)))))
      (line (exact (round x)) (exact (round y))
            (exact (round x2)) (exact (round y2))
            (if (> depth 2) 4 11))
      (tree x2 y2 (- angle 0.5) (* size 0.7) (- depth 1))
      (tree x2 y2 (+ angle 0.5) (* size 0.7) (- depth 1)))))

;; slimes get faster with every coin you take
(define coins 0)

(define (on_level_start number)
  (set! coins 0)
  (say "Grow the forest!"))

(define (on_collect thing)
  (set! coins (+ coins 1)))

(define (enemy_think thing)
  (if (< (distance thing player) 64)
      (chase thing (+ 0.4 (* coins 0.05)))
      (wander thing 0.3)))

(define (draw)
  (tree 225 130 -1.57 14 (min 6 (+ 3 coins))))
