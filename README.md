# sml-money

Currency-aware money arithmetic with **exact decimal amounts** in pure Standard
ML — currency codes with minor-unit digits, exact add/sub/multiply, rounding to
minor units, and remainder-conserving `allocate` — built on top of
[`sml-bigdecimal`](https://github.com/sjqtentacles/sml-bigdecimal) for the
underlying arbitrary-precision decimals. Amounts are **never** machine `real`,
so `0.10 + 0.20` is exactly `0.30` and splitting a value never creates or loses
a cent. No FFI, no external dependencies at runtime, and **deterministic**,
byte-identically under both [MLton](http://mlton.org/) and
[Poly/ML](https://www.polyml.org/).

[![CI](https://github.com/sjqtentacles/sml-money/actions/workflows/ci.yml/badge.svg)](https://github.com/sjqtentacles/sml-money/actions/workflows/ci.yml)

## Status

- 107 assertions, green on MLton and Poly/ML.
- Basis-library + vendored `sml-bigdecimal` only; deterministic across
  compilers.
- Vendors `sml-bigdecimal` (Layout B) under
  `lib/github.com/sjqtentacles/sml-bigdecimal/`, so the repo builds standalone.

## Purity

No FFI, no IO inside the library, no wall-clock, no ambient randomness, and no
threads. Amounts are exact decimals (the vendored `Decimal`, a scaled-integer
bignum), so the same inputs always produce the same answer across runs,
machines, and compilers — the test suite and the demo are byte-identical under
MLton and Poly/ML. Because amounts are exact, tests compare them through
`Money.compare`/`Money.toString`, **never** an epsilon on `real`.

## Install

With [`smlpkg`](https://github.com/diku-dk/smlpkg):

```
smlpkg add github.com/sjqtentacles/sml-money
smlpkg sync
```

Include the MLB from your own (it pulls in the vendored `sml-bigdecimal`):

```
local
  $(SML_LIB)/basis/basis.mlb
  lib/github.com/sjqtentacles/sml-money/... (via smlpkg)
in
  ...
end
```

This brings `structure Money` (and the vendored `Decimal`) into scope.

## Quick start

```sml
(* exact arithmetic: no floating-point error *)
val a = Money.ofString Money.USD "0.10"
val b = Money.ofString Money.USD "0.20"
val () = print (Money.toString (Money.add a b) ^ "\n")   (* USD 0.30 *)

(* rounding to the currency's minor units (modes diverge on x.5) *)
val half = Money.ofString Money.USD "0.125"
val up   = Money.round half Money.HALF_UP                (* USD 0.13 *)
val even = Money.round half Money.HALF_EVEN              (* USD 0.12 *)

(* split a value with no penny lost or created *)
val parts = Money.allocate (Money.ofString Money.USD "0.05") [1, 1, 1]
(* [USD 0.02, USD 0.02, USD 0.01] -- sums back to exactly USD 0.05 *)

(* currencies carry their own minor-unit digits *)
val yen  = Money.add (Money.ofString Money.JPY "500") (Money.ofString Money.JPY "250")  (* JPY 750 *)
val fils = Money.ofString Money.BHD "1.500"          (* BHD, 3 minor digits *)
```

## API (`signature MONEY`)

```sml
type currency
type t
datatype roundingMode = HALF_UP | HALF_EVEN | DOWN

exception CurrencyMismatch of string * string
exception BadAmount of string

(* currencies *)
val currency    : { code : string, minorDigits : int } -> currency
val code        : currency -> string
val minorDigits : currency -> int
val sameCurrency : currency * currency -> bool  (* same code and minor digits *)
val USD : currency  val EUR : currency  val GBP : currency
val JPY : currency  val BHD : currency

(* construction *)
val ofString       : currency -> string -> t   (* parse "12.34" *)
val fromMajorMinor : currency -> string -> t   (* alias of ofString *)
val zero           : currency -> t
val currencyOf     : t -> currency
val amount         : t -> Decimal.t

(* arithmetic (add/sub/compare require the SAME currency) *)
val add        : t -> t -> t
val sub        : t -> t -> t
val mulInt     : t -> int -> t
val mulDecimal : t -> Decimal.t -> t
val negate     : t -> t
val compare    : t * t -> order
val isZero     : t -> bool

(* rounding to the currency's minor units *)
val round : t -> roundingMode -> t

(* remainder-conserving split *)
val allocate : t -> int list -> t list

val toString : t -> string                      (* "USD 12.34" *)
```

### Conventions

- **Exact amounts.** An amount is a `Decimal.t` (`coeff * 10^(-scale)`, an
  `IntInf` coefficient), never a `real`. `add`/`sub` keep the max input scale
  and `mulDecimal` keeps `scaleₐ + scaleᵣ`; nothing is rounded implicitly. Use
  `round` to bring a value to its currency's minor units.
- **Currency mismatch.** `add`, `sub`, and `compare` require both operands to
  share a currency code and raise `CurrencyMismatch (codeA, codeB)` otherwise.
  If the minor-unit digits differ, the result has the larger number of them.
- **Parsing.** `ofString` takes an optional `-`, digits, and optionally a `.` with
  more digits. Anything else raises `BadAmount`: `~5`, `+5`, `.5`, `5.`, `1e3`.
- **Rounding modes.** `HALF_UP` rounds half away from zero (`2.5 → 3`),
  `HALF_EVEN` is banker's rounding to the even neighbour (`2.5 → 2`, `3.5 → 4`),
  and `DOWN` truncates toward zero. They diverge exactly on a half-way digit.
- **Allocation.** `allocate m ratios` floors `m` to its minor units, splits the
  integer minor-unit total in proportion to `ratios`, and hands out any
  indivisible remainder units one at a time to the buckets with the largest
  fractional share (ties broken by earlier position). The parts therefore sum
  **exactly** back to the floored total — no minor unit is created or lost.
  Empty, negative, or all-zero `ratios` raise `General.Domain`.

### Supported currencies & rounding

Built-in currencies (code, minor-unit digits): `USD` (2), `EUR` (2), `GBP` (2),
`JPY` (0), `BHD` (3). Build any other with
`Money.currency { code = "KWD", minorDigits = 3 }`. Rounding modes: `HALF_UP`,
`HALF_EVEN` (bankers), `DOWN` (truncate).

## Build & test

```
make test        # MLton
make test-poly   # Poly/ML
make all-tests   # both
make example     # build + run examples/demo.sml
make clean
```

Both compilers run the same strict-TDD suite (107 assertions), all compared by
exact decimal `compare`/`toString` (never a `real` tolerance):

- **exact arithmetic** — `0.10 + 0.20 = 0.30`, sums of pennies, integer and
  decimal-rate multiply, `negate`/`isZero`/`compare` (with `2.50 = 2.5`);
- **currencies** — `JPY` (0 digits) and `BHD` (3 digits) arithmetic and
  rendering, the custom-currency constructor, and the `CurrencyMismatch`
  contract on mixed-currency `add`/`sub`/`compare`;
- **rounding** — boundary cases where `HALF_UP` and `HALF_EVEN` deliberately
  differ on an exact `x.5`, `DOWN` truncation (including negatives), and padding
  short values up to the currency scale;
- **allocation conservation** — `0.05` into `[1,1,1]` yields `0.02/0.02/0.01`,
  proportional splits like `1.00` into `[1,2,3]`, negative amounts, `JPY`/`BHD`,
  and the invariant that every split sums exactly back to the whole.

## Vendoring

This library depends on
[`sml-bigdecimal`](https://github.com/sjqtentacles/sml-bigdecimal), whose
sources are vendored verbatim under
`lib/github.com/sjqtentacles/sml-bigdecimal/` (`decimal.sig`, `decimal.sml`, and
`decimal.mlb`). `src/money.mlb` references that `decimal.mlb` first, then
`money.sig`/`money.sml`; the Poly/ML `use`-chain loads the vendored signature
and structure first, in dependency order. `sml.pkg` records the dependency in
its `require` block so `smlpkg sync` can refresh it. `sml-bigdecimal` is
standalone (no transitive dependencies), and all bignum decimal math lives there
— `sml-money` never reimplements it.

## Example

`make example` shows exact arithmetic, the rounding modes, multi-currency
addition, and a no-cent-lost `allocate` (output is byte-identical under MLton
and Poly/ML):

```
=== sml-money demo ============================================

Exact decimal arithmetic (no floating point):
  0.10 + 0.20      = USD 0.30
  10.00 - 0.01     = USD 9.99
  1.99 * 3         = USD 5.97
  100.00 * 1.0825  = USD 108.250000
  (taxed, rounded) = USD 108.25

Rounding 0.125 USD to cents (modes diverge on x.5):
  HALF_UP   = USD 0.13
  HALF_EVEN = USD 0.12
  DOWN      = USD 0.12

Currencies with different minor units:
  JPY (0 digits): JPY 750
  BHD (3 digits): BHD 1.750

Allocate without losing or creating a cent:
    USD 0.05 by [1,1,1]
    parts: USD 0.02  USD 0.02  USD 0.01
    sum  : USD 0.05
    USD 1.00 by [1,2,3]
    parts: USD 0.17  USD 0.33  USD 0.50
    sum  : USD 1.00
    JPY 100 by [1,1,1]
    parts: JPY 34  JPY 33  JPY 33
    sum  : JPY 100

===============================================================
```

### Poly/ML note

CI builds Poly/ML 5.9.1 from source rather than using the Ubuntu package
(Poly/ML 5.7.1), whose X86 code generator crashes (`asGenReg raised while
compiling`) on some code. See `.github/workflows/ci.yml`.

## License

MIT — see [LICENSE](LICENSE).
