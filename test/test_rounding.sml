(* test_rounding.sml -- rounding to a currency's minor units, with boundary
   cases where HALF_UP and HALF_EVEN deliberately diverge on exactly x.5.

   USD rounds to 2 places: 0.125 sits exactly half-way between 0.12 and 0.13.
     HALF_UP   -> 0.13   (away from zero)
     HALF_EVEN -> 0.12   (to the even neighbour)
   and 0.135 -> 0.14 (HALF_UP) / 0.14 (HALF_EVEN, 14 is even). We pick pairs
   that separate the two modes. DOWN always truncates toward zero. *)

structure RoundingTests =
struct
  open Support
  structure M = Money

  fun usd s = M.ofString M.USD s

  fun run () =
    let
      val () = Harness.section "rounding: HALF_UP vs HALF_EVEN differ on x.5"
      (* 0.125 -> 0.13 / 0.12 *)
      val () = checkMoney "0.125 HALF_UP = 0.13"   ("USD 0.13", M.round (usd "0.125") M.HALF_UP)
      val () = checkMoney "0.125 HALF_EVEN = 0.12" ("USD 0.12", M.round (usd "0.125") M.HALF_EVEN)
      (* 0.135 -> 0.14 / 0.14 (round half to even: 13 is odd, 14 even) *)
      val () = checkMoney "0.135 HALF_UP = 0.14"   ("USD 0.14", M.round (usd "0.135") M.HALF_UP)
      val () = checkMoney "0.135 HALF_EVEN = 0.14" ("USD 0.14", M.round (usd "0.135") M.HALF_EVEN)
      (* 2.5 at JPY (0 digits): 3 vs 2 *)
      val () = checkMoney "JPY 2.5 HALF_UP = 3"   ("JPY 3", M.round (M.ofString M.JPY "2.5") M.HALF_UP)
      val () = checkMoney "JPY 2.5 HALF_EVEN = 2" ("JPY 2", M.round (M.ofString M.JPY "2.5") M.HALF_EVEN)
      val () = checkMoney "JPY 3.5 HALF_EVEN = 4" ("JPY 4", M.round (M.ofString M.JPY "3.5") M.HALF_EVEN)

      val () = Harness.section "rounding: DOWN truncates toward zero"
      val () = checkMoney "0.129 DOWN = 0.12"  ("USD 0.12", M.round (usd "0.129") M.DOWN)
      val () = checkMoney "0.121 DOWN = 0.12"  ("USD 0.12", M.round (usd "0.121") M.DOWN)
      val () = checkMoney "-0.129 DOWN = -0.12" ("USD -0.12", M.round (usd "-0.129") M.DOWN)

      val () = Harness.section "rounding: negatives with HALF_UP"
      val () = checkMoney "-0.125 HALF_UP = -0.13" ("USD -0.13", M.round (usd "-0.125") M.HALF_UP)
      val () = checkMoney "-0.125 HALF_EVEN = -0.12" ("USD -0.12", M.round (usd "-0.125") M.HALF_EVEN)

      val () = Harness.section "rounding: pads up to minor digits"
      (* already-short values are padded to the currency scale *)
      val () = checkMoney "USD 5 -> 5.00"   ("USD 5.00", M.round (usd "5") M.HALF_UP)
      val () = checkMoney "USD 5.1 -> 5.10"  ("USD 5.10", M.round (usd "5.1") M.HALF_UP)
      val () = checkMoney "BHD 2 -> 2.000"   ("BHD 2.000", M.round (M.ofString M.BHD "2") M.HALF_UP)
    in
      ()
    end
end
