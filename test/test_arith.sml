(* test_arith.sml -- exact decimal arithmetic with no floating-point error.

   The headline property of money is that amounts are exact: 0.10 + 0.20 is
   exactly 0.30, not 0.30000000000000004. Every assertion here compares through
   `Money.toString` or `Money.compare`, never a `real` epsilon. *)

structure ArithTests =
struct
  open Support
  structure M = Money

  fun usd s = M.ofString M.USD s

  fun run () =
    let
      val () = Harness.section "arith: exact add/sub (no float error)"
      val () = checkMoney "0.10 + 0.20 = 0.30 exactly"
                 ("USD 0.30", M.add (usd "0.10") (usd "0.20"))
      val () = checkMoney "0.1 + 0.2 (scale 1) = 0.3"
                 ("USD 0.3", M.add (usd "0.1") (usd "0.2"))
      val () = checkMoney "12.34 + 0.66 = 13.00"
                 ("USD 13.00", M.add (usd "12.34") (usd "0.66"))
      val () = checkMoney "10.00 - 0.01 = 9.99"
                 ("USD 9.99", M.sub (usd "10.00") (usd "0.01"))
      val () = checkMoney "0.30 - 0.10 - 0.20 = 0.00"
                 ("USD 0.00",
                  M.sub (M.sub (usd "0.30") (usd "0.10")) (usd "0.20"))

      val () = Harness.section "arith: sum of pennies"
      val tenCents =
        List.foldl (fn (_, acc) => M.add acc (usd "0.10")) (M.zero M.USD)
          (List.tabulate (10, fn i => i))
      val () = checkMoney "0.10 added ten times = 1.00 (scale max)"
                 ("USD 1.00", tenCents)
      val () = Harness.check "ten dimes compares EQUAL to 1.00"
                 (M.compare (tenCents, usd "1.00") = EQUAL)

      val () = Harness.section "arith: scalar multiply"
      val () = checkMoney "1.99 * 3 = 5.97" ("USD 5.97", M.mulInt (usd "1.99") 3)
      val () = checkMoney "0.10 * 0 = 0.00" ("USD 0.00", M.mulInt (usd "0.10") 0)
      (* an exact decimal rate: 100.00 * 1.0825 = 108.250000 (exact) *)
      val rate = valOf (Decimal.fromString "1.0825")
      val () = checkMoney "100.00 * 1.0825 = 108.250000 (exact)"
                 ("USD 108.250000", M.mulDecimal (usd "100.00") rate)

      val () = Harness.section "arith: negate / isZero / compare"
      val () = checkMoney "negate 12.34 = -12.34" ("USD -12.34", M.negate (usd "12.34"))
      val () = checkMoney "negate -5.00 = 5.00" ("USD 5.00", M.negate (usd "-5.00"))
      val () = Harness.checkBool "isZero 0.00 = true" (true, M.isZero (usd "0.00"))
      val () = Harness.checkBool "isZero 0 (scale 0) = true" (true, M.isZero (usd "0"))
      val () = Harness.checkBool "isZero 0.01 = false" (false, M.isZero (usd "0.01"))
      val () = Harness.check "compare 1.00 < 1.01" (M.compare (usd "1.00", usd "1.01") = LESS)
      val () = Harness.check "compare 2.50 = 2.5 (value equality)"
                 (M.compare (usd "2.50", usd "2.5") = EQUAL)
      val () = Harness.check "compare 1.01 > 1.00" (M.compare (usd "1.01", usd "1.00") = GREATER)

      val () = Harness.section "arith: parsing errors"
      val () = Harness.checkRaises "ofString \"\" raises" (fn () => usd "")
      val () = Harness.checkRaises "ofString \"abc\" raises" (fn () => usd "abc")
      val () = Harness.checkRaises "ofString \"1.2.3\" raises" (fn () => usd "1.2.3")
      fun bad s =
        Harness.check ("ofString \"" ^ s ^ "\" raises BadAmount")
          ((ignore (usd s); false) handle M.BadAmount s' => s = s' | _ => false)
      val () = List.app bad
        ["1e3", "1E3", "1.5e-3", "1.5e-2147483647", "~5", "+5", "~0.05", ".5",
         "-.5", "5.", "-", ".", "-.", "--1", "-+1", "1-", " 1", "1 ", "1,000", "0x10"]
      val () = Harness.checkRaises "fromMajorMinor \"1e3\" raises"
                 (fn () => M.fromMajorMinor M.USD "1e3")

      val () = Harness.section "arith: accepted literals"
      fun good (s, shown) = checkMoney ("ofString \"" ^ s ^ "\"") ("USD " ^ shown, usd s)
      val () = List.app good
        [("0", "0"), ("-0.05", "-0.05"), ("00.10", "0.10"), ("100", "100"),
         ("12345678901234567890.123456789", "12345678901234567890.123456789")]
    in
      ()
    end
end
