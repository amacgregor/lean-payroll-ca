import TaxLean.Basic

/-!
# CPP and EI maximums, T4127 (2027)

T4127 publishes both the inputs (earnings ceilings, exemption, rates) and the
resulting annual maximums. These theorems check that each published maximum
is what the published inputs give.

Units: earnings in cents, rates in basis points, results in micro-dollars
(`cents * 10000`).
-/

namespace TaxLean.Payroll

/-- Base CPP: (YMPE 76,700 − exemption 3,500) × 4.75% = $3,477.00. -/
theorem cpp_base_max : (7670000 - 350000) * 475 = (347700 * 10000 : Int) := by
  decide

/-- First additional CPP: 73,200 × 1.00% = $732.00. -/
theorem cpp_first_additional_max :
    (7670000 - 350000) * 100 = (73200 * 10000 : Int) := by
  decide

/-- Base plus first additional is the published total of $4,209.00. -/
theorem cpp_total_max : 347700 + 73200 = (420900 : Int) := by
  decide

/-- CPP2: (YAMPE 87,400 − YMPE 76,700) × 4.00% = $428.00. -/
theorem cpp2_max : (8740000 - 7670000) * 400 = (42800 * 10000 : Int) := by
  decide

/-- EI: maximum insurable earnings 70,800 × 1.64% = $1,161.12. -/
theorem ei_max : 7080000 * 164 = (116112 * 10000 : Int) := by
  decide

end TaxLean.Payroll
