;; Desert Time Trial (Scheme) - how fast can you reach the exit?
(define ticks 0)

(define (on_level_start number) (set! ticks 0))

(define (update) (set! ticks (+ ticks 1)))

(define (draw)
  (text (string-append "Time " (number->string (quotient ticks 60))) 160 2 7))
