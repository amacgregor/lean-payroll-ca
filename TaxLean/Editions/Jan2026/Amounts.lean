import TaxLean.Params

/-!
# January 2026 amounts

Source: CRA T4127, 124th edition, Chapter 8, Tables 8.22 to 8.28, which
repeat the 2026 amounts (`spec/t4127-2027.txt`).

Not in that text, so less certain:

* `bpaMax` is the default claim amount that CRA's calculator shows for 2026.
* `bpaMin` is the 2025 amount indexed by 2.0%. Not confirmed.
* British Columbia. The 124th edition shows a lowest rate of 5.60% for 2026,
  but CRA's calculator for a January 2026 pay date uses 5.06%: the rate
  changed during 2026, after this edition took effect. The rates here are the
  January ones. Each `KP` is worked out from them, and `Verified` checks that
  they agree. The reduction thresholds are inferred: `$25,570`, and the
  income where a `$575` reduction shrinking at 3.56% reaches zero. PDOC
  results for 2026 test all of these.
* The edition that took effect later in 2026 is not on file.
-/

namespace TaxLean

def jan2026 : Edition where
  effective := { year := 2026, month := 1, day := 1 }
  ceilingCredit := true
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
    rule := .ontario 581800 744600 30000 }
  bc := {
    brackets := {
      first := { threshold := 0, rate := 506, k := 0 }
      rest := [
        { threshold := 5036300, rate := 770, k := 133000 },
        { threshold := 10072800, rate := 1050, k := 415000 },
        { threshold := 11564800, rate := 1229, k := 622000 },
        { threshold := 14043000, rate := 1470, k := 960400 },
        { threshold := 19040500, rate := 1680, k := 1360300 },
        { threshold := 26554500, rate := 2050, k := 2342800 }] }
    basicAmount := 1321600
    rule := .bc 57500 2557000 4172200 356 }

end TaxLean
