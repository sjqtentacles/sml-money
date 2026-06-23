(* demo.sml

   A tour of `sml-money`: exact decimal money on top of the vendored
   `sml-bigdecimal`. Shows that 0.10 + 0.20 is exactly 0.30, rounding modes on
   a half-way value, and a no-penny-lost `allocate`. Output is byte-identical
   across MLton and Poly/ML (exact decimal rendering, deterministic split).

   Build and run with `make example`. *)

structure M = Money

fun line s = print (s ^ "\n")

fun showAlloc (label, m, ratios) =
  let
    val parts = M.allocate m ratios
    val sum =
      case parts of
        p :: ps => List.foldl (fn (a, acc) => M.add acc a) p ps
      | [] => M.zero (M.currencyOf m)
    val () = line (label ^ "  " ^ M.toString m ^ " by ["
                   ^ String.concatWith "," (List.map Int.toString ratios) ^ "]")
    val () = line ("    parts: " ^ String.concatWith "  " (List.map M.toString parts))
    val () = line ("    sum  : " ^ M.toString sum)
  in
    ()
  end

val () = line "=== sml-money demo ============================================"
val () = line ""
val () = line "Exact decimal arithmetic (no floating point):"
val () = line ("  0.10 + 0.20      = " ^ M.toString (M.add (M.ofString M.USD "0.10") (M.ofString M.USD "0.20")))
val () = line ("  10.00 - 0.01     = " ^ M.toString (M.sub (M.ofString M.USD "10.00") (M.ofString M.USD "0.01")))
val () = line ("  1.99 * 3         = " ^ M.toString (M.mulInt (M.ofString M.USD "1.99") 3))
val rate = valOf (Decimal.fromString "1.0825")
val () = line ("  100.00 * 1.0825  = " ^ M.toString (M.mulDecimal (M.ofString M.USD "100.00") rate))
val () = line ("  (taxed, rounded) = " ^ M.toString (M.round (M.mulDecimal (M.ofString M.USD "100.00") rate) M.HALF_EVEN))
val () = line ""

val () = line "Rounding 0.125 USD to cents (modes diverge on x.5):"
val () = line ("  HALF_UP   = " ^ M.toString (M.round (M.ofString M.USD "0.125") M.HALF_UP))
val () = line ("  HALF_EVEN = " ^ M.toString (M.round (M.ofString M.USD "0.125") M.HALF_EVEN))
val () = line ("  DOWN      = " ^ M.toString (M.round (M.ofString M.USD "0.129") M.DOWN))
val () = line ""

val () = line "Currencies with different minor units:"
val () = line ("  JPY (0 digits): " ^ M.toString (M.add (M.ofString M.JPY "500") (M.ofString M.JPY "250")))
val () = line ("  BHD (3 digits): " ^ M.toString (M.add (M.ofString M.BHD "1.500") (M.ofString M.BHD "0.250")))
val () = line ""

val () = line "Allocate without losing or creating a cent:"
val () = showAlloc ("  ", M.ofString M.USD "0.05", [1, 1, 1])
val () = showAlloc ("  ", M.ofString M.USD "1.00", [1, 2, 3])
val () = showAlloc ("  ", M.ofString M.JPY "100", [1, 1, 1])
val () = line ""
val () = line "==============================================================="
