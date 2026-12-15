import TaxLean.Params

/-!
# January 2024 amounts

Source: constants that were not taken from the T4127 text itself. `Verified`
and the PDOC results for 2024 test them.
-/

namespace TaxLean

def jan2024 : Edition where
  effective := { year := 2024, month := 1, day := 1 }
  ceilingCredit := false
  fed := {
    brackets := {
      first := { threshold := 0, rate := 1500, k := 0 }
      rest := [
        { threshold := 5586700, rate := 2050, k := 307300 },
        { threshold := 11173300, rate := 2600, k := 921800 },
        { threshold := 17320500, rate := 2900, k := 1441400 },
        { threshold := 24675200, rate := 3300, k := 2428400 }] }
    bpaMax := 1570500
    bpaMin := 1415600
    bpaStart := 17320500
    bpaEnd := 24675200
    cea := 143300 }
  cpp := {
    ympe := 6850000
    exemption := 350000
    rate := 595
    baseRate := 495
    maxTotal := 386750
    maxBase := 321750
    yampe := 7320000
    rate2 := 400
    max2 := 18800 }
  ei := { maxInsurable := 6320000, rate := 166, maxPremium := 104912 }
  on := {
    brackets := {
      first := { threshold := 0, rate := 505, k := 0 }
      rest := [
        { threshold := 5144600, rate := 915, k := 210900 },
        { threshold := 10289400, rate := 1116, k := 417700 },
        { threshold := 15000000, rate := 1216, k := 567700 },
        { threshold := 22000000, rate := 1316, k := 787700 }] }
    basicAmount := 1239900
    rule := .ontario 555400 710800 28600 }
  bc := {
    brackets := {
      first := { threshold := 0, rate := 506, k := 0 }
      rest := [
        { threshold := 4793700, rate := 770, k := 126600 },
        { threshold := 9587500, rate := 1050, k := 395000 },
        { threshold := 11007600, rate := 1229, k := 592000 },
        { threshold := 13366400, rate := 1470, k := 914200 },
        { threshold := 18123200, rate := 1680, k := 1294800 },
        { threshold := 25275200, rate := 2050, k := 2229900 }] }
    basicAmount := 1258000
    rule := .bc 54700 2433800 3970300 356 }

end TaxLean
