import TaxLean.Payroll
import TaxLean.Pier
import TaxLean.PayrollTax
import TaxLean.Clergy
import TaxLean.Pension
import TaxLean.Pspa
import TaxLean.Editions
import TaxLean.Editions.Transfer
import TaxLean.Editions.Quebec
import TaxLean.Editions.Employer
import TaxLean.Editions.QuebecTax
import TaxLean.Editions.Jan2024.Verified
import TaxLean.Editions.Jan2025.Verified
import TaxLean.Editions.Jul2025.Verified
import TaxLean.Editions.Jan2026.Verified
import TaxLean.Editions.Jul2026.Verified
import TaxLean.Editions.Jan2027.Verified
import TaxLean.Editions.Jan2027.Slow
import TaxLean.Editions.Jan2027.SlowWeekly
import TaxLean.Editions.Jan2027.SlowSemiMonthly
import TaxLean.Editions.Jan2027.SlowMonthly

/-!
# What we say Lean proves

Each theorem here is a claim that the README or `docs/readiness.json` makes, written out in Lean.
Its statement is the claim, and its proof is the theorem that proves it. If that theorem changes
so that it no longer proves the claim, this file stops building.

`scripts/readiness.py --check` makes every bullet of the README's Checks, and every proofs item
that is done, cite a theorem here. A claim about what the library returns is stated on
`calculate`. A claim that is proved only on the per-pay rules says so.
-/

namespace TaxLean.Claims

open Payroll

/-! ## Each pay -/

/-- For every request that `calculate` accepts, CPP or QPP, CPP2 or QPP2, EI and QPIP are never
negative and keep the year within the maximum. If the year-to-date amount is already past the
maximum, the pay adds nothing. EI leaves out an employee who moved to or from Quebec, which
`ei_after_move` covers. The year-to-date amounts are those of the request after
`dropExempt`, which sets them to zero for a plan the employee is exempt from. -/
theorem contributions_capped (e : Edition) (r : Request) (res : Result) (h : calculate e r = .ok res) :
    let q := r.dropExempt
    (0 ≤ res.C ∧ q.D + res.C ≤
      max q.D (Deduction.lessOther (q.plan e) (Deduction.prorate (q.plan e).cpp.maxTotal q.PM) q.DT)) ∧
    (0 ≤ res.C2 ∧ q.D2 + res.C2 ≤ max q.D2 (Deduction.prorate (q.plan e).cpp.max2 q.PM - q.D2T)) ∧
    (q.moved = false → 0 ≤ res.EI ∧ q.D1 + res.EI ≤ max q.D1 (q.plan e).ei.maxPremium) ∧
    (0 ≤ res.QPIP ∧ q.QPIPYTD + res.QPIP ≤ max q.QPIPYTD (q.edition e).quebec.qpipMaxPremium) := by
  obtain ⟨_, rfl⟩ := calculate_eq e r res h
  exact ⟨C_cap e _, C2_cap e _, fun hm => EI_cap e _ hm, QPIP_cap e _⟩

/-- Over a year of pays of any kind, each counting the ones before it, CPP or QPP, CPP2 or QPP2,
EI and QPIP never pass a maximum that is the same for every pay. EI leaves out an employee who
moved to or from Quebec. -/
theorem contributions_capped_year (e : Edition) (rs : List Request) (M d : Int) (hd : d ≤ M) :
    ((∀ r ∈ rs, Deduction.lessOther (r.plan e) (Deduction.prorate (r.plan e).cpp.maxTotal r.PM) r.DT = M) →
      yearTo (fun r d => (compute e { r with D := d }).C) d rs ≤ M) ∧
    ((∀ r ∈ rs, Deduction.prorate (r.plan e).cpp.max2 r.PM - r.D2T = M) →
      yearTo (fun r d => (compute e { r with D2 := d }).C2) d rs ≤ M) ∧
    ((∀ r ∈ rs, r.moved = false) → (∀ r ∈ rs, (r.plan e).ei.maxPremium = M) →
      yearTo (fun r d => (compute e { r with D1 := d }).EI) d rs ≤ M) ∧
    ((∀ r ∈ rs, (r.edition e).quebec.qpipMaxPremium = M) →
      yearTo (fun r d => (compute e { r with QPIPYTD := d }).QPIP) d rs ≤ M) :=
  ⟨fun h => C_year e rs M h d hd, fun h => C2_year e rs M h d hd,
    fun hm h => EI_year e rs M hm h d hd, fun h => QPIP_year e rs M h d hd⟩

