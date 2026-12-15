import TaxLean.Deduction

/-!
# Properties of the pay-period calculation

Unlike `PdocVectors.lean`, these are not tests. Each theorem holds for every
input that meets its stated conditions.
-/

namespace TaxLean.Deduction

/-! ## Rounding -/

/-- Rounding to the cent moves an amount by at most half a cent. Here `n` is
an amount in hundredths of a cent. -/
theorem roundDiv_error (n : Int) :
    -50 < 100 * roundDiv n 100 - n ∧ 100 * roundDiv n 100 - n ≤ 50 := by
  unfold roundDiv
  omega

/-- Rounding never makes a non-negative amount negative. -/
theorem roundDiv_nonneg (n d : Int) (hn : 0 ≤ n) (hd : 0 < d) : 0 ≤ roundDiv n d :=
  Int.ediv_nonneg (by omega) (by omega)

/-! ## Contributions never exceed the annual maximum -/

/-- One pay period cannot push CPP contributions past `$4,209.00`,
whatever the pay and however many pay periods there are. -/
theorem cpp_cap (x : Input) (h0 : 0 ≤ x.D) (h1 : x.D ≤ 420900) :
    0 ≤ cpp x ∧ x.D + cpp x ≤ 420900 := by
  unfold cpp
  omega

/-- One pay period cannot push CPP2 contributions past `$428.00`. -/
theorem cpp2_cap (x : Input) (h0 : 0 ≤ x.D2) (h1 : x.D2 ≤ 42800) :
    0 ≤ cpp2 x ∧ x.D2 + cpp2 x ≤ 42800 := by
  unfold cpp2
  omega

/-- One pay period cannot push EI premiums past `$1,161.12`. -/
theorem ei_cap (x : Input) (h0 : 0 ≤ x.D1) (h1 : x.D1 ≤ 116112) :
    0 ≤ ei x ∧ x.D1 + ei x ≤ 116112 := by
  unfold ei
  omega

/-- No CPP2 is due until year-to-date pensionable earnings pass the YMPE. -/
theorem cpp2_zero_below_ympe (x : Input) (h : x.PIYTD + x.I ≤ 7670000) : cpp2 x = 0 := by
  unfold cpp2 roundDiv
  omega

/-- CPP year-to-date after a list of pay cheques, starting from `d`. -/
def cppYear (P : Int) : Int → List Int → Int
  | d, [] => d
  | d, i :: rest => cppYear P (d + cpp { P := P, I := i, D := d }) rest

/-- EI year-to-date after a list of pay cheques, starting from `d`. -/
def eiYear (P : Int) : Int → List Int → Int
  | d, [] => d
  | d, i :: rest => eiYear P (d + ei { P := P, I := i, D1 := d }) rest

/-- Over any sequence of pay cheques, of any amounts and any length, total
CPP deducted stays between zero and `$4,209.00`. -/
theorem cppYear_bounded (P : Int) (pays : List Int) (d : Int)
    (h0 : 0 ≤ d) (h1 : d ≤ 420900) :
    0 ≤ cppYear P d pays ∧ cppYear P d pays ≤ 420900 := by
  induction pays generalizing d with
  | nil => exact ⟨h0, h1⟩
  | cons i rest ih =>
    have h : 0 ≤ cpp { P := P, I := i, D := d } ∧ d + cpp { P := P, I := i, D := d } ≤ 420900 :=
      cpp_cap { P := P, I := i, D := d } h0 h1
    exact ih _ (by omega) (by omega)

/-- Over any sequence of pay cheques, total EI deducted stays between zero
and `$1,161.12`. -/
theorem eiYear_bounded (P : Int) (pays : List Int) (d : Int)
    (h0 : 0 ≤ d) (h1 : d ≤ 116112) :
    0 ≤ eiYear P d pays ∧ eiYear P d pays ≤ 116112 := by
  induction pays generalizing d with
  | nil => exact ⟨h0, h1⟩
  | cons i rest ih =>
    have h : 0 ≤ ei { P := P, I := i, D1 := d } ∧ d + ei { P := P, I := i, D1 := d } ≤ 116112 :=
      ei_cap { P := P, I := i, D1 := d } h0 h1
    exact ih _ (by omega) (by omega)

