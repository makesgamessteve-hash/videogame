;; Bastion Path - a tower defense game for the KITE-32, written in KITE Scheme.
;; Raiders march along the road to your bastion. Build arrow, cannon, frost and lightning
;; towers beside the road, upgrade them, sell them, and hold out for six waves on each of
;; four maps. Fliers ignore the road (and the cannons).
;;
;; Arrows or mouse: pick a tile.  A or click: build / upgrade / sell.  B: close.
;; START or the Next button: send the next wave.  C or the >> button: faster.

;; ---------------- numbers ----------------
(define TILE 16) (define TOP 20) (define MW 20) (define MH 10)
(define GRASS 0) (define ROAD 1) (define TREE 2) (define ROCK 3) (define WATER 4) (define BRIDGE 5)
(define GATE 6) (define KEEP 7)

(define seed 7)
(define (rnd n)                         ; a whole number from 0 to n-1
  (set! seed (modulo (+ (* seed 1103515245) 12345) 2147483648))
  (modulo (quotient seed 65536) n))

(define (dist2 ax ay bx by) (+ (* (- ax bx) (- ax bx)) (* (- ay by) (- ay by))))
(define (int x) (exact (floor x)))

;; ---------------- the four maps ----------------
(define maps
  (vector
   (vector
    "T...T......T.....T.."
    "S####.......o......."
    "....#...........T..."
    ".T..#...######......"
    "....#...#....#...T.."
    "....#####....#......"
    "..T..........#..o..."
    ".....T.......######E"
    "...o...............T"
    "T.......T....T......")
   (vector
    "..~~.....T......T..."
    "..~~..#######......."
    "S#~~..#.....#...o..."
    ".#~~..#.....#......."
    ".#~~..#..T..#####..."
    ".#====#.........#..."
    "..~~......o.....#..."
    "..~~..T.........###E"
    "..~~................"
    "..~~~~....T.....T...")
   (vector
    "o...........o......."
    ".#########......T..."
    ".#.......#.........."
    "S#.o.....#..#######."
    "......T..#..#.....#."
    ".o.......#..#..o..#."
    ".........#..#.....#."
    "...T.....####.....#E"
    "..................o."
    "o.....o.......T.....")
   (vector
    "oo....o........o..oo"
    "S######..o..######.o"
    "o.....#.....#....#.."
    "..o...#..o..#....#.o"
    "......#.....#....#.."
    ".o....#######..o.#.."
    "o.....o..........#.."
    "...o.....#########.."
    "..o......#........#E"
    "oo...o...##########.")))
(define start-gold (vector 220 260 320 380))

;; Waves: a list of groups (enemy count gap-in-ticks). Enemies: 0 raider, 1 runner, 2 ironclad,
;; 3 bat (flies), 4 mender (heals others), 5 warlord (the boss).
(define waves
  (vector
   '(((0 6 45)) ((0 8 40) (1 4 28)) ((1 10 24) (0 4 40)) ((0 6 40) (2 3 60)) ((1 8 24) (2 4 50))
     ((0 8 36) (2 3 50) (5 1 60)))
   '(((0 8 36) (3 3 40)) ((3 6 34) (1 6 24)) ((0 8 34) (4 2 50) (0 4 34)) ((2 5 50) (3 5 34))
     ((1 12 20) (4 3 44)) ((3 6 30) (2 4 44) (4 2 40) (5 1 60)))
   '(((0 10 30) (1 6 22)) ((2 6 44) (4 2 40)) ((3 8 28) (1 8 20)) ((2 6 40) (4 3 40) (3 4 30))
     ((1 16 16) (0 8 28)) ((2 6 36) (4 3 36) (3 6 26) (5 1 60)))
   '(((0 12 26) (3 4 30)) ((2 8 36) (4 3 36)) ((1 20 14) (3 6 26)) ((2 8 32) (4 4 32) (3 6 24))
     ((0 14 20) (2 6 30) (1 10 16)) ((2 8 30) (4 4 30) (3 8 22) (5 2 120)))))
(define WAVES 6)

;;              raider runner ironclad bat  mender warlord
(define e-hp    (vector 22   13    44      18   28     420))
(define e-speed (vector 0.55 1.05  0.42    0.7  0.5    0.32))
(define e-armor (vector 0    0     3       0    0      3))
(define e-gold  (vector 4    3     7       5    8      60))
(define e-lives (vector 1    1     1       1    1      10))

