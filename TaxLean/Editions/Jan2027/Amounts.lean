import TaxLean.Params

/-!
# January 2027 amounts

Source: CRA T4127, 124th edition, effective January 1, 2027, Chapter 8
(`spec/t4127-2027.txt`). `BPAF` amounts are from the formula in Chapter 2.
The British Columbia tax reduction amounts are from Chapter 4.
-/

namespace TaxLean

def jan2027 : Edition where
  effective := { year := 2027, month := 1, day := 1 }
  ceilingCredit := true
  fed := {
    brackets := {
      first := { threshold := 0, rate := 1400, k := 0 }
      rest := [
        { threshold := 6004400, rate := 2050, k := 390300 },
        { threshold := 12008800, rate := 2600, k := 1050800 },
        { threshold := 18615700, rate := 2900, k := 1609200 },
        { threshold := 26520300, rate := 3300, k := 2670100 }] }
    bpaMax := 1687900
    bpaMin := 1521400
    bpaStart := 18615700
    bpaEnd := 26520300
    cea := 154000 }
  cpp := {
    ympe := 7670000
    exemption := 350000
    rate := 575
    baseRate := 475
    maxTotal := 420900
    maxBase := 347700
    yampe := 8740000
    rate2 := 400
    max2 := 42800 }
  ei := { maxInsurable := 7080000, rate := 164, maxPremium := 116112 }
  on := {
    brackets := {
      first := { threshold := 0, rate := 505, k := 0 }
      rest := [
        { threshold := 5502300, rate := 915, k := 225600 },
        { threshold := 11004900, rate := 1116, k := 446800 },
        { threshold := 15000000, rate := 1216, k := 596800 },
        { threshold := 22000000, rate := 1316, k := 816800 }] }
    basicAmount := 1326100
    rule := .ontario 594000 760300 30600 }
  bc := {
    brackets := {
      first := { threshold := 0, rate := 560, k := 0 }
      rest := [
        { threshold := 5036300, rate := 770, k := 105800 },
        { threshold := 10072800, rate := 1050, k := 387800 },
        { threshold := 11564800, rate := 1229, k := 594800 },
        { threshold := 14043000, rate := 1470, k := 933200 },
        { threshold := 19040500, rate := 1680, k := 1333100 },
        { threshold := 26554500, rate := 2050, k := 2315600 }] }
    basicAmount := 1321600
    rule := .bc 69000 2557000 4495200 356 }

end TaxLean