/-- For every request that `calculate` accepts, income tax is never negative: the total on the
pay and on a lump sum, and the federal and provincial parts of each. -/
theorem income_tax_nonneg (e : Edition) (r : Request) (res : Result) (h : calculate e r = .ok res) :
    (∀ t, res.tax = some t → 0 ≤ t) ∧ (∀ t, res.bonusTax = some t → 0 ≤ t) ∧
      (∀ t, res.fedTax = some t → 0 ≤ t) ∧ (∀ t, res.provTax = some t → 0 ≤ t) ∧
      (∀ t, res.fedBonus = some t → 0 ≤ t) ∧ (∀ t, res.provBonus = some t → 0 ≤ t) :=
  calculate_tax_nonneg e r res h

/-- EI for an employee who moved to or from Quebec: over any pays, the premiums are never more
than the rate on what was left of the ceiling at the move, plus a cent of rounding a pay. In
every edition the ceiling gives the yearly maximum. -/
theorem ei_after_move (e : Edition) (pays : List Int) (iytd : Int) (hr : 0 ≤ e.ei.rate)
    (hp : ∀ p ∈ pays, 0 ≤ p) :
    (0 ≤ Transfer.eiYearMoved e iytd pays ∧
      10000 * Transfer.eiYearMoved e iytd pays ≤
        e.ei.rate * max 0 (e.ei.maxInsurable - iytd) + 10000 * pays.length) ∧
    (∀ f ∈ editions,
      roundDiv (f.ei.rate * f.ei.maxInsurable) 10000 = f.ei.maxPremium ∧
        roundDiv (f.forQuebec.ei.rate * f.forQuebec.ei.maxInsurable) 10000 = f.quebec.eiMaxPremium) :=
  ⟨Transfer.ei_year_moved e pays iytd hr hp, Transfer.ei_ceiling⟩

