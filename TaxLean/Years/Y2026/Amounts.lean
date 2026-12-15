import TaxLean.Params

/-!
# 2026 amounts

Source: CRA T4127, 124th edition, Chapter 8, Tables 8.22 to 8.28, which
repeat the 2026 amounts (`spec/t4127-2027.txt`).

`bpaMax` and `bpaMin` are not in that text. `bpaMax` is the default claim
amount that CRA's calculator shows for 2026. `bpaMin` is the 2025 amount
indexed by 2.0% and is not confirmed against a CRA source.
-/

namespace TaxLean

def y2026 : Year where
  fed := {
    brackets := {
      first := { threshold := 0, rate := 1400, k := 0 }
      rest := [
        { threshold := 5852300, rate := 2050, k := 380400 },
        { threshold := 11704500, rate := 2600, k := 1024100 },
        { threshold := 18144000, rate := 2900, k := 1568500 },
        { threshold := 25848200, rate := 3300, k := 2602400 }] }
    bpaMax := 1645200
    bpaMin := 1482900
    bpaStart := 18144000
    bpaEnd := 25848200
    cea := 150100 }
  cpp := {
    ympe := 7460000
    exemption := 350000
    rate := 595
    baseRate := 495
    maxTotal := 423045
    maxBase := 351945
    yampe := 8500000
    rate2 := 400
    max2 := 41600 }
  ei := { maxInsurable := 6890000, rate := 163, maxPremium := 112307 }
  on := {
    brackets := {
      first := { threshold := 0, rate := 505, k := 0 }
      rest := [
        { threshold := 5389100, rate := 915, k := 221000 },
        { threshold := 10778500, rate := 1116, k := 437600 },
        { threshold := 15000000, rate := 1216, k := 587600 },
        { threshold := 22000000, rate := 1316, k := 807600 }] }
    basicAmount := 1298900
    surtax1 := 581800
    surtax2 := 744600
    reductionBase := 30000 }

end TaxLean