;;               arrow cannon frost lightning
(define t-cost  (vector 50 80 70 120))
(define t-up    (vector (vector 45 80) (vector 70 120) (vector 60 100) (vector 100 160)))
(define t-range (vector (vector 52 56 62) (vector 44 48 52) (vector 44 48 52) (vector 52 56 60)))
(define t-rate  (vector (vector 22 18 14) (vector 55 50 45) (vector 40 36 32) (vector 70 62 54)))
(define t-dmg   (vector (vector 5 8 12) (vector 10 18 30) (vector 2 3 5) (vector 12 18 26)))
(define t-extra (vector (vector 0 0 0) (vector 22 26 30) (vector 70 90 110) (vector 3 4 5)))
(define t-air   (vector #t #f #t #t))

;; ---------------- the game's state ----------------
(define state 'title)          ; title mapsel build wave mapwon lost victory
(define tick 0) (define frames 0)
(define mapn 0) (define wave 0) (define lives 20) (define gold 0) (define speed 1)
(define grid (make-vector (* MW MH) 0))
(define looks (make-vector (* MW MH) 0))   ; the sprite each tile is drawn with
(define path-x (make-vector 64 0)) (define path-y (make-vector 64 0)) (define path-n 0)
(define fly-x0 0) (define fly-y0 0) (define fly-x1 0) (define fly-y1 0) (define fly-len 1)
(define towers (make-vector (* MW MH) #f))   ; per tile: #(type level cooldown target spent flash)
(define tower-list '())
(define enemies '())   ; #(type x y hp max wp slow-ticks flash alive anim dist slow-factor heal)
(define shots '())     ; #(kind x y target dmg level tx ty)
(define fx '())        ; #(kind x y vx vy t colour text)
(define queue '())     ; (type . gap) still to come this wave
(define spawn-t 0)
(define cx 10) (define cy 5)
(define menu #f) (define menu-sel 0) (define menu-y 146) (define menu-n 0)
(define msg "") (define msg-t 0)
(define shake 0) (define hurt-t 0)
(define last-mx -1) (define last-my -1)
(define best (load "best" (vector 0 0 0 0)))
(define kills 0)

(define (say key) (set! msg (tr key)) (set! msg-t 120))

(define (tile x y)
  (if (or (< x 0) (>= x MW) (< y 0) (>= y MH)) TREE (vector-ref grid (+ x (* y MW)))))

(define (char->tile ch)
  (cond ((string=? ch "#") ROAD) ((string=? ch "=") BRIDGE) ((string=? ch "T") TREE) ((string=? ch "o") ROCK)
        ((string=? ch "~") WATER) ((string=? ch "S") GATE) ((string=? ch "E") KEEP) (else GRASS)))

(define (road? t) (or (= t ROAD) (= t BRIDGE) (= t KEEP)))

;; Read map n into the grid, then walk the road from the gate to the keep.
(define (load-map! n)
  (let ((rows (vector-ref maps n)))
    (let loop ((y 0) (x 0))
      (cond ((>= y MH) #t)
            ((>= x MW) (loop (+ y 1) 0))
            (else
             (let* ((t (char->tile (substring (vector-ref rows y) x (+ x 1))))
                    (i (+ x (* y MW)))
                    (h (modulo (+ (* x 7) (* y 13) (* x y)) 5)))
               (vector-set! grid i t)
               (vector-set! looks i (cond ((= t GRASS) (if (= h 0) 1 0)) ((= t ROAD) 2) ((= t TREE) 3) ((= t ROCK) 4)
                                          ((= t WATER) 5) ((= t BRIDGE) 30) ((= t GATE) 6) (else 7)))
               (when (= t GATE) (set! fly-x0 (+ (* x TILE) 8)) (set! fly-y0 (+ TOP (* y TILE) 8)))
               (when (= t KEEP) (set! fly-x1 (+ (* x TILE) 8)) (set! fly-y1 (+ TOP (* y TILE) 8)))
               (loop y (+ x 1)))))))
  (set! fly-len (sqrt (dist2 fly-x0 fly-y0 fly-x1 fly-y1)))
  (let ((seen (make-vector (* MW MH) #f)))
    (let walk ((x (quotient (- fly-x0 8) TILE)) (y (quotient (- fly-y0 8 TOP) TILE)) (n 0))
      (vector-set! path-x n (+ (* x TILE) 8))
      (vector-set! path-y n (+ TOP (* y TILE) 8))
      (vector-set! seen (+ x (* y MW)) #t)
      (set! path-n (+ n 1))
      (unless (= (tile x y) KEEP)
        (let try ((d 0))
          (when (< d 4)
            (let ((nx (+ x (vector-ref (vector 1 -1 0 0) d))) (ny (+ y (vector-ref (vector 0 0 1 -1) d))))
              (if (and (road? (tile nx ny)) (not (vector-ref seen (+ nx (* ny MW)))))
                  (walk nx ny (+ n 1))
                  (try (+ d 1))))))))))

(define (start-map! n)
  (set! mapn n)
  (load-map! n)
  (set! towers (make-vector (* MW MH) #f))
  (set! tower-list '())
  (set! enemies '()) (set! shots '()) (set! fx '()) (set! queue '())
  (set! wave 0) (set! lives 20) (set! gold (vector-ref start-gold n)) (set! kills 0)
  (set! menu #f) (set! cx 10) (set! cy 5)
  (set! state 'build)
  (say "build_hint"))

;; ---------------- waves and raiders ----------------
(define (start-wave!)
  (set! queue '())
  (for-each (lambda (g)
              (let loop ((k 0))
                (when (< k (cadr g))
                  (set! queue (cons (cons (car g) (caddr g)) queue))
                  (loop (+ k 1)))))
            (reverse (list-ref (vector-ref waves mapn) wave)))
  (set! spawn-t 30)
  (set! state 'wave)
  (if (= wave (- WAVES 1)) (say "boss_wave") (say "wave_go"))
  (sfx 330 0.2 "square"))

(define (level-hp type)                 ; raiders get tougher with every wave
  (int (* (vector-ref e-hp type) (+ 1 (* 0.1 wave) (* 0.25 mapn)))))

(define (spawn! type)
  (let ((hp (level-hp type)))
    (set! enemies (cons (vector type fly-x0 fly-y0 hp hp 1 0 0 #t (rnd 30) 0 1 40) enemies))))

(define (e-type e) (vector-ref e 0)) (define (e-x e) (vector-ref e 1)) (define (e-y e) (vector-ref e 2))
(define (e-alive? e) (vector-ref e 8))
(define (flier? e) (= (e-type e) 3))

(define (spawn-step!)
  (when (pair? queue)
    (set! spawn-t (- spawn-t 1))
    (when (<= spawn-t 0)
      (spawn! (car (car queue)))
      (set! spawn-t (cdr (car queue)))
      (set! queue (cdr queue)))))

(define (leak! e)                       ; a raider reached the bastion
  (vector-set! e 8 #f)
  (set! lives (max 0 (- lives (vector-ref e-lives (e-type e)))))
  (set! hurt-t 20) (set! shake 8)
  (sfx 110 0.3 "saw"))

(define (move-enemy! e)
  (let* ((slow (vector-ref e 6))
         (sp (* (vector-ref e-speed (e-type e)) (if (> slow 0) (vector-ref e 11) 1))))
    (when (> slow 0) (vector-set! e 6 (- slow 1)))
    (when (> (vector-ref e 7) 0) (vector-set! e 7 (- (vector-ref e 7) 1)))
    (vector-set! e 9 (+ (vector-ref e 9) 1))
    (vector-set! e 10 (+ (vector-ref e 10) sp))
    (if (flier? e)
        (let ((f (/ (vector-ref e 10) fly-len)))
          (if (>= f 1)
              (leak! e)
              (begin (vector-set! e 1 (+ fly-x0 (* f (- fly-x1 fly-x0))))
                     (vector-set! e 2 (+ fly-y0 (* f (- fly-y1 fly-y0)))))))
        (let* ((wp (vector-ref e 5)) (tx (vector-ref path-x wp)) (ty (vector-ref path-y wp))
               (dx (- tx (e-x e))) (dy (- ty (e-y e))) (d (+ (abs dx) (abs dy))))
          (if (<= d sp)
              (begin (vector-set! e 1 tx) (vector-set! e 2 ty)
                     (if (>= (+ wp 1) path-n) (leak! e) (vector-set! e 5 (+ wp 1))))
              (begin (vector-set! e 1 (+ (e-x e) (* sp (/ dx d))))
                     (vector-set! e 2 (+ (e-y e) (* sp (/ dy d))))))))
    ;; menders heal the raiders around them now and then
    (when (and (= (e-type e) 4) (e-alive? e))
      (vector-set! e 12 (- (vector-ref e 12) 1))
      (when (<= (vector-ref e 12) 0)
        (vector-set! e 12 50)
        (for-each (lambda (o)
                    (when (and (e-alive? o) (< (dist2 (e-x o) (e-y o) (e-x e) (e-y e)) 900))
                      (vector-set! o 3 (min (vector-ref o 4) (+ (vector-ref o 3) (quotient (vector-ref o 4) 6))))))
                  enemies)
        (add-fx! 'heal (e-x e) (- (e-y e) 6) 0 -0.4 24 11 "")))))

(define (hurt! e dmg pierce)            ; pierce: ignores armour (lightning)
  (when (e-alive? e)
    (let ((d (if pierce dmg (max 1 (- dmg (vector-ref e-armor (e-type e)))))))
      (vector-set! e 3 (- (vector-ref e 3) d))
      (vector-set! e 7 4)
      (when (<= (vector-ref e 3) 0)
        (vector-set! e 8 #f)
        (let ((g (+ (vector-ref e-gold (e-type e)) (quotient (+ (* mapn WAVES) wave) 4))))
          (set! gold (+ gold g))
          (set! kills (+ kills 1))
          (add-fx! 'text (e-x e) (- (e-y e) 8) 0 -0.5 40 10 (string-append "+" (number->string g))))
        (let loop ((k 0))
          (when (< k 6)
            (add-fx! 'puff (e-x e) (e-y e) (- (/ (rnd 21) 10) 1) (- (/ (rnd 21) 10) 1.4) (+ 12 (rnd 12))
                     (if GORE (vector-ref (vector 8 53 52) (rnd 3)) (vector-ref (vector 6 13 5) (rnd 3))) "")
            (loop (+ k 1))))
        (when GORE (add-fx! 'blood (e-x e) (+ (e-y e) 4) 0 0 150 53 ""))
        (when (= (e-type e) 5) (set! shake 12))
        (sfx (+ 200 (rnd 200)) 0.08 "noise")))))

;; ---------------- towers ----------------
(define (t-get v type lvl) (vector-ref (vector-ref v type) lvl))

(define (can-hit? type e) (or (vector-ref t-air type) (not (flier? e))))

(define (find-target i t)               ; the raider in range that is furthest along
  (let ((x (+ (* (modulo i MW) TILE) 8)) (y (+ TOP (* (quotient i MW) TILE) 8))
        (r (t-get t-range (vector-ref t 0) (vector-ref t 1))))
    (let loop ((l enemies) (found #f) (far -1))
      (cond ((null? l) found)
            ((and (e-alive? (car l)) (can-hit? (vector-ref t 0) (car l))
                  (< (dist2 x y (e-x (car l)) (e-y (car l))) (* r r))
                  (> (vector-ref (car l) 10) far))
             (loop (cdr l) (car l) (vector-ref (car l) 10)))
            (else (loop (cdr l) found far))))))

(define (in-range? i t e)
  (let ((r (t-get t-range (vector-ref t 0) (vector-ref t 1))))
    (< (dist2 (+ (* (modulo i MW) TILE) 8) (+ TOP (* (quotient i MW) TILE) 8) (e-x e) (e-y e)) (* r r))))

(define (chain! x y e dmg jumps)        ; lightning: jump to the next raider nearby
  (let ((hit (list e)))
    (let loop ((x x) (y y) (e e) (n 0))
      (add-fx! 'bolt x y (e-x e) (e-y e) 10 12 "")
      (hurt! e dmg #t)
      (when (< n jumps)
        (let next ((l enemies) (best #f) (bd 1600))
          (cond ((null? l) (when best (set! hit (cons best hit)) (loop (e-x e) (e-y e) best (+ n 1))))
                ((and (e-alive? (car l)) (not (memq-e (car l) hit))
                      (< (dist2 (e-x e) (e-y e) (e-x (car l)) (e-y (car l))) bd))
                 (next (cdr l) (car l) (dist2 (e-x e) (e-y e) (e-x (car l)) (e-y (car l)))))
                (else (next (cdr l) best bd))))))))

(define (memq-e x l) (cond ((null? l) #f) ((eq? x (car l)) #t) (else (memq-e x (cdr l)))))

(define (fire! i t e)
  (let* ((type (vector-ref t 0)) (lvl (vector-ref t 1)) (dmg (t-get t-dmg type lvl))
         (x (+ (* (modulo i MW) TILE) 8)) (y (+ TOP (* (quotient i MW) TILE) 4)))
    (vector-set! t 2 (t-get t-rate type lvl))
    (vector-set! t 5 6)
    (case type
      ((0) (set! shots (cons (vector 0 x y e dmg lvl 0 0) shots)) (sfx 880 0.03 "square"))
      ((1) (set! shots (cons (vector 1 x y e dmg lvl (e-x e) (e-y e)) shots)) (sfx 140 0.1 "noise"))
      ((2) (set! shots (cons (vector 2 x y e dmg lvl 0 0) shots)) (sfx 1200 0.05 "sine"))
      (else (chain! x y e dmg (t-get t-extra 3 lvl)) (sfx 600 0.12 "saw")))))

;; Every tick each tower cools down; it looks for a new target only every fourth tick
;; (towers take turns), so many raiders do not slow the machine down.
(define (tower-step! i)
  (let ((t (vector-ref towers i)))
    (when (> (vector-ref t 2) 0) (vector-set! t 2 (- (vector-ref t 2) 1)))
    (when (> (vector-ref t 5) 0) (vector-set! t 5 (- (vector-ref t 5) 1)))
    (let ((e (vector-ref t 3)))
      (when (and e (not (and (e-alive? e) (in-range? i t e))))
        (vector-set! t 3 #f))
      (when (and (not (vector-ref t 3)) (= (modulo (+ tick i) 4) 0))
        (vector-set! t 3 (find-target i t)))
      (when (and (vector-ref t 3) (<= (vector-ref t 2) 0))
        (fire! i t (vector-ref t 3))))))

(define (splash! x y dmg r)
  (for-each (lambda (e) (when (and (not (flier? e)) (< (dist2 x y (e-x e) (e-y e)) (* r r))) (hurt! e dmg #f))) enemies)
  (add-fx! 'ring x y 0 0 12 9 "")
  (set! shake (max shake 3)))

;; Move a shot; #f when it is used up.
(define (shot-step! s)
  (let* ((kind (vector-ref s 0)) (e (vector-ref s 3))
         (tx (if (= kind 1) (vector-ref s 6) (e-x e))) (ty (if (= kind 1) (vector-ref s 7) (e-y e)))
         (sp (vector-ref (vector 4.5 2.6 3.5) kind))
         (dx (- tx (vector-ref s 1))) (dy (- ty (vector-ref s 2))) (d (+ (abs dx) (abs dy))))
    (cond ((and (not (= kind 1)) (not (e-alive? e))) #f)
          ((<= d sp)
           (case kind
             ((0) (hurt! e (vector-ref s 4) #f))
             ((1) (splash! tx ty (vector-ref s 4) (t-get t-extra 1 (vector-ref s 5))))
             (else (hurt! e (vector-ref s 4) #f)
                   (vector-set! e 6 (t-get t-extra 2 (vector-ref s 5)))
                   (vector-set! e 11 (vector-ref (vector 0.55 0.45 0.35) (vector-ref s 5)))
                   (add-fx! 'ring tx ty 0 0 8 12 "")))
           #f)
          (else (vector-set! s 1 (+ (vector-ref s 1) (* sp (/ dx d))))
                (vector-set! s 2 (+ (vector-ref s 2) (* sp (/ dy d))))
                #t))))

(define (step!)
  (set! tick (+ tick 1))
  (spawn-step!)
  (for-each move-enemy! enemies)
  (for-each tower-step! tower-list)
  (set! shots (filter shot-step! shots))
  (set! enemies (filter e-alive? enemies))
  (cond ((<= lives 0)
         (set! state 'lost)
         (sfx 90 0.6 "saw"))
        ((and (null? queue) (null? enemies))
         (set! wave (+ wave 1))
         (if (>= wave WAVES)
             (map-won!)
             (let ((bonus (+ 10 (min 25 (quotient gold 10)))))  ; 10 for the wave, plus interest
               (set! gold (+ gold bonus))
               (set! msg (string-append (tr "interest") " +" (number->string bonus)))
               (set! msg-t 120)
               (set! state 'build)
               (sfx 660 0.15 "square"))))))

(define (map-won!)
  (when (> lives (vector-ref best mapn))
    (vector-set! best mapn lives)
    (save "best" best))
  (set! state (if (and (> (vector-ref best 0) 0) (> (vector-ref best 1) 0) (> (vector-ref best 2) 0)
                       (> (vector-ref best 3) 0))
                  'victory 'mapwon))
  (sfx 880 0.4 "square"))

;; ---------------- effects ----------------
(define (add-fx! kind x y vx vy t col s) (set! fx (cons (vector kind x y vx vy t col s) fx)))

(define (fx-step! f)
  (vector-set! f 5 (- (vector-ref f 5) 1))
  (unless (eq? (vector-ref f 0) 'bolt)
    (vector-set! f 1 (+ (vector-ref f 1) (vector-ref f 3)))
    (vector-set! f 2 (+ (vector-ref f 2) (vector-ref f 4))))
  (when (eq? (vector-ref f 0) 'puff) (vector-set! f 4 (+ (vector-ref f 4) 0.12)))
  (> (vector-ref f 5) 0))

;; ---------------- building ----------------
(define (open-menu!)
  (let* ((i (+ cx (* cy MW))) (t (vector-ref towers i)))
    (set! menu-y (if (< cy 5) 134 22))
    (set! menu-sel 0)
    (cond (t (set! menu 'tower) (set! menu-n 2))
          ((= (tile cx cy) GRASS) (set! menu 'build) (set! menu-n 4) (sfx 500 0.03 "square"))
          (else (set! menu #f) (sfx 120 0.05 "square")))))

(define (up-cost t) (if (< (vector-ref t 1) 2) (t-get t-up (vector-ref t 0) (vector-ref t 1)) 0))

(define (menu-act! k)
  (let* ((i (+ cx (* cy MW))) (t (vector-ref towers i)))
    (cond ((eq? menu 'build)
           (if (>= gold (vector-ref t-cost k))
               (begin
                 (set! gold (- gold (vector-ref t-cost k)))
                 (vector-set! towers i (vector k 0 0 #f (vector-ref t-cost k) 0))
                 (set! tower-list (cons i tower-list))
                 (add-fx! 'ring (+ (* cx TILE) 8) (+ TOP (* cy TILE) 8) 0 0 10 7 "")
                 (set! menu #f)
                 (sfx 700 0.08 "square"))
               (begin (say "no_gold") (sfx 120 0.1 "square"))))
          ((= k 0)
           (cond ((>= (vector-ref t 1) 2) (say "max_level"))
                 ((>= gold (up-cost t))
                  (set! gold (- gold (up-cost t)))
                  (vector-set! t 4 (+ (vector-ref t 4) (up-cost t)))
                  (vector-set! t 1 (+ (vector-ref t 1) 1))
                  (add-fx! 'ring (+ (* cx TILE) 8) (+ TOP (* cy TILE) 8) 0 0 10 10 "")
                  (set! menu #f)
                  (sfx 900 0.1 "square"))
                 (else (say "no_gold") (sfx 120 0.1 "square"))))
          (else
           (let ((back (quotient (* (vector-ref t 4) 7) 10)))
             (set! gold (+ gold back))
             (vector-set! towers i #f)
             (set! tower-list (filter (lambda (j) (not (= j i))) tower-list))
             (add-fx! 'text (+ (* cx TILE) 8) (+ TOP (* cy TILE)) 0 -0.5 40 10 (string-append "+" (number->string back)))
             (set! menu #f)
             (sfx 300 0.1 "square"))))))

(define (option-x k) (+ 68 (* k 48)))

(define (in-box? x y bx by bw bh) (and (>= x bx) (< x (+ bx bw)) (>= y by) (< y (+ by bh))))

(define (send-wave!) (when (eq? state 'build) (set! menu #f) (start-wave!)))
(define (faster!) (set! speed (if (>= speed 3) 1 (+ speed 1))) (sfx 400 0.04 "square"))

(define (play-input!)
  (let ((mx (mouse_x)) (my (mouse_y)) (click (mouse_btnp 0)))
    ;; the mouse moves the cursor when it moves over the map
    (when (and (or (not (= mx last-mx)) (not (= my last-my))) (>= my TOP) (not menu))
      (set! cx (max 0 (min (- MW 1) (quotient mx TILE))))
      (set! cy (max 0 (min (- MH 1) (quotient (- my TOP) TILE)))))
    (set! last-mx mx) (set! last-my my)
    (when (btnp START) (send-wave!))
    (when (btnp C) (faster!))
    (cond ((and click (in-box? mx my 230 2 34 16)) (faster!))
          ((and click (in-box? mx my 268 2 50 16)) (send-wave!))
          (menu
           (when (btnp LEFT) (set! menu-sel (modulo (- menu-sel 1) menu-n)))
           (when (btnp RIGHT) (set! menu-sel (modulo (+ menu-sel 1) menu-n)))
           (cond ((btnp A) (menu-act! menu-sel))
                 ((btnp B) (set! menu #f))
                 (click
                  (let loop ((k 0))
                    (cond ((>= k menu-n)
                           (set! menu #f)
                           (when (>= my TOP)
                             (set! cx (quotient mx TILE)) (set! cy (quotient (- my TOP) TILE))
                             (open-menu!)))
                          ((in-box? mx my (option-x k) (+ menu-y 4) 44 26) (set! menu-sel k) (menu-act! k))
                          (else (loop (+ k 1))))))))
          (else
           (when (and (btnp LEFT) (> cx 0)) (set! cx (- cx 1)))
           (when (and (btnp RIGHT) (< cx (- MW 1))) (set! cx (+ cx 1)))
           (when (and (btnp UP) (> cy 0)) (set! cy (- cy 1)))
           (when (and (btnp DOWN) (< cy (- MH 1))) (set! cy (+ cy 1)))
           (when (or (btnp A) (and click (>= my TOP))) (open-menu!))))))

;; ---------------- the main loop ----------------
(define sel-map 0)

(define (unlocked? n) (or (= n 0) (> (vector-ref best (- n 1)) 0)))

(define (update)
  (set! frames (+ frames 1))
  (when (> msg-t 0) (set! msg-t (- msg-t 1)))
  (when (> shake 0) (set! shake (- shake 1)))
  (when (> hurt-t 0) (set! hurt-t (- hurt-t 1)))
  (set! fx (filter fx-step! fx))
  (case state
    ((title)
     (when (or (btnp A) (btnp START) (mouse_btnp 0))
       (set! state 'mapsel)
       (set! sel-map 0)
       (let loop () (when (and (< sel-map 3) (> (vector-ref best sel-map) 0)) (set! sel-map (+ sel-map 1)) (loop)))
       (sfx 660 0.1 "square")))
    ((mapsel)
     (when (and (btnp LEFT) (> sel-map 0)) (set! sel-map (- sel-map 1)))
     (when (and (btnp RIGHT) (< sel-map 3)) (set! sel-map (+ sel-map 1)))
     (when (btnp B) (set! state 'title))
     (when (mouse_btnp 0)
       (let ((k (quotient (- (mouse_x) 12) 76)))
         (when (and (>= k 0) (< k 4) (>= (mouse_y) 40) (< (mouse_y) 150))
           (set! sel-map k)
           (when (unlocked? k) (start-map! k)))))
     (when (and (eq? state 'mapsel) (btnp A) (unlocked? sel-map)) (start-map! sel-map)))
    ((build wave)
     (play-input!)
     (when (eq? state 'wave)
       (let loop ((k 0))
         (when (and (< k speed) (eq? state 'wave))
           (step!)
           (loop (+ k 1))))))
    ((mapwon victory)
     (when (or (btnp A) (mouse_btnp 0))
       (set! state 'mapsel)
       (set! sel-map (min 3 (+ mapn 1)))))
    ((lost)
     (cond ((or (btnp A) (mouse_btnp 0)) (start-map! mapn))
           ((btnp B) (set! state 'mapsel))))))

;; ---------------- drawing ----------------
(define (draw-map ox oy)
  (let loop ((i 0))
    (when (< i (* MW MH))
      (let ((x (+ ox (* (modulo i MW) TILE))) (y (+ oy TOP (* (quotient i MW) TILE))) (s (vector-ref looks i)))
        (cond ((or (= s 3) (= s 4)) (spr 0 x y) (spr s x y))
              ((= s 7) (spr 2 x y) (spr 7 x y))
              (else (spr s x y))))
      (loop (+ i 1)))))

(define (draw-towers ox oy)
  (for-each (lambda (i)
              (let* ((t (vector-ref towers i)) (x (+ ox (* (modulo i MW) TILE))) (y (+ oy TOP (* (quotient i MW) TILE))))
                (spr (+ 8 (vector-ref t 0)) x y)
                (let pips ((k 0))
                  (when (<= k (vector-ref t 1))
                    (rectfill (+ x 3 (* k 4)) (+ y 13) 3 2 10)
                    (pips (+ k 1))))
                (when (> (vector-ref t 5) 0) (circfill (+ x 8) (+ y 3) 2 (if (= (vector-ref t 0) 2) 12 10)))))
            tower-list))

(define (draw-enemy e ox oy)
  (let* ((type (e-type e)) (x (+ ox (int (e-x e)))) (y (+ oy (int (e-y e))))
         (bob (if (= (modulo (quotient (vector-ref e 9) 8) 2) 0) 0 1))
         (s (if (> (vector-ref e 7) 0) (+ 24 type) (+ 16 type))))
    (when (flier? e) (rectfill (- x 4) (+ y 10) 8 2 33))
    (if (= type 5)
        (sspr (* (modulo s 8) 16) (* (quotient s 8) 16) 16 16 (- x 12) (- y 18 bob) 24 24)
        (spr s (- x 8) (- y 10 bob (if (flier? e) 6 0))))
    (when (> (vector-ref e 6) 0) (pset (- x 5) (- y 9) 12) (pset (+ x 4) (- y 6) 12) (pset (- x 1) (- y 12) 7))
    (when (< (vector-ref e 3) (vector-ref e 4))
      (let ((w (if (= type 5) 20 12)) (top (- y (if (= type 5) 22 (if (flier? e) 19 13)))))
        (rectfill (- x (quotient w 2)) top w 2 8)
        (rectfill (- x (quotient w 2)) top (max 1 (quotient (* w (vector-ref e 3)) (vector-ref e 4))) 2 11)))))

(define (draw-shots ox oy)
  (for-each (lambda (s)
              (let ((x (+ ox (int (vector-ref s 1)))) (y (+ oy (int (vector-ref s 2)))))
                (case (vector-ref s 0)
                  ((0) (rectfill (- x 1) (- y 1) 3 3 4) (pset x y 7))
                  ((1) (circfill x y 3 0) (pset (- x 1) (- y 1) 6))
                  (else (circfill x y 2 12) (pset x y 7)))))
            shots))

(define (zigzag x0 y0 x1 y1 col)        ; a bolt of lightning with a kink in the middle
  (let ((mx (+ (quotient (+ x0 x1) 2) (- (rnd 9) 4))) (my (+ (quotient (+ y0 y1) 2) (- (rnd 9) 4))))
    (line x0 y0 mx my col)
    (line mx my x1 y1 col)))

(define (draw-fx ox oy)
  (for-each (lambda (f)
              (let ((x (+ ox (int (vector-ref f 1)))) (y (+ oy (int (vector-ref f 2)))) (t (vector-ref f 5)) (c (vector-ref f 6)))
                (case (vector-ref f 0)
                  ((puff) (rectfill x y 2 2 c))
                  ((blood) (rectfill (- x 3) y 3 1 c) (rectfill x (+ y 1) 4 1 c) (pset (+ x 3) (- y 1) c))
                  ((ring) (circ x y (- 14 t) c))
                  ((heal) (rectfill (- x 1) (- y 3) 3 7 c) (rectfill (- x 3) (- y 1) 7 3 c))
                  ((bolt) (zigzag x y (+ ox (int (vector-ref f 3))) (+ oy (int (vector-ref f 4))) (if (> t 5) 7 c)))
                  ((text) (text (vector-ref f 7) (- x 7) (- y 1) 0) (text (vector-ref f 7) (- x 8) (- y 2) c)))))
            fx))

(define (draw-hud)
  (rectfill 0 0 320 TOP 1)
  (line 0 (- TOP 1) 319 (- TOP 1) 49)
  (spr 14 2 2)
  (text (number->string lives) 20 6 (if (> hurt-t 0) 8 7))
  (spr 13 50 2)
  (text (number->string gold) 68 6 10)
  (text (string-append (tr "wave") " " (number->string (min WAVES (+ wave 1))) "/" (number->string WAVES)) 110 6 7)
  (rectfill 230 2 34 16 (if (> speed 1) 9 49))
  (spr 22 230 2)
  (text (string-append "x" (number->string speed)) 246 6 7)
  (rectfill 268 2 50 16 (if (eq? state 'build) 3 33))
  (spr 23 268 2)
  (text (tr "next") 284 6 (if (eq? state 'build) 7 5)))

(define (draw-range i type lvl)
  (circ (+ (* (modulo i MW) TILE) 8) (+ TOP (* (quotient i MW) TILE) 8) (t-get t-range type lvl) 7))

(define (draw-menu)
  (let* ((i (+ cx (* cy MW))) (t (vector-ref towers i)))
    (rectfill 64 menu-y 192 34 1)
    (rect 64 menu-y 192 34 12)
    (let loop ((k 0))
      (when (< k menu-n)
        (let ((x (option-x k)) (y (+ menu-y 4)))
          (rectfill x y 44 26 (if (= k menu-sel) 49 17))
          (when (= k menu-sel) (rect x y 44 26 10))
          (cond ((eq? menu 'build)
                 (spr (+ 8 k) (+ x 2) (+ y 1))
                 (text (number->string (vector-ref t-cost k)) (+ x 4) (+ y 17) (if (>= gold (vector-ref t-cost k)) 10 8)))
                ((= k 0)
                 (spr (+ 8 (vector-ref t 0)) (+ x 2) (+ y 1))
                 (text "+" (+ x 20) (+ y 5) 11)
                 (text (if (< (vector-ref t 1) 2) (number->string (up-cost t)) "max") (+ x 4) (+ y 17)
                       (if (>= gold (up-cost t)) 10 8)))
                (else
                 (spr 13 (+ x 2) (+ y 1))
                 (text (number->string (quotient (* (vector-ref t 4) 7) 10)) (+ x 4) (+ y 17) 11))))
        (loop (+ k 1))))
    ;; what the chosen button does
    (let ((key (cond ((eq? menu 'build) (string-append "t" (number->string menu-sel)))
                     ((= menu-sel 0) "upgrade") (else "sell"))))
      (rectfill 64 (+ menu-y 34) 192 10 0)
      (text (tr key) 68 (+ menu-y 35) 7))
    (cond ((eq? menu 'build) (draw-range i menu-sel 0))
          ((and (= menu-sel 0) (< (vector-ref t 1) 2)) (draw-range i (vector-ref t 0) (+ (vector-ref t 1) 1))))))

(define (panel-at x y w h)
  (rectfill x y w h 1)
  (rect x y w h 12)
  (rect (+ x 2) (+ y 2) (- w 4) (- h 4) 49))
(define (panel y h) (panel-at 40 y 240 h))

(define (center s y c) (text s (- 160 (* 4 (string-length s))) y c))

(define (draw-play)
  (let ((ox (if (> shake 0) (- (rnd 5) 2) 0)) (oy (if (> shake 0) (- (rnd 3) 1) 0)))
    (draw-map ox oy)
    (draw-towers ox oy)
    (for-each (lambda (e) (unless (flier? e) (draw-enemy e ox oy))) enemies)
    (draw-shots ox oy)
    (for-each (lambda (e) (when (flier? e) (draw-enemy e ox oy))) enemies)
    (draw-fx ox oy)
    (when (and (not menu) (memq-n (+ cx (* cy MW)) tower-list))
      (let ((t (vector-ref towers (+ cx (* cy MW))))) (draw-range (+ cx (* cy MW)) (vector-ref t 0) (vector-ref t 1))))
    (spr 15 (* cx TILE) (+ TOP (* cy TILE)))
    (when (> hurt-t 0) (rect 0 TOP 320 160 8) (rect 1 (+ TOP 1) 318 158 8))
    (draw-hud)
    (when menu (draw-menu))
    (when (> msg-t 0)
      (rectfill (- 156 (* 4 (string-length msg))) 24 (+ 8 (* 8 (string-length msg))) 12 0)
      (center msg 26 10))))

(define (memq-n x l) (cond ((null? l) #f) ((= x (car l)) #t) (else (memq-n x (cdr l)))))

(define (draw-mapsel)
  (cls 17)
  (center (tr "choose") 10 10)
  (let loop ((k 0))
    (when (< k 4)
      (let ((x (+ 12 (* k 76))) (rows (vector-ref maps k)))
        (rectfill x 40 70 110 (if (unlocked? k) 1 33))
        (rect x 40 70 110 (if (= k sel-map) 10 49))
        (when (= k sel-map) (rect (- x 1) 39 72 112 9))
        (center-in (tr (string-append "map" (number->string k))) x 46 70)
        (if (unlocked? k)
            (begin
              ;; a tiny picture of the map: 3 pixels per tile
              (let mini ((i 0))
                (when (< i (* MW MH))
                  (rectfill (+ x 5 (* 3 (modulo i MW))) (+ 62 (* 3 (quotient i MW))) 3 3
                            (mini-col (substring (vector-ref rows (quotient i MW)) (modulo i MW) (+ (modulo i MW) 1))))
                  (mini (+ i 1))))
              (spr 14 (+ x 8) 100)
              (text (string-append (number->string (vector-ref best k)) "/20") (+ x 26) 104 (if (> (vector-ref best k) 0) 11 6))
              (when (> (vector-ref best k) 0) (center-in (tr "held") x 124 70)))
            (spr 12 (+ x 27) 80)))
      (loop (+ k 1))))
  (center (tr "map_help") 164 6))

(define (center-in s x y w) (text s (+ x (quotient (- w (* 8 (string-length s))) 2)) y 7))

(define (mini-col ch)
  (cond ((string=? ch "#") 42) ((string=? ch "=") 41) ((string=? ch "T") 45) ((string=? ch "o") 37)
        ((string=? ch "~") 50) ((string=? ch "S") 0) ((string=? ch "E") 10) (else 46)))

(define (draw-title)
  (cls 17)
  (draw-map 0 0)
  (rectfill 0 0 320 TOP 17)
  (panel-at 10 30 300 120)
  (spr 7 72 40) (spr 8 232 40)
  (center (tr "title") 46 10)
  (center (tr "tagline") 66 7)
  (center (tr "keys1") 84 6)
  (center (tr "keys2") 96 6)
  (center (tr "keys3") 108 6)
  (when (= (modulo (quotient frames 30) 2) 0) (center (tr "press") 130 9)))

(define (draw)
  (case state
    ((title) (draw-title))
    ((mapsel) (draw-mapsel))
    (else
     (draw-play)
     (case state
       ((mapwon)
        (panel 50 70)
        (center (tr "map_won") 62 11)
        (center (string-append (tr "lives_left") " " (number->string lives)) 80 7)
        (center (tr "press") 100 10))
       ((victory)
        (panel 40 90)
        (center (tr "victory1") 52 10)
        (center (tr "victory2") 70 7)
        (center (string-append (tr "kills") " " (number->string kills)) 86 7)
        (center (tr "press") 108 10))
       ((lost)
        (panel 50 70)
        (center (tr "lost") 62 8)
        (center (tr "retry") 84 7))))))
