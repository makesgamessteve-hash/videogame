local cart = require("kite.cart")

local function boot(src)
  local m = bs.kite_new()
  local ok, err, line = cart.boot(m, { info = { title = "t" }, levels = {}, lang = "scheme" }, src)
  return m, ok, err, line
end

local function run(src)
  local m, ok, err, line = boot(src)
  if not ok then error("did not compile: " .. tostring(err) .. " (line " .. tostring(line) .. ")") end
  for _ = 1, 2 do m:frame({}) end
  local st, e, l = m:status()
  if st == "error" then error("failed: " .. e .. " (line " .. tostring(l) .. ")") end
  return m
end

local function errors(cases)
  for _, case in ipairs(cases) do
    local m, ok, err = boot(case[1])
    if ok then
      for _ = 1, 3 do m:frame({}) end
      local st, e = m:status()
      ok, err = st ~= "error", e
    end
    if ok then error("expected an error for:\n" .. case[1]) end
    if not tostring(err):find(case[2], 1, true) then error("wrong error '" .. tostring(err) .. "' for:\n" .. case[1]) end
  end
end

describe("KITE Scheme", function()
  it("runs real Scheme", function()
    local m = run([[
#| a block
   comment |#
#;(this is skipped)
(define (adder n) (lambda (x) (+ x n)))
(define add5 (adder 5))
(define (swap! v) (let ((t (car v))) (set-car! v (cdr v)) (set-cdr! v t) v))
(define (inc-all lst) (map (lambda (x) (+ x 1)) lst))
(define (bump-param n) (define (get) n) (set! n (+ n 1)) (get))
(define (classify n)
  (case n ((1 2 3) 'small) ((10) "ten") (else 'big)))
(define (no-else n) (cond ((= n 1) 'one)))
(define (deep n) (if (= n 0) 0 (+ 1 (deep (- n 1)))))
(define (last-car lst) (if (null? (cdr lst)) (car lst) (last-car (cdr lst))))
(define (fact n) (let loop ((n n) (acc 1)) (if (= n 0) acc (loop (- n 1) (* acc n)))))
(define v (make-vector 3 0))
(vector-set! v 1 'x)

(define r-closure (add5 10))
(define r-letstar (let* ((a 1) (b (+ a 1)) (a (* b 10))) (+ a b)))
(define r-letrec (letrec ((even? (lambda (n) (if (= n 0) #t (odd? (- n 1)))))
                          (odd? (lambda (n) (if (= n 0) #f (even? (- n 1))))))
                   (list (even? 10) (odd? 7))))
(define r-and (list (and) (or) (and 1 2 3) (or #f 2) (and 1 #f 3) (or #f #f)))
(define r-when (list (when #f 1) (unless #f 2) (when 0 3) (unless 1 4)))
(define r-case (list (classify 2) (classify 10) (classify 99) (no-else 2) (if #f #f)))
(define r-quote '(1 "two" three (4 5) #t 6.5 #\a #\space))
(define r-misc (list (not 0) (not #f) (- 5) (/ 7 2) [* 2 3] (begin) (begin 1 2)
                     (bump-param 1) (car (swap! (cons 1 2))) (inc-all '(1 2))))
(define r-deep (deep 150))
(define r-fact (fact 20))
(define r-last (last-car '(1 2 3)))
(define r-lib
  (list (length '(1 2 3)) (append '(1) '(2 3) '() '(4)) (append) (reverse '(1 2 3)) (list-ref '(a b c) 2)
        (list? '(1 2)) (list? (cons 1 2)) (pair? '()) (null? '())
        (vector-ref v 1) (vector-length (vector 1 2)) (vector? v) (vector-ref (vector-map square (vector 2 3)) 1)
        (+) (*) (+ 1 2 3) (- 10 1 2) (* 1.5 2) (/ 8 2 2) (/ 2) (- 1.5) (< 1 2 3) (> 3 2 2) (= 1 1 1) (<= 1 1 2) (>= 2 2 1)
        (quotient -7 2) (remainder -7 2) (modulo -7 2) (modulo 7 -2) (modulo 6 3) (expt 2 10) (expt 2.0 0.5)
        (floor 2.7) (ceiling 2.1) (truncate -2.7) (round 2.5) (floor 3) (exact 2.6) (inexact 2) (exact->inexact 1) (inexact->exact 1.4)
        (zero? 0) (positive? -1) (negative? -1) (even? 4) (odd? 4)
        (number? 1.5) (string? "a") (symbol? 'a) (procedure? car) (procedure? add5) (boolean? #f) (vector? '())
        (eq? 'a 'a) (eq? '(1) '(1)) (eqv? 1.5 1.5) (eq? car car) (eq? v v) (equal? '(1 (2)) '(1 (2))) (equal? 1 1.0)
        (string-append "a" "b" "c") (number->string 42) (string->number "12") (string->number "1.5") (string->number "x")
        (string-length "hello") (substring "hello" 1 3) (string=? "a" "a") (newline)
        (< (random 5) 5) (fold-right cons '() '(1 2)) (reduce + 0 '(1 2 3)) (reduce + 0 '())
        (member 2 '(1 2 3)) (member 9 '(1)) (assoc 'b '((a 1) (b 2))) (assoc 'z '()) (list-tail '(1 2 3) 2)
        (cadr '(1 2)) (cddr '(1 2 3)) (caar '((1))) (caddr '(1 2 3))))
(vector-for-each (lambda (x) x) v)
(for-each display '(1 2))
(define thing (obj))
(put! thing 'hp 3)
(define r-get (get thing 'hp))
(display (list (cons 1 2) (cons 1 (cons 2 3)) car))
]])
    expect(m:global("r-closure")).to_be(15)
    expect(m:global("r-letstar")).to_be(22)
    expect(m:global("r-deep")).to_be(150)
    expect(m:global("r-fact")).to_be(2432902008176640000)
    expect(m:global("r-get")).to_be(3)
    expect(m:global("r-last")).to_be(3)
  end)

  it("prints Scheme values like Scheme", function()
    local m = run([[(define r (list 1 (cons 2 3) "s" (list 4 (list 5))))]])
    m:load("python", "x = str(r)\n")
    m:frame({})
    expect(m:global("x")).to_be("(1 (2 . 3) 's' (4 (5)))")
  end)

  it("explains mistakes kindly", function()
    errors({
      { "(define x", "never closed" },
      { "(define x 1))", "without its opening partner" },
      { "(define x [1 2)", "should be" },
      { "(define x '(1 . 2))", "Dotted pairs" },
      { "(define x `(1 ,y))", "Quasiquote" },
      { '(define x "abc)', "closing \"" },
      { "(define x #\\abc)", "Unknown character" },
      { "#\\", "needs a character" },
      { '"abc\\', "closing" },
      { "(define x #(1 2))", "(vector 1 2 3)" },
      { "(define x #maybe)", "I don't know" },
      { "(define x 12abc)", "is not a number" },
      { "(define x 'a-very-long-name-that-goes-on-and-on-and-on)", "too long" },
      { "#| never closed", "never closed" },
      { "'", "ends too early" },
      { "(define x ())", "needs a quote" },
      { "(define)", "needs a name and a value" },
      { "(define x 1 2)", "takes one value" },
      { "(define (() x) 1)", "needs a name" },
      { "(define (1 x) 1)", "needs a name" },
      { "(define 1 2)", "needs a name" },
      { "(define (f 1) 1)", "Expected a name" },
      { "(define (f . args) 1)", "Dotted pairs" },
      { "(define f (lambda args 1))", "rest args" },
      { "(define f (lambda (x)))", "needs arguments and a body" },
      { "(define (f))", "needs a name and a value" },
      { "(set! x)", "(set! name value)" },
      { "(let ((x)) x)", "Each binding" },
      { "(let x)", "(let ((name value) ...) body)" },
      { "(cond 1)", "Each cond clause" },
      { "(cond (else 1) (#t 2))", "else must be the last" },
      { "(case)", "(case value clauses...)" },
      { "(case 1 (1))", "Each case clause" },
      { "(case 1 (1 2))", "go in a list" },
      { "(quote 1 2)", "takes one thing" },
      { "(if)", "(if test then else)" },
      { "(when)", "(when test body...)" },
      { "(define x (call/cc car))", "not supported" },
      { "(car '())", "the empty list" },
      { "(car 1 2)", "needs 1 argument" },
      { "(+ 1 \"a\")", "Can't do ADD" },
      { "(+ 1 2 \"a\")", "needs numbers" },
      { "(- )", "at least 1" },
      { "(/ 1 0)", "Division by zero" },
      { "(/ 0)", "Division by zero" },
      { "(define (f x) x) (f 1 2)", "needs 1 argument" },
      { "(define (f x) (g x)) (define (g x) (f2 x)) (f 1)", "I don't know 'f2'" },
      { "(define (deep n) (+ 1 (deep n))) (deep 1)", "endless recursion" },
      { "(length (cons 1 2))", "needs a list" },
      { "(list-ref '(1) 5)", "outside the list" },
      { "(list-ref '(1) 'a)", "whole numbers" },
      { "(vector-ref '(1) 0)", "needs a vector" },
      { "(vector-ref (vector 1) 3)", "outside the vector" },
      { "(vector-length 1)", "needs a vector" },
      { "(make-vector -1)", "0..65536" },
      { "(quotient 1 0)", "Division by zero" },
      { "(quotient 1.5 2)", "whole numbers" },
      { "(expt 'a 2)", "needs numbers" },
      { "(floor 'a)", "needs numbers" },
      { "(even? 1.5)", "whole numbers" },
      { "(zero? 'a)", "needs numbers" },
      { "(string-append \"a\" 1)", "needs texts" },
      { "(number->string 'a)", "needs numbers" },
      { "(string->number 1)", "needs a text" },
      { "(string-length 1)", "needs a text" },
      { "(substring \"abc\" 2 1)", "don't fit" },
      { "(substring 1 0 0)", "needs a text" },
      { "(string=? 1 2)", "needs texts" },
      { "(random 0)", "n > 0" },
      { "(get 1 'a)", "needs a thing" },
      { "(get (obj) 'a)", "has no 'a'" },
      { "(put! 1 'a 2)", "needs a thing" },
      { "(set-car! 1 2)", "pair or list" },
      { "(set-cdr! '() 2)", "pair or list" },
      { "(exact 'a)", "needs numbers" },
      { "(inexact 'a)", "needs numbers" },
      { "(< 1 'a)", "Can't compare" },
      { "(< 1 2 'a)", "needs numbers" },
      { "(newline 1)", "needs 0 argument" },
      { "(make-vector 1 2 3)", "1 to 2 arguments" },
    })
  end)
end)
