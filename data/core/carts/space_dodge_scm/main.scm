;; Space Dash & Dodge (Scheme) - you are fast, they are faster!
(define (on_level_start number)
  (put! player 'speed 1.6)
  (put! player 'max_hp 5)
  (put! player 'hp 5)
  (say "Dodge them all!"))

(define (enemy_think e)
  (chase e (* (get e 'speed) 1.3)))