/-- Take-home pay on the per-pay rules is never negative, for January 2027, every province and
territory outside Quebec, and weekly, biweekly, semi-monthly and monthly pay. It is for an
employee with the basic claim amounts and nothing year-to-date, at every gross amount. In the
Northwest Territories and Nunavut it is after the 2% payroll tax. It is proved on
`Deduction.netPay`, not on `calculate`. -/
theorem takehome_nonneg :
    Deduction.NetPayNonneg jan2027 .AB 52 ∧
    Deduction.NetPayNonneg jan2027 .AB 26 ∧
    Deduction.NetPayNonneg jan2027 .AB 24 ∧
    Deduction.NetPayNonneg jan2027 .AB 12 ∧
    Deduction.NetPayNonneg jan2027 .BC 52 ∧
    Deduction.NetPayNonneg jan2027 .BC 26 ∧
    Deduction.NetPayNonneg jan2027 .BC 24 ∧
    Deduction.NetPayNonneg jan2027 .BC 12 ∧
    Deduction.NetPayNonneg jan2027 .MB 52 ∧
    Deduction.NetPayNonneg jan2027 .MB 26 ∧
    Deduction.NetPayNonneg jan2027 .MB 24 ∧
    Deduction.NetPayNonneg jan2027 .MB 12 ∧
    Deduction.NetPayNonneg jan2027 .NB 52 ∧
    Deduction.NetPayNonneg jan2027 .NB 26 ∧
    Deduction.NetPayNonneg jan2027 .NB 24 ∧
    Deduction.NetPayNonneg jan2027 .NB 12 ∧
    Deduction.NetPayNonneg jan2027 .NL 52 ∧
    Deduction.NetPayNonneg jan2027 .NL 26 ∧
    Deduction.NetPayNonneg jan2027 .NL 24 ∧
    Deduction.NetPayNonneg jan2027 .NL 12 ∧
    Deduction.NetPayNonneg jan2027 .NS 52 ∧
    Deduction.NetPayNonneg jan2027 .NS 26 ∧
    Deduction.NetPayNonneg jan2027 .NS 24 ∧
    Deduction.NetPayNonneg jan2027 .NS 12 ∧
    Deduction.NetPayNonneg jan2027 .ON 52 ∧
    Deduction.NetPayNonneg jan2027 .ON 26 ∧
    Deduction.NetPayNonneg jan2027 .ON 24 ∧
    Deduction.NetPayNonneg jan2027 .ON 12 ∧
    Deduction.NetPayNonneg jan2027 .PE 52 ∧
    Deduction.NetPayNonneg jan2027 .PE 26 ∧
    Deduction.NetPayNonneg jan2027 .PE 24 ∧
    Deduction.NetPayNonneg jan2027 .PE 12 ∧
    Deduction.NetPayNonneg jan2027 .SK 52 ∧
    Deduction.NetPayNonneg jan2027 .SK 26 ∧
    Deduction.NetPayNonneg jan2027 .SK 24 ∧
    Deduction.NetPayNonneg jan2027 .SK 12 ∧
    Deduction.NetPayNonneg jan2027 .YT 52 ∧
    Deduction.NetPayNonneg jan2027 .YT 26 ∧
    Deduction.NetPayNonneg jan2027 .YT 24 ∧
    Deduction.NetPayNonneg jan2027 .YT 12 ∧
    Deduction.NetPayNonnegTerritorial jan2027 .NT 52 ∧
    Deduction.NetPayNonnegTerritorial jan2027 .NT 26 ∧
    Deduction.NetPayNonnegTerritorial jan2027 .NT 24 ∧
    Deduction.NetPayNonnegTerritorial jan2027 .NT 12 ∧
    Deduction.NetPayNonnegTerritorial jan2027 .NU 52 ∧
    Deduction.NetPayNonnegTerritorial jan2027 .NU 26 ∧
    Deduction.NetPayNonnegTerritorial jan2027 .NU 24 ∧
    Deduction.NetPayNonnegTerritorial jan2027 .NU 12 :=
  ⟨Jan2027.netPay_nonneg_weekly_ab,
    Jan2027.netPay_nonneg_biweekly_ab,
    Jan2027.netPay_nonneg_semimonthly_ab,
    Jan2027.netPay_nonneg_monthly_ab,
    Jan2027.netPay_nonneg_weekly_bc,
    Jan2027.netPay_nonneg_biweekly_bc,
    Jan2027.netPay_nonneg_semimonthly_bc,
    Jan2027.netPay_nonneg_monthly_bc,
    Jan2027.netPay_nonneg_weekly_mb,
    Jan2027.netPay_nonneg_biweekly_mb,
    Jan2027.netPay_nonneg_semimonthly_mb,
    Jan2027.netPay_nonneg_monthly_mb,
    Jan2027.netPay_nonneg_weekly_nb,
    Jan2027.netPay_nonneg_biweekly_nb,
    Jan2027.netPay_nonneg_semimonthly_nb,
    Jan2027.netPay_nonneg_monthly_nb,
    Jan2027.netPay_nonneg_weekly_nl,
    Jan2027.netPay_nonneg_biweekly_nl,
    Jan2027.netPay_nonneg_semimonthly_nl,
    Jan2027.netPay_nonneg_monthly_nl,
    Jan2027.netPay_nonneg_weekly_ns,
    Jan2027.netPay_nonneg_biweekly_ns,
    Jan2027.netPay_nonneg_semimonthly_ns,
    Jan2027.netPay_nonneg_monthly_ns,
    Jan2027.netPay_nonneg_weekly_on,
    Jan2027.netPay_nonneg_biweekly_on,
    Jan2027.netPay_nonneg_semimonthly_on,
    Jan2027.netPay_nonneg_monthly_on,
    Jan2027.netPay_nonneg_weekly_pe,
    Jan2027.netPay_nonneg_biweekly_pe,
    Jan2027.netPay_nonneg_semimonthly_pe,
    Jan2027.netPay_nonneg_monthly_pe,
    Jan2027.netPay_nonneg_weekly_sk,
    Jan2027.netPay_nonneg_biweekly_sk,
    Jan2027.netPay_nonneg_semimonthly_sk,
    Jan2027.netPay_nonneg_monthly_sk,
    Jan2027.netPay_nonneg_weekly_yt,
    Jan2027.netPay_nonneg_biweekly_yt,
    Jan2027.netPay_nonneg_semimonthly_yt,
    Jan2027.netPay_nonneg_monthly_yt,
    Jan2027.netPay_nonneg_weekly_nt,
    Jan2027.netPay_nonneg_biweekly_nt,
    Jan2027.netPay_nonneg_semimonthly_nt,
    Jan2027.netPay_nonneg_monthly_nt,
    Jan2027.netPay_nonneg_weekly_nu,
    Jan2027.netPay_nonneg_biweekly_nu,
    Jan2027.netPay_nonneg_semimonthly_nu,
    Jan2027.netPay_nonneg_monthly_nu⟩

