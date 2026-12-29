(* money.sig

   Currency-aware money arithmetic with EXACT decimal amounts, in pure Standard
   ML, layered on top of the vendored `sml-bigdecimal` library: an amount is a
   `Decimal.t` (a scaled-integer bignum -- `coeff * 10^(-scale)`), never a
   machine `real`, so cents are never lost to floating-point error and 0.10 +
   0.20 is exactly 0.30.

   A money value pairs an exact amount with a `currency` (an ISO-style code plus
   the number of minor-unit digits, e.g. USD = 2, JPY = 0, BHD = 3). Arithmetic
   that combines two values REQUIRES the same currency and raises
   `CurrencyMismatch` otherwise. Operations that must discard digits (`round`)
   take an explicit `roundingMode`, so precision is never dropped silently.

   Everything is deterministic and behaves identically under MLton and Poly/ML:
   no FFI, no IO, no wall-clock, no ambient randomness, and no threads. Because
   amounts are exact, tests compare them through `compare`/`toString`, never an
   epsilon on `real`.

   Conventions:
     - `add`/`sub`/`compare` require operands with the same currency code;
       mixing currencies raises `CurrencyMismatch`. If two currencies with the
       same code differ in minor-unit digits, the result of `add`/`sub` has the
       one with more digits, whatever the operand order.
     - `round m mode` rounds the amount to the currency's minor-unit digits.
     - `allocate m ratios` splits `m` into parts whose amounts sum EXACTLY back
       to `m` (no penny created or destroyed), distributing any indivisible
       remainder minor-units deterministically (largest fractional share first,
       ties by position). *)

signature MONEY =
sig
  (* A currency: an ISO-style code and its number of minor-unit digits. *)
  type currency

  (* A money value: an exact decimal amount in a particular currency. *)
  type t

  (* Rounding modes for `round` (and any operation reducing scale):
       HALF_UP   -- round half away from zero          (2.5 -> 3, -2.5 -> -3)
       HALF_EVEN -- banker's rounding, round half to even (2.5 -> 2, 3.5 -> 4)
       DOWN      -- truncate toward zero                (2.9 -> 2, -2.9 -> -2) *)
  datatype roundingMode = HALF_UP | HALF_EVEN | DOWN

  (* Raised by operations that combine two values of different currencies
     (add, sub, compare), with the two codes. *)
  exception CurrencyMismatch of string * string

  (* Raised by `ofString`/`fromMajorMinor` on input that is not a valid
     decimal number. *)
  exception BadAmount of string

  (* --- Currencies -------------------------------------------------------- *)

  (* Build a currency from a code and a (non-negative) number of minor-unit
     digits. Raises General.Domain if minorDigits < 0. *)
  val currency : { code : string, minorDigits : int } -> currency

  val code        : currency -> string
  val minorDigits : currency -> int

  (* Two currencies are the same when both the code and the number of minor-unit
     digits are equal. *)
  val sameCurrency : currency * currency -> bool

  (* A few built-ins. *)
  val USD : currency   (* 2 minor digits *)
  val EUR : currency   (* 2 *)
  val GBP : currency   (* 2 *)
  val JPY : currency   (* 0 *)
  val BHD : currency   (* 3 *)

  (* --- Construction ------------------------------------------------------ *)

  (* `ofString cur s` parses a decimal literal (optional leading '-', integer
     part, optional '.' and fractional digits, e.g. "12.34", "-0.05", "100")
     into a money value in `cur`. Raises `BadAmount s` on anything else,
     including '~' or '+' signs, a missing integer part (".5"), exponents
     ("1e3") and spaces. The
     parsed scale is preserved as-is (it is NOT forced to the currency's minor
     digits; use `round` for that). *)
  val ofString : currency -> string -> t

  (* `fromMajorMinor cur s` is an alias of `ofString`: build a value from a
     "major.minor" string such as "12.34". *)
  val fromMajorMinor : currency -> string -> t

  (* `zero cur` is 0 in `cur` (scale 0). *)
  val zero : currency -> t

  val currencyOf : t -> currency
  val amount     : t -> Decimal.t

  (* --- Arithmetic -------------------------------------------------------- *)

  (* `add a b` / `sub a b` add/subtract exact amounts. Both raise
     `CurrencyMismatch` if `a` and `b` are different currencies. The result
     scale is the max of the operand scales (exact; nothing is rounded). *)
  val add : t -> t -> t
  val sub : t -> t -> t

  (* `mulInt m n` scales an amount by an integer `n` (exact). *)
  val mulInt : t -> int -> t

  (* `mulDecimal m r` scales an amount by an exact decimal rate `r` (e.g. a tax
     rate 1.0825); the result is exact (scale = scale m + scale r). Round it
     with `round` to bring it back to minor units. *)
  val mulDecimal : t -> Decimal.t -> t

  (* `negate m` is `-m`. *)
  val negate : t -> t

  (* `compare (a, b)` orders two values in the same currency by amount; raises
     `CurrencyMismatch` if the currencies differ. 2.5 and 2.50 compare EQUAL. *)
  val compare : t * t -> order

  (* `isZero m` is true iff the amount is exactly zero (any scale). *)
  val isZero : t -> bool

  (* --- Rounding ---------------------------------------------------------- *)

  (* `round m mode` rounds the amount to the currency's minor-unit digits with
     `mode`, e.g. USD to 2 places, JPY to 0, BHD to 3. *)
  val round : t -> roundingMode -> t

  (* --- Allocation -------------------------------------------------------- *)

  (* `allocate m ratios` splits `m` into `length ratios` parts whose amounts
     sum EXACTLY to `round m DOWN`-at-minor-units (i.e. `m` must already be at,
     or is first floored to, the currency's minor units; the parts conserve the
     total to the last minor unit). Each part is proportional to its ratio; any
     indivisible remainder minor-units are handed out one at a time to the parts
     with the largest fractional remainder (ties broken by earlier position), so
     the distribution is deterministic and no minor unit is created or lost.

     Raises General.Domain if `ratios` is empty, contains a negative entry, or
     sums to zero. *)
  val allocate : t -> int list -> t list

  (* --- Rendering --------------------------------------------------------- *)

  (* `toString m` renders as "<code> <amount>", e.g. "USD 12.34", "JPY 500",
     "BHD 1.500". Uses ASCII '-' for negatives. *)
  val toString : t -> string
end
