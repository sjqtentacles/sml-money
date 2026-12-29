(* money.sml -- currency-aware money with exact decimal amounts.
 *
 * Amounts are the vendored `Decimal` (a scaled-integer bignum: coeff *
 * 10^(-scale)). All arithmetic delegates to `Decimal`, so there is no machine
 * `real` anywhere and no floating-point error: 0.10 + 0.20 is exactly 0.30.
 *
 * A `currency` records an ISO-style code and its number of minor-unit digits.
 * `add`/`sub`/`compare` require matching currencies. `allocate` splits to the
 * minor unit using a largest-remainder method on the integer coefficient at
 * the currency's scale, so the parts always sum back to the whole.
 *)

structure Money :> MONEY =
struct
  structure D = Decimal

  datatype roundingMode = HALF_UP | HALF_EVEN | DOWN

  exception CurrencyMismatch of string * string
  exception BadAmount of string

  type currency = { code : string, minorDigits : int }
  type t = { amount : D.decimal, cur : currency }

  (* --- Currencies -------------------------------------------------------- *)

  fun currency { code, minorDigits } =
      if minorDigits < 0 then raise General.Domain
      else { code = code, minorDigits = minorDigits }

  fun code (c : currency) = #code c
  fun minorDigits (c : currency) = #minorDigits c

  val USD = { code = "USD", minorDigits = 2 }
  val EUR = { code = "EUR", minorDigits = 2 }
  val GBP = { code = "GBP", minorDigits = 2 }
  val JPY = { code = "JPY", minorDigits = 0 }
  val BHD = { code = "BHD", minorDigits = 3 }

  (* Map our public modes to the vendored decimal's rounding modes. *)
  fun dmode HALF_UP   = D.HALF_UP
    | dmode HALF_EVEN = D.HALF_EVEN
    | dmode DOWN      = D.TRUNCATE

  (* --- Construction ------------------------------------------------------ *)

  (* -?[0-9]+(\.[0-9]+)?  -- narrower than `Decimal.fromString`, which also takes
   * '~', '+', ".5" and an exponent (and "1e999999999" asks it for a
   * billion-digit coefficient). *)
  fun isAmount s =
      let
        fun digits t = t <> "" andalso
                       CharVector.all (fn c => c >= #"0" andalso c <= #"9") t
        val body = if String.isPrefix "-" s then String.extract (s, 1, NONE) else s
        val parts = String.fields (fn c => c = #".") body
      in
        List.length parts <= 2 andalso List.all digits parts
      end

  fun ofString cur s =
      case (if isAmount s then D.fromString s else NONE) of
        SOME d => { amount = d, cur = cur }
      | NONE => raise BadAmount s

  fun fromMajorMinor cur s = ofString cur s

  fun zero cur = { amount = D.zero, cur = cur }

  fun currencyOf (m : t) = #cur m
  fun amount (m : t) = #amount m

  (* --- Currency guard ---------------------------------------------------- *)

  fun sameCurrency (a : currency, b : currency) =
      #code a = #code b andalso #minorDigits a = #minorDigits b

  fun requireSame (a : t, b : t) =
      if #code (#cur a) = #code (#cur b) then ()
      else raise CurrencyMismatch (#code (#cur a), #code (#cur b))

  (* The currency of a sum: of two with the same code, the one with more
   * minor-unit digits, so that operand order does not matter. *)
  fun sumCurrency (a : t, b : t) =
      if #minorDigits (#cur b) > #minorDigits (#cur a) then #cur b else #cur a

  (* --- Arithmetic -------------------------------------------------------- *)

  fun add (a : t) (b : t) =
      ( requireSame (a, b)
      ; { amount = D.+ (#amount a, #amount b), cur = sumCurrency (a, b) } )

  fun sub (a : t) (b : t) =
      ( requireSame (a, b)
      ; { amount = D.- (#amount a, #amount b), cur = sumCurrency (a, b) } )

  fun mulInt (m : t) n = { amount = D.* (#amount m, D.fromInt n), cur = #cur m }

  fun mulDecimal (m : t) r = { amount = D.* (#amount m, r), cur = #cur m }

  fun negate (m : t) = { amount = D.~ (#amount m), cur = #cur m }

  fun compare (a : t, b : t) =
      ( requireSame (a, b)
      ; D.compare (#amount a, #amount b) )

  fun isZero (m : t) = (D.compare (#amount m, D.zero) = EQUAL)

  (* --- Rounding ---------------------------------------------------------- *)

  fun round (m : t) mode =
      { amount = D.setScale (dmode mode) (#minorDigits (#cur m)) (#amount m)
      , cur = #cur m }

  (* --- Allocation -------------------------------------------------------- *)

  (* Stable insertion sort of indices [0 .. n-1] by a key, descending, ties
   * keeping the earlier index first. Avoids ListMergeSort (per portability
   * constraints) and is deterministic across compilers. *)
  fun stableSortDesc (keyOf : int -> IntInf.int) (idxs : int list) : int list =
      let
        fun insert (x, []) = [x]
          | insert (x, y :: ys) =
              (* strictly-greater goes before; equal keeps existing order, so
               * the new (later) element is placed after equal-key elements. *)
              if IntInf.> (keyOf x, keyOf y) then x :: y :: ys
              else y :: insert (x, ys)
      in
        List.foldl (fn (x, acc) => insert (x, acc)) [] idxs
      end

  fun allocate (m : t) (ratios : int list) : t list =
      let
        val cur = #cur m
        val md  = #minorDigits cur
        (* Floor the amount to the currency's minor units, then take the integer
         * coefficient: that is the total number of minor units to hand out. *)
        val scaled = D.setScale D.TRUNCATE md (#amount m)
        val totalUnits = D.coeff scaled        (* IntInf, signed *)

        val n = List.length ratios
        val () = if n = 0 then raise General.Domain else ()
        val rs = List.map (fn r =>
                   if r < 0 then raise General.Domain
                   else IntInf.fromInt r) ratios
        val sum = List.foldl (fn (r, acc) => IntInf.+ (r, acc)) (IntInf.fromInt 0) rs
        val () = if sum = IntInf.fromInt 0 then raise General.Domain else ()

        (* Work on the magnitude; reapply the sign per part at the end so the
         * remainder distribution is identical regardless of sign. *)
        val neg = IntInf.< (totalUnits, IntInf.fromInt 0)
        val mag = IntInf.abs totalUnits

        (* base_i = (mag * r_i) div sum ; rem_i = (mag * r_i) mod sum *)
        val products = List.map (fn r => IntInf.* (mag, r)) rs
        val bases = List.map (fn p => IntInf.div (p, sum)) products
        val rems  = List.map (fn p => IntInf.mod (p, sum)) products
        val baseSum = List.foldl (fn (b, acc) => IntInf.+ (b, acc)) (IntInf.fromInt 0) bases
        val remainder = IntInf.- (mag, baseSum)   (* >= 0, < n *)

        (* Indices ranked by largest fractional remainder; the first
         * `remainder` of them each receive one extra minor unit. *)
        val remArr = Vector.fromList rems
        fun remOf i = Vector.sub (remArr, i)
        val ranked = stableSortDesc remOf (List.tabulate (n, fn i => i))
        val getExtra =
            let
              val k = IntInf.toInt remainder
              val winners = List.take (ranked, k)
            in
              fn i => List.exists (fn w => w = i) winners
            end

        (* Final unit count per bucket, with sign reapplied. *)
        val baseArr = Vector.fromList bases
        fun unitsAt i =
            let
              val b = Vector.sub (baseArr, i)
              val u = if getExtra i then IntInf.+ (b, IntInf.fromInt 1) else b
            in
              if neg then IntInf.~ u else u
            end

        (* Turn an integer minor-unit count `u` into the decimal `u * 10^(-md)`
         * at scale `md`. Computed as the exact division u / 10^md to `md`
         * places (exact: the quotient terminates at md digits). *)
        val tenPow = IntInf.pow (IntInf.fromInt 10, md)
        val divisor = D.fromIntInf tenPow
        fun unitsToMoney u =
            { amount = D.div D.TRUNCATE md (D.fromIntInf u, divisor)
            , cur = cur }
      in
        List.tabulate (n, fn i => unitsToMoney (unitsAt i))
      end

  (* --- Rendering --------------------------------------------------------- *)

  fun toString (m : t) =
      #code (#cur m) ^ " " ^ D.toString (#amount m)
end