/-! ## Monotonicity of contributions -/

/-- More pay never means less CPP, all else equal. -/
theorem cpp_mono (x : Input) (i' : Int) (h : x.I ≤ i') : cpp x ≤ cpp { x with I := i' } := by
  unfold cpp roundDiv
  simp only
  omega

/-- More pay never means less EI, all else equal. -/
theorem ei_mono (x : Input) (i' : Int) (h : x.I ≤ i') : ei x ≤ ei { x with I := i' } := by
  unfold ei roundDiv
  simp only
  omega

/-! ## Tax is never negative -/

/-- Federal tax for the period is never negative. -/
theorem fedTax_nonneg (x : Input) (hP : 0 < x.P) : 0 ≤ fedTax x :=
  roundDiv_nonneg _ _ (by unfold fedAnnual; omega) hP

/-- Ontario tax for the period is never negative. -/
theorem onTax_nonneg (x : Input) (hP : 0 < x.P) : 0 ≤ onTax x :=
  roundDiv_nonneg _ _ (by unfold onAnnual; simp only; omega) hP

/-- The Ontario Health Premium is between zero and `$900` a year. -/
theorem healthPremium_bounds (a : Int) : 0 ≤ healthPremium a ∧ healthPremium a ≤ 90000 := by
  unfold healthPremium lesser roundDiv
  tax_arith

/-- The Ontario tax reduction never exceeds `$306`. -/
theorem reduction_le (t : Int) : reduction t ≤ 30600 := by
  unfold reduction
  omega

/-! ## A raise can lower take-home pay -/

/-- On monthly pay, a raise of one cent at `$15,666.83` lowers take-home pay
by six cents. This comes from rounding, not from the statute. -/
theorem raise_lowers_net_pay :
    netPay { P := 12, I := 1566684 } = netPay { P := 12, I := 1566683 } - 6 := by
  decide

/-! ## The EI ceiling anomaly in PDOC -/

/-- A monthly employee whose insurable earnings will land exactly on the
`$70,800.00` ceiling this period. `i` is the gross pay. -/
def atEiCeiling (i : Int) : Input :=
  { P := 12, I := i, PIYTD := 6130578, D := 332383, IEYTD := 6130578, D1 := 100541 }

/-- At exactly the ceiling, federal and Ontario tax together are `$2.61`
higher than one cent below it and one cent above it. The EI premium itself
is the same in all three cases. The middle case is a recorded PDOC result
(`pdoc/stress3.json`); five more recorded cases show the same behaviour. -/
theorem ei_ceiling_anomaly :
    fedTax (atEiCeiling 949422) + onTax (atEiCeiling 949422)
        = fedTax (atEiCeiling 949421) + onTax (atEiCeiling 949421) + 261
    ∧ fedTax (atEiCeiling 949423) + onTax (atEiCeiling 949423)
        = fedTax (atEiCeiling 949421) + onTax (atEiCeiling 949421)
    ∧ ei (atEiCeiling 949421) = ei (atEiCeiling 949422)
    ∧ ei (atEiCeiling 949422) = ei (atEiCeiling 949423) := by
  decide

/-! ## Deductions never exceed the pay -/

set_option maxHeartbeats 4000000 in
/-- On biweekly pay with the basic claim amounts and nothing year-to-date,
take-home pay is never negative, for every gross amount. The proof runs
through the whole calculation and takes about two minutes to check. -/
theorem netPay_nonneg_biweekly (i : Int) (h : 0 ≤ i) : 0 ≤ netPay { P := 26, I := i } := by
  simp only [netPay, fedTax, onTax, fedAnnual, onAnnual, onBasic, k1, k2, k4, k1p, k2p,
    cppCreditBase, eiCreditBase, annualIncome, taxablePeriod, f5, cpp, cpp2, ei, cppExemption,
    fedRateTax, onRateTax, surtax, healthPremium, reduction, lesser, roundDiv]
  omega

end TaxLean.Deduction