/-! ## Every edition -/

/-- Every edition in `editions` has its amounts proved consistent: T4127's tables
(`Verified`), Quebec's table (`QuebecTax.TableVerified`), Quebec's maximums, QPIP premium and
abatement (`Quebec.Verified`), and the employer amounts (`Employer.Verified`). A new edition in
`editions` stops this file building until it has all four, and a line here. -/
theorem editions_verified : ∀ e ∈ editions,
    Verified e ∧ QuebecTax.TableVerified e.quebec.brackets ∧ Quebec.Verified e ∧ Employer.Verified e := by
  intro e he
  simp only [editions, List.mem_cons, List.not_mem_nil, or_false] at he
  rcases he with rfl | rfl | rfl | rfl | rfl | rfl
  · exact ⟨Jan2024.verified, QuebecTax.table_jan2024, Quebec.verified_jan2024, Employer.verified_jan2024⟩
  · exact ⟨Jan2025.verified, QuebecTax.table_jan2025, Quebec.verified_jan2025, Employer.verified_jan2025⟩
  · exact ⟨Jul2025.verified, QuebecTax.table_jul2025, Quebec.verified_jul2025, Employer.verified_jul2025⟩
  · exact ⟨Jan2026.verified, QuebecTax.table_jan2026, Quebec.verified_jan2026, Employer.verified_jan2026⟩
  · exact ⟨Jul2026.verified, QuebecTax.table_jul2026, Quebec.verified_jul2026, Employer.verified_jul2026⟩
  · exact ⟨Jan2027.verified, QuebecTax.table_jan2027, Quebec.verified_jan2027, Employer.verified_jan2027⟩

/-! ## The tax tables -/

/-- In every edition, the tax that the code works out with the shortcut formula `R × A − K` is
within 50 and a half cents of the tax from the brackets, federal and in every province. Quebec's
is never more than half a cent below it, and less than a dollar and half a cent above. The half
cent is the code rounding `R × A` to the cent. -/
theorem shortcut_close : ∀ e ∈ editions, ∀ a : Int,
    (e.fed.brackets.statutory a - 505000 ≤ 10000 * e.fed.brackets.rateTax a ∧
      10000 * e.fed.brackets.rateTax a ≤ e.fed.brackets.statutory a + 505000) ∧
    (∀ p, (e.prov p).brackets.statutory a - 505000 ≤ 10000 * (e.prov p).brackets.rateTax a ∧
      10000 * (e.prov p).brackets.rateTax a ≤ (e.prov p).brackets.statutory a + 505000) ∧
    (e.quebec.brackets.statutory a - 5000 ≤ 10000 * e.quebec.brackets.rateTax a ∧
      10000 * e.quebec.brackets.rateTax a < e.quebec.brackets.statutory a + 1005000) := by
  intro e he a
  obtain ⟨hv, hq, -, -⟩ := editions_verified e he
  refine ⟨Table.rateTax_close _ hv.fedClose a, fun p => Table.rateTax_close _ (hv.provClose p) a, ?_⟩
  have := hq.close a
  have := Table.rateTax_near e.quebec.brackets a
  omega

