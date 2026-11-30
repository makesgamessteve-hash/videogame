;; Space Coin Quest (Scheme) - collect every coin!
(define coins 0)

(define (on_level_start number)
  (set! coins 0)
  (say "Find all the coins!"))

(define (on_collect thing)
  (when (equal? (get thing 'kind) "loot")
    (set! coins (+ coins 1))
    (when (= (modulo coins 5) 0)
      (say (string-append (number->string coins) " coins!")))))

(define (enemy_think e)
  (wander e (* (get e 'speed) 0.5)))
