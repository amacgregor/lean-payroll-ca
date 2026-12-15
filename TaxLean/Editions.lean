import TaxLean.Editions.Jan2024.Amounts
import TaxLean.Editions.Jan2026.Amounts
import TaxLean.Editions.Jul2026.Amounts
import TaxLean.Editions.Jan2027.Amounts

/-!
# The editions on file

`editionFor` picks the edition in force on a pay date: the latest one that
took effect on or before it.

2025 is not on file. It had a January and a July edition. 2024 has only its
January edition on file.
-/

namespace TaxLean

/-- Every edition on file, oldest first. -/
def editions : List Edition := [jan2024, jan2026, jul2026, jan2027]

/-- The edition in force on `d`, if one is on file. A date is only served by
an edition of the same year, so a year with no edition gives `none` and not
the amounts of an earlier year. -/
def editionFor (d : Date) : Option Edition :=
  (editions.filter fun e => e.effective.le d && e.effective.year == d.year).getLast?

example : (editionFor ⟨2027, 3, 14⟩).map (·.effective) = some ⟨2027, 1, 1⟩ := by decide
example : (editionFor ⟨2026, 6, 30⟩).map (·.effective) = some ⟨2026, 1, 1⟩ := by decide
example : (editionFor ⟨2026, 12, 31⟩).map (·.effective) = some ⟨2026, 7, 1⟩ := by decide
example : (editionFor ⟨2025, 6, 1⟩).map (·.effective) = none := by decide

end TaxLean
