import TaxLean.Rules.QuebecTax
import TaxLean.Editions

/-!
# Quebec income tax: amounts and worked examples

The examples are from appendices 1 and 2 of TP-1015.F for 2024 to 2027. Each
gives the tax for a stage of the year, so the year-to-date QPP amounts
differ. Lean checks that the rules give the published result to the cent.
-/

namespace TaxLean.QuebecTax

/-- Proves `TableVerified` for one edition. -/
local macro "verify_table " e:ident : tactic =>
  `(tactic| (constructor <;> first
      | decide
      | (unfold ConstantsExact; decide)
      | (simp only [$e:ident, Table.StatutoryMono, Table.StatutoryMarginal, Table.DipBound,
          Table.published, Table.publishedFrom, Boundary.below, decide_eq_true_eq, Table.statutory, Table.statutoryFrom,
          Table.topRate, Table.topRateFrom, over]
         intros
         tax_arith)))

theorem table_jan2024 : TableVerified jan2024.quebec.brackets := by verify_table jan2024
theorem table_jan2025 : TableVerified jan2025.quebec.brackets := by verify_table jan2025
theorem table_jul2025 : TableVerified jul2025.quebec.brackets := by verify_table jul2025
theorem table_jan2026 : TableVerified jan2026.quebec.brackets := by verify_table jan2026
theorem table_jul2026 : TableVerified jul2026.quebec.brackets := by verify_table jul2026
theorem table_jan2027 : TableVerified jan2027.quebec.brackets := by verify_table jan2027

/-! ## 2024: regular payments (appendix 1) -/

example : regular jan2024 { E := 2183000, Q := 25000 }
    { province := .ON, P := 52, I := 150000, F := 10000, TC := 0, TCP := 0, D := 0, D2 := 0, PIYTD := 0 } = 11217 := by decide
example : regular jan2024 { E := 2183000, Q := 0 }
    { province := .ON, P := 52, I := 150000, F := 10000, TC := 0, TCP := 0, D := 0, D2 := 0, PIYTD := 0 } = 14967 := by decide
example : regular jan2024 { E := 2183000, Q := 0 }
    { province := .ON, P := 52, I := 150000, F := 10000, TC := 0, TCP := 0, D := 412605, D2 := 0, PIYTD := 6750000 } = 14759 := by decide
example : regular jan2024 { E := 2183000, Q := 0 }
    { province := .ON, P := 52, I := 150000, F := 10000, TC := 0, TCP := 0, D := 416000, D2 := 2000, PIYTD := 6900000 } = 14100 := by decide
example : regular jan2024 { E := 2183000, Q := 0 }
    { province := .ON, P := 52, I := 150000, F := 10000, TC := 0, TCP := 0, D := 416000, D2 := 8000, PIYTD := 7050000 } = 14100 := by decide
example : regular jan2024 { E := 2183000, Q := 0 }
    { province := .ON, P := 52, I := 150000, F := 10000, TC := 0, TCP := 0, D := 416000, D2 := 14000, PIYTD := 7200000 } = 14328 := by decide
example : regular jan2024 { E := 2183000, Q := 0 }
    { province := .ON, P := 52, I := 150000, F := 10000, TC := 0, TCP := 0, D := 416000, D2 := 18800, PIYTD := 7350000 } = 15240 := by decide

/-! ## 2024: a retroactive payment, method 2 (appendix 2) -/

example : lumpSum2 jan2024 { E := 2183000 }
    { pay := { province := .ON, P := 52, I := 150000, F := 10000, TC := 0, TCP := 0 }, B := 400000, F3 := 40000 } = 67649 := by decide

/-! ## 2025: regular payments (appendix 1) -/

example : regular jan2025 { E := 2183000, Q := 25000 }
    { province := .ON, P := 26, I := 400000, F := 20000, TC := 0, TCP := 0, D := 0, D2 := 0, PIYTD := 0 } = 44685 := by decide
example : regular jan2025 { E := 2183000, Q := 25000 }
    { province := .ON, P := 26, I := 400000, F := 20000, TC := 0, TCP := 0, D := 420546, D2 := 0, PIYTD := 6800000 } = 44490 := by decide
example : regular jan2025 { E := 2183000, Q := 25000 }
    { province := .ON, P := 26, I := 400000, F := 20000, TC := 0, TCP := 0, D := 433920, D2 := 2800, PIYTD := 7200000 } = 42379 := by decide
example : regular jan2025 { E := 2183000, Q := 25000 }
    { province := .ON, P := 26, I := 400000, F := 20000, TC := 0, TCP := 0, D := 433920, D2 := 18800, PIYTD := 7600000 } = 42379 := by decide
example : regular jan2025 { E := 2183000, Q := 0 }
    { province := .ON, P := 26, I := 400000, F := 20000, TC := 0, TCP := 0, D := 433920, D2 := 34800, PIYTD := 8000000 } = 48257 := by decide
example : regular jan2025 { E := 2183000, Q := 0 }
    { province := .ON, P := 26, I := 400000, F := 20000, TC := 0, TCP := 0, D := 433920, D2 := 39600, PIYTD := 8400000 } = 49169 := by decide

/-! ## 2025: a retroactive payment, method 2 (appendix 2) -/

example : lumpSum2 jan2025 { E := 2183000 }
    { pay := { province := .ON, P := 52, I := 150000, F := 10000, TC := 0, TCP := 0 }, B := 400000, F3 := 40000 } = 67649 := by decide

/-! ## 2026: regular payments (appendix 1) -/

example : regular jan2026 { E := 2183000, Q := 25000 }
    { province := .ON, P := 26, I := 400000, F := 20000, TC := 0, TCP := 0, D := 0, D2 := 0, PIYTD := 0 } = 44451 := by decide
example : regular jan2026 { E := 2183000, Q := 25000 }
    { province := .ON, P := 26, I := 400000, F := 20000, TC := 0, TCP := 0, D := 438336, D2 := 0, PIYTD := 7200000 } = 43832 := by decide
example : regular jan2026 { E := 2183000, Q := 25000 }
    { province := .ON, P := 26, I := 400000, F := 20000, TC := 0, TCP := 0, D := 447930, D2 := 5600, PIYTD := 7600000 } = 42146 := by decide
example : regular jan2026 { E := 2183000, Q := 25000 }
    { province := .ON, P := 26, I := 400000, F := 20000, TC := 0, TCP := 0, D := 447930, D2 := 21600, PIYTD := 8000000 } = 42146 := by decide
example : regular jan2026 { E := 2183000, Q := 0 }
    { province := .ON, P := 26, I := 400000, F := 20000, TC := 0, TCP := 0, D := 447930, D2 := 37600, PIYTD := 8400000 } = 48176 := by decide
example : regular jan2026 { E := 2183000, Q := 0 }
    { province := .ON, P := 26, I := 400000, F := 20000, TC := 0, TCP := 0, D := 447930, D2 := 41600, PIYTD := 8800000 } = 48936 := by decide

/-! ## 2026: a retroactive payment, method 2 (appendix 2) -/

example : lumpSum2 jan2026 { E := 2183000 }
    { pay := { province := .ON, P := 52, I := 150000, F := 10000, TC := 0, TCP := 0 }, B := 400000, F3 := 40000 } = 67649 := by decide

/-! ## 2027: regular payments (appendix 1) -/

example : regular jan2027 { E := 2183000, Q := 25000 }
    { province := .ON, P := 26, I := 410000, F := 20000, TC := 0, TCP := 0, D := 0, D2 := 0, PIYTD := 0 } = 45973 := by decide
example : regular jan2027 { E := 2183000, Q := 25000 }
    { province := .ON, P := 26, I := 410000, F := 20000, TC := 0, TCP := 0, D := 449676, D2 := 0, PIYTD := 7380000 } = 45468 := by decide
example : regular jan2027 { E := 2183000, Q := 25000 }
    { province := .ON, P := 26, I := 410000, F := 20000, TC := 0, TCP := 0, D := 461160, D2 := 4800, PIYTD := 7790000 } = 43610 := by decide
example : regular jan2027 { E := 2183000, Q := 25000 }
    { province := .ON, P := 26, I := 410000, F := 20000, TC := 0, TCP := 0, D := 461160, D2 := 21200, PIYTD := 8200000 } = 43610 := by decide
example : regular jan2027 { E := 2183000, Q := 0 }
    { province := .ON, P := 26, I := 410000, F := 20000, TC := 0, TCP := 0, D := 461160, D2 := 37600, PIYTD := 8610000 } = 49488 := by decide
example : regular jan2027 { E := 2183000, Q := 0 }
    { province := .ON, P := 26, I := 410000, F := 20000, TC := 0, TCP := 0, D := 461160, D2 := 42800, PIYTD := 9020000 } = 50476 := by decide

/-! ## 2027: a retroactive payment, method 2 (appendix 2) -/

example : lumpSum2 jan2027 { E := 2183000 }
    { pay := { province := .ON, P := 52, I := 150000, F := 10000, TC := 0, TCP := 0 }, B := 400000, F3 := 40000 } = 67649 := by decide

/-! ## Annual taxable income in appendix 2 -/

example : lump2Income jan2024 { E := 0 }
    { pay := { province := .ON, P := 52, I := 150000, F := 10000, TC := 0, TCP := 0 }, B := 400000, F3 := 40000 } = 7420977 := by decide
example : lump2Income jan2025 { E := 0 }
    { pay := { province := .ON, P := 52, I := 150000, F := 10000, TC := 0, TCP := 0 }, B := 400000, F3 := 40000 } = 7416973 := by decide
example : lump2Income jan2026 { E := 0 }
    { pay := { province := .ON, P := 52, I := 150000, F := 10000, TC := 0, TCP := 0 }, B := 400000, F3 := 40000 } = 7414009 := by decide
example : lump2Income jan2027 { E := 0 }
    { pay := { province := .ON, P := 52, I := 150000, F := 10000, TC := 0, TCP := 0 }, B := 400000, F3 := 40000 } = 7409485 := by decide

end TaxLean.QuebecTax
