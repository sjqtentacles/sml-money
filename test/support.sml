(* support.sml -- shared helpers for the sml-money tests.

   Money amounts are EXACT decimal values (the vendored `Decimal`, a
   scaled-integer bignum), never machine `real`. So every assertion compares
   money through exact equality: either `Money.toString` (a canonical
   "CODE 12.34" rendering) or `Money.compare`/`Decimal.compare`. There is no
   epsilon and no `real` arithmetic anywhere in the suite -- that is the whole
   point of the library. *)

structure Support =
struct
  structure M = Money

  (* Compare two money values for exact, value-level equality (same currency,
     same amount up to decimal value). *)
  fun moneyEq (a, b) = (M.compare (a, b) = EQUAL)

  (* Assert a money value renders to an exact expected string, e.g.
     "USD 12.34". This pins both the amount and the currency. *)
  fun checkMoney name (expected, actual) =
    Harness.checkString name (expected, M.toString actual)

  (* Assert two money values are exactly equal by `Money.compare`. *)
  fun checkSame name (expected, actual) =
    Harness.check name (moneyEq (expected, actual))
end
