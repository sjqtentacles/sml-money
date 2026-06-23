(* test_allocate.sml -- splitting an amount by integer ratios WITHOUT creating
   or losing a single minor unit.

   The conservation law: for any ratios, the parts returned by `allocate` sum
   EXACTLY (by `Money.compare`) back to the input rounded to the currency's
   minor units. Indivisible remainder units go to the largest fractional shares
   first (ties by earlier position), so the split is deterministic. We verify
   both the conservation invariant and the exact per-part amounts. *)

structure AllocateTests =
struct
  open Support
  structure M = Money

  fun usd s = M.ofString M.USD s

  (* Sum a non-empty list of money via add (same currency). *)
  fun sumOf (x :: xs) = List.foldl (fn (a, acc) => M.add acc a) x xs
    | sumOf [] = raise Fail "sumOf: empty"

  fun strs ms = List.map M.toString ms

  fun run () =
    let
      val () = Harness.section "allocate: the classic 0.05 / [1,1,1] case"
      val parts = M.allocate (usd "0.05") [1, 1, 1]
      val () = Harness.checkStringList "0.05 -> [0.02,0.02,0.01]"
                 (["USD 0.02", "USD 0.02", "USD 0.01"], strs parts)
      val () = Harness.check "0.05 parts sum back to 0.05"
                 (M.compare (sumOf parts, usd "0.05") = EQUAL)

      val () = Harness.section "allocate: proportional split 1.00 / [1,2,3]"
      val p2 = M.allocate (usd "1.00") [1, 2, 3]
      val () = Harness.checkStringList "1.00 -> [0.17,0.33,0.50]"
                 (["USD 0.17", "USD 0.33", "USD 0.50"], strs p2)
      val () = Harness.check "1.00 [1,2,3] parts sum back to 1.00"
                 (M.compare (sumOf p2, usd "1.00") = EQUAL)

      val () = Harness.section "allocate: exact divisions leave no remainder"
      val p3 = M.allocate (usd "0.10") [1, 1]
      val () = Harness.checkStringList "0.10 -> [0.05,0.05]"
                 (["USD 0.05", "USD 0.05"], strs p3)
      val p4 = M.allocate (usd "0.10") [7, 3]
      val () = Harness.checkStringList "0.10 [7,3] -> [0.07,0.03]"
                 (["USD 0.07", "USD 0.03"], strs p4)

      val () = Harness.section "allocate: negative amount conserves too"
      val p5 = M.allocate (usd "-0.05") [1, 1, 1]
      val () = Harness.checkStringList "-0.05 -> [-0.02,-0.02,-0.01]"
                 (["USD -0.02", "USD -0.02", "USD -0.01"], strs p5)
      val () = Harness.check "-0.05 parts sum back to -0.05"
                 (M.compare (sumOf p5, usd "-0.05") = EQUAL)

      val () = Harness.section "allocate: JPY (0 minor digits)"
      val p6 = M.allocate (M.ofString M.JPY "100") [1, 1, 1]
      val () = Harness.checkStringList "JPY 100 -> [34,33,33]"
                 (["JPY 34", "JPY 33", "JPY 33"], strs p6)
      val () = Harness.check "JPY 100 parts sum back to 100"
                 (M.compare (sumOf p6, M.ofString M.JPY "100") = EQUAL)

      val () = Harness.section "allocate: BHD (3 minor digits)"
      val p7 = M.allocate (M.ofString M.BHD "1.000") [1, 1, 1]
      val () = Harness.checkStringList "BHD 1.000 -> [0.334,0.333,0.333]"
                 (["BHD 0.334", "BHD 0.333", "BHD 0.333"], strs p7)
      val () = Harness.check "BHD 1.000 parts sum back to 1.000"
                 (M.compare (sumOf p7, M.ofString M.BHD "1.000") = EQUAL)

      val () = Harness.section "allocate: single bucket gets everything"
      val p8 = M.allocate (usd "12.34") [1]
      val () = Harness.checkStringList "12.34 / [1] -> [12.34]" (["USD 12.34"], strs p8)

      val () = Harness.section "allocate: invalid ratios raise"
      val () = Harness.checkRaises "empty ratios raise" (fn () => M.allocate (usd "1.00") [])
      val () = Harness.checkRaises "negative ratio raises" (fn () => M.allocate (usd "1.00") [1, ~1])
      val () = Harness.checkRaises "all-zero ratios raise" (fn () => M.allocate (usd "1.00") [0, 0])
    in
      ()
    end
end
