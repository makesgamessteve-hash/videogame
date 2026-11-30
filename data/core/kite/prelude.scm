;; KITE Scheme prelude: list tools written in KITE Scheme itself.
;; Every Scheme cartridge gets these, like the Game Kit.

(define (map f lst)
  (if (null? lst)
      '()
      (cons (f (car lst)) (map f (cdr lst)))))

(define (for-each f lst)
  (unless (null? lst)
    (f (car lst))
    (for-each f (cdr lst))))

(define (filter keep? lst)
  (cond ((null? lst) '())
        ((keep? (car lst)) (cons (car lst) (filter keep? (cdr lst))))
        (else (filter keep? (cdr lst)))))

(define (fold-left f acc lst)
  (if (null? lst)
      acc
      (fold-left f (f acc (car lst)) (cdr lst))))

(define (fold-right f acc lst)
  (if (null? lst)
      acc
      (f (car lst) (fold-right f acc (cdr lst)))))

(define (reduce f default lst)
  (if (null? lst) default (fold-left f (car lst) (cdr lst))))

(define (member x lst)
  (cond ((null? lst) #f)
        ((equal? x (car lst)) lst)
        (else (member x (cdr lst)))))

(define (assoc key alist)
  (cond ((null? alist) #f)
        ((equal? key (car (car alist))) (car alist))
        (else (assoc key (cdr alist)))))

(define (iota n)
  (let loop ((i (- n 1)) (acc '()))
    (if (< i 0) acc (loop (- i 1) (cons i acc)))))

(define (list-tail lst k)
  (if (= k 0) lst (list-tail (cdr lst) (- k 1))))

(define (cadr x) (car (cdr x)))
(define (cddr x) (cdr (cdr x)))
(define (caar x) (car (car x)))
(define (caddr x) (car (cdr (cdr x))))
(define (square x) (* x x))
(define (vector-map f v)
  (let ((out (make-vector (vector-length v) 0)))
    (let loop ((i 0))
      (when (< i (vector-length v))
        (vector-set! out i (f (vector-ref v i)))
        (loop (+ i 1))))
    out))
(define (vector-for-each f v)
  (let loop ((i 0))
    (when (< i (vector-length v))
      (f (vector-ref v i))
      (loop (+ i 1)))))
