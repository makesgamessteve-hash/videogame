;; Desert Bug Hunt (Scheme) - fix every monster!
(define fixed 0)

(define (on_defeat thing)
  (set! fixed (+ fixed 1))
  (say (string-append "Fixed " (number->string fixed) "!")))

(define (enemy_think e)
  (if (< (distance e player) 80)
      (chase e (get e 'speed))
      (wander e (* (get e 'speed) 0.4))))
