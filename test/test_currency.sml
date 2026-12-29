(* test_currency.sml -- currencies with different minor-unit digits, and the
   currency-mismatch contract.

   JPY has 0 minor digits (whole yen), USD/EUR/GBP have 2, BHD has 3 (fils).
   `add`/`sub`/`compare` REQUIRE matching currencies and raise
   `CurrencyMismatch` otherwise -- that is the documented contract. *)

structure CurrencyTests =
struct
  open Support
  structure M = Money

  fun run () =
    let
      val () = Harness.section "currency: built-in minor digits"
      val () = Harness.checkInt "USD minorDigits = 2" (2, M.minorDigits M.USD)
      val () = Harness.checkInt "EUR minorDigits = 2" (2, M.minorDigits M.EUR)
      val () = Harness.checkInt "GBP minorDigits = 2" (2, M.minorDigits M.GBP)
      val () = Harness.checkInt "JPY minorDigits = 0" (0, M.minorDigits M.JPY)
      val () = Harness.checkInt "BHD minorDigits = 3" (3, M.minorDigits M.BHD)
      val () = Harness.checkString "USD code = USD" ("USD", M.code M.USD)
      val () = Harness.checkString "JPY code = JPY" ("JPY", M.code M.JPY)

      val () = Harness.section "currency: custom constructor"
      val kwd = M.currency { code = "KWD", minorDigits = 3 }
      val () = Harness.checkString "custom code = KWD" ("KWD", M.code kwd)
      val () = Harness.checkInt "custom minorDigits = 3" (3, M.minorDigits kwd)
      val () = Harness.checkRaises "currency negative minorDigits raises"
                 (fn () => M.currency { code = "BAD", minorDigits = ~1 })

      val () = Harness.section "currency: JPY (0 digits) arithmetic and rendering"
      val () = checkMoney "JPY 500 + 250 = 750"
                 ("JPY 750", M.add (M.ofString M.JPY "500") (M.ofString M.JPY "250"))
      val () = checkMoney "JPY round 749.5 HALF_UP = 750"
                 ("JPY 750", M.round (M.ofString M.JPY "749.5") M.HALF_UP)
      val () = checkMoney "JPY toString has no decimal point"
                 ("JPY 1000", M.ofString M.JPY "1000")

      val () = Harness.section "currency: BHD (3 digits) arithmetic and rendering"
      val () = checkMoney "BHD 1.500 + 0.250 = 1.750"
                 ("BHD 1.750", M.add (M.ofString M.BHD "1.500") (M.ofString M.BHD "0.250"))
      val () = checkMoney "BHD round 1.2345 HALF_UP = 1.235"
                 ("BHD 1.235", M.round (M.ofString M.BHD "1.2345") M.HALF_UP)

      val () = Harness.section "currency: mismatch raises CurrencyMismatch"
      val () = Harness.checkRaises "add USD + EUR raises"
                 (fn () => M.add (M.ofString M.USD "1.00") (M.ofString M.EUR "1.00"))
      val () = Harness.checkRaises "sub USD - JPY raises"
                 (fn () => M.sub (M.ofString M.USD "1.00") (M.ofString M.JPY "1"))
      val () = Harness.checkRaises "compare USD vs GBP raises"
                 (fn () => M.compare (M.ofString M.USD "1.00", M.ofString M.GBP "1.00"))
      val () =
        let
          val raisedRight =
            (M.add (M.ofString M.USD "1.00") (M.ofString M.EUR "1.00"); false)
            handle M.CurrencyMismatch (a, b) => (a = "USD" andalso b = "EUR")
                 | _ => false
        in Harness.check "CurrencyMismatch carries both codes" raisedRight end

      val () = Harness.section "currency: same code, other minor digits"
      val usd3 = M.currency { code = "USD", minorDigits = 3 }
      val a = M.ofString M.USD "0.00"
      val b = M.ofString usd3 "1.005"
      fun rounded m = M.round m M.HALF_UP
      val () = checkMoney "USD/2 + USD/3 keeps 3 digits" ("USD 1.005", rounded (M.add a b))
      val () = checkMoney "USD/3 + USD/2 keeps 3 digits" ("USD 1.005", rounded (M.add b a))
      val () = checkMoney "USD/2 - USD/3 keeps 3 digits" ("USD -1.005", rounded (M.sub a b))
      val () = checkMoney "USD/3 - USD/2 keeps 3 digits" ("USD 1.005", rounded (M.sub b a))
      val () = Harness.check "compare USD/2 with USD/3" (M.compare (a, b) = LESS)
      val () = Harness.checkBool "sameCurrency, other digits" (false, M.sameCurrency (M.USD, usd3))
      val () = Harness.checkBool "sameCurrency, other code" (false, M.sameCurrency (M.USD, M.EUR))
      val usd2 = M.currency { code = "USD", minorDigits = 2 }
      val () = Harness.checkBool "sameCurrency, built separately" (true, M.sameCurrency (M.USD, usd2))
      val () = checkMoney "USD + separately built USD" ("USD 1.50",
                 M.add (M.ofString M.USD "1.00") (M.ofString usd2 "0.50"))

      val () = Harness.section "currency: same code adds fine"
      val () = checkMoney "USD + USD ok" ("USD 2.00",
                 M.add (M.ofString M.USD "1.00") (M.ofString M.USD "1.00"))
    in
      ()
    end
end