/-- In every edition, income exactly at a threshold is in the higher bracket of T4127's tables,
federal and in every province, and in the lower bracket of Quebec's. `x` is each of Quebec's brackets
with the next one. Federal tax for an employee in Quebec uses the federal table. -/
theorem threshold_brackets : ∀ e ∈ editions,
    (∀ b ∈ e.fed.brackets.rest, e.fed.brackets.rateTax b.threshold = b.tax b.threshold) ∧
    (∀ p, ∀ b ∈ (e.prov p).brackets.rest,
      (e.prov p).brackets.rateTax b.threshold = b.tax b.threshold) ∧
    (∀ x ∈ (e.quebec.brackets.first :: e.quebec.brackets.rest).zip e.quebec.brackets.rest,
      e.quebec.brackets.rateTax x.2.threshold = x.1.tax x.2.threshold) := by
  intro e he
  have hb : ∀ e ∈ editions, e.fed.brackets.boundary = .startsBracket ∧
      e.quebec.brackets.boundary = .endsBracket := by decide
  have hp : ∀ e ∈ editions, ∀ p, (e.prov p).brackets.boundary = .startsBracket := by
    intro e he p
    revert e
    cases p <;> decide
  obtain ⟨hv, hq, -, -⟩ := editions_verified e he
  exact ⟨Table.rateTax_at_start _ (hb e he).1 hv.fedRising,
    fun p => Table.rateTax_at_start _ (hp e he p) (hv.provRising p),
    Table.rateTax_at_end _ (hb e he).2 hq.rising⟩

/-! ## The year-end review -/

/-- If CPP, CPP2 and EI were right on every pay, the year-end review finds each short by at most
half a cent a pay and half a cent more. This is for every edition. The pays are the pensionable
and insurable amounts of each pay, so the adjustments are zero. CPP needs no more pays than the
year's pay periods and no QPP in the year, and CPP2 no QPP2. EI is for an employee who didn't
move to or from Quebec. It is proved on the per-pay rules for regular pay. -/
theorem year_end_short (e : Edition) (he : e ∈ editions) (x : Deduction.Input) (pays : List Int) :
    (x.adjPI = 0 → x.DT = 0 → 0 ≤ Deduction.prorate e.cpp.maxTotal x.PM → 0 < x.P →
      (pays.length : Int) ≤ x.P →
      2 * Pier.cpp e x.PM (Pier.exemption e x.P pays.length) pays.sum ≤
        2 * Deduction.cppYear e x 0 pays + pays.length + 1) ∧
    (x.adjGross = 0 → x.D2T = 0 → 0 ≤ Deduction.prorate e.cpp.max2 x.PM →
      0 ≤ Deduction.prorate e.cpp.ympe x.PM →
      2 * Pier.cpp2 e x.PM pays.sum ≤ 2 * Pier.cpp2Year e x 0 0 pays + pays.length + 1) ∧
    (x.adjIE = 0 → x.moved = false →
      2 * Pier.ei e pays.sum ≤ 2 * Deduction.eiYear e x 0 pays + pays.length + 1) := by
  obtain ⟨hq, hqe, hr, hE, _, hm, hr2⟩ := Pier.conditions e he
  exact ⟨fun ha ht hmax hP hn => Pier.cpp_short e x hq ha ht hr hmax pays hP hE hn,
    fun hg ht hmax hY => Pier.cpp2_short e x hg ht hr2 hmax hY pays,
    fun ha hv => Pier.ei_short e x hqe ha hv hm pays⟩

/-! ## Employer amounts -/

open PayrollTax in
/-- In British Columbia and Manitoba, in every year, for one employer alone over a full year,
the tax does not jump where the band ends, a larger payroll never has a smaller tax, and the tax
is never more than the ordinary rate on the whole payroll. The same holds for Newfoundland and
Labrador with the whole exemption. Ontario's tax rises by $19,500 when payroll passes
$5 million. -/
theorem payroll_tax_shape :
    (∀ y ∈ years, ∀ x ∈ [y.2.bc, y.2.bcCharity, y.2.mb],
      x.notchRate * (x.top - x.exemption) = x.rate * x.top) ∧
    (∀ y ∈ years, ∀ x ∈ [y.2.bc, y.2.bcCharity, y.2.mb], ∀ a b : Int, a ≤ b →
      (x.alone a).tax ≤ (x.alone b).tax) ∧
    (∀ y ∈ years, ∀ x ∈ [y.2.bc, y.2.bcCharity, y.2.mb], ∀ p : Int, 0 ≤ p →
      0 ≤ (x.alone p).tax ∧ (x.alone p).tax ≤ roundDiv (x.rate * p) 100000) ∧
    (∀ a b : Int, a ≤ b →
      (amounts2026.nl.calc 200000000 a).tax ≤ (amounts2026.nl.calc 200000000 b).tax) ∧
    ((amounts2026.on.alone 500000000).tax = 7800000 ∧ (amounts2026.on.alone 500000001).tax = 9750000) :=
  ⟨no_jump, notch_mono, notch_le, nl_mono, ontario_jump⟩

open Territorial in
/-- The payroll tax of the Northwest Territories and Nunavut: the share of a year's pay worked
there is never more than the pay, its tax never more than the tax on all of it, a year spent
inside pays on all of it, and the yearly tax is within half a cent a pay of 2%. -/
theorem territorial_tax :
    (∀ y : Year, 0 ≤ y.remuneration → 0 ≤ y.days → y.days ≤ y.employed → 0 < y.employed →
      (0 ≤ share y ∧ share y ≤ y.remuneration) ∧ (0 ≤ (year y).tax ∧ (year y).tax ≤ tax y.remuneration)) ∧
    (∀ y : Year, y.outside = false → year y = { share := y.remuneration, tax := tax y.remuneration }) ∧
    (∀ pays : List Int, -(50 * (pays.length : Int)) ≤ 100 * (pays.map tax).sum - 2 * pays.sum ∧
      100 * (pays.map tax).sum - 2 * pays.sum ≤ 50 * pays.length) :=
  ⟨fun y hr hd hde he => ⟨share_le y hr hd hde he, year_tax_le y hr hd hde he⟩, year_inside, year_close⟩

/-- Workers' compensation: over any pays that are not negative, from a year-to-date amount
within the maximum, the assessable earnings are the lesser of the maximum and the total. -/
theorem wcb_assessable (max' : Int) (pays : List Int) (ytd : Int) (h : ytd ≤ max')
    (hp : ∀ p ∈ pays, 0 ≤ p) : WorkersComp.year max' ytd pays = min max' (ytd + pays.sum) :=
  WorkersComp.year_eq max' pays ytd h hp

/-! ## Special payments -/

/-- The clergy residence deduction is within its limits; the shares of a pension adjustment add
up to it; both PSPA methods agree when nothing was earned elsewhere or transferred; and after the
transfer, an individual plan's PSPA is at most what CRA can certify, or zero when that is
negative. -/
theorem special_payments :
    (∀ y : Clergy.Year, 0 ≤ y.income → 0 ≤ y.months → 0 ≤ y.provided →
      let o := Clergy.calculate y
      0 ≤ o.deduction ∧ o.deduction ≤ y.income ∧ o.deduction ≤ y.provided + o.line8 ∧ 0 ≤ o.taxable) ∧
    (∀ (dollars : Int) (ws : List Int), 0 < ws.sum →
      (Pension.shares (100 * dollars) ws.sum 0 ws).sum = 100 * dollars) ∧
    (∀ after before : Int, Pspa.modified after before 0 0 0 = Pspa.basic after before 0 0) ∧
    (∀ (increase : Int) (x : Pspa.Individual) (r : Pspa.Room),
      (Pspa.individual increase x r).2 ≤ max 0 r.most) :=
  ⟨Clergy.deduction_range, Pension.shares_total, Pspa.modified_basic, Pspa.individual_certified⟩

end TaxLean.Claims
