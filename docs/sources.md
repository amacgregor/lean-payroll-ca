# Sources

The guides belong to CRA and Revenu Québec and aren't in this repository. Git ignores `spec/`, so you can keep copies
there. `printed/` has the amounts that we read in T4127 and TP-1015.F, with the table, row and column of each one and the
checksum of the document.

## T4127, Payroll Deductions Formulas (CRA)

These are web pages, and CRA edits them. It revised the 122nd edition in May 2026, for example. The checksums are
of the text that `scripts/fetch_text.mjs` saves, so a change of layout also changes them.

| Edition | In force from | Revision |
|---|---|---|
| [119th](https://www.canada.ca/en/revenue-agency/services/forms-publications/payroll/payroll-deductions-t4127-payroll-deductions-formulas/t4127-jan-119th-edition-effective-january-1-2024/t4127-jan-payroll-deductions-formulas-computer-programs.html) | January 1, 2024 | 23/11 |
| [120th](https://www.canada.ca/en/revenue-agency/services/forms-publications/payroll/payroll-deductions-t4127-payroll-deductions-formulas/t4127-jan-120th-edition-effective-january-1-2025/t4127-jan-payroll-deductions-formulas-computer-programs.html) | January 1, 2025 | 24/11 |
| [121st](https://www.canada.ca/en/revenue-agency/services/forms-publications/payroll/payroll-deductions-t4127-payroll-deductions-formulas/t4127-jul-121st-edition-effective-july-1-2025/t4127-jul-payroll-deductions-formulas.html) | July 1, 2025 | 25/05 |
| [122nd](https://www.canada.ca/en/revenue-agency/services/forms-publications/payroll/payroll-deductions-t4127-payroll-deductions-formulas/t4127-jan-122nd-edition-effective-january-1-2026/t4127-jan-payroll-deductions-formulas-computer-programs.html) | January 1, 2026 | 26/05 |
| [123rd](https://www.canada.ca/en/revenue-agency/services/forms-publications/payroll/payroll-deductions-t4127-payroll-deductions-formulas/t4127-jul-123rd-edition-effective-july-1-2026/t4127-jul-payroll-deductions-formulas.html) | July 1, 2026 | 26/06 |
| [124th](https://www.canada.ca/en/revenue-agency/services/forms-publications/payroll/t4127-payroll-deductions-formulas/t4127-jan/t4127-jan-payroll-deductions-formulas-computer-programs.html) | January 1, 2027 | 26/11 |

The link for the 124th edition is CRA's page for the current January edition, so the next one will replace it.

On December 29, 2026 the page for the 124th edition had another checksum. CRA had taken the box "Give feedback about
this page" off the end of the page. The rest of the text was the same, and `parse_sources.py` read the same amounts in
it.

```text
44ba2c774eb946708c54b0c3ccbe863de5a26fda82ca00c19711fd14e2256705  t4127-2024-01.txt
4d934e4ff15c9cbf33a9b27499ea3c3707fc3bc72ddf059018f19fbeda57eb63  t4127-2025-01.txt
ff482afbbc7c58dbb162d70444ec4f4938681e223a621985bf9fcfb21d193dc4  t4127-2025-07.txt
d3521e2282c0581fc49679f40e03e0f8aa0a396b9438cf79929dfcde2e3286a6  t4127-2026-01.txt
dae14b735b0dda813d6add6c1ce065b5b37b3b874e41ee8f4e0823cedfd1966e  t4127-2026-07.txt
9cc36aa708a10af03a611601e7b91f1b83231e6646c0910f7ddee87adb87459d  t4127-2027.txt
```

### Income exactly at a threshold

Table 8.1 doesn't say which bracket has the income that is exactly at a threshold. The section "What's new" before
chapter 1 does, for the tables that an edition changes: "for income under" the first threshold, "for income from" one threshold "to" the next, and "for
income of" the last threshold "and over". So the first and last thresholds are in the higher bracket.

| Edition | Tables with these lines | Last line |
|---|---|---|
| 119th, January 2024 | Prince Edward Island | "for income $140,000 and over, the tax rate is 18.75%" |
| 120th, January 2025 | Prince Edward Island | "for income of $140,000 and over, the tax rate is 19.00%" |
| 121st, July 2025 | Federal, Alberta, Manitoba | "for income of $253,414 and over, the tax rate is 33%" |
| 122nd, January 2026 | Federal, Manitoba | "for income of $258,482 and over, the tax rate is 33%" |
| 123rd, July 2026 | British Columbia, Prince Edward Island | "For income of $265,545 and over, the tax rate is 20.50%" |
| 124th, January 2027 | None | |

The rest is inferred, not quoted:

* **The thresholds between the first and the last.** The lines on both sides of one name it, such as "from $117,045 to
  $181,440" and "from $181,440 to $258,482". The higher bracket agrees with the first and last lines.
* **The other tables, and all of the 124th edition.** No edition says anything else, so they follow the same rule.

TP-1015.F says the opposite for Quebec's table, in all four versions: "More than" one amount and "Not more than" the
next. Income at a threshold is in the lower bracket.

We don't know what PDOC does. The only recorded result at a threshold is Ontario's $150,000 in January 2027, where both
brackets give the same tax.

## TP-1015.F-V, Formulas to Calculate Source Deductions and Contributions (Revenu Québec)

Revenu Québec's site refuses automated downloads. Save the PDF files by hand from the
[current](https://www.revenuquebec.ca/en/online-services/forms-and-publications/current-details/tp-1015-f-v/) and
[previous](https://www.revenuquebec.ca/en/online-services/forms-and-publications/previous-details/tp-1015-f-v/)
versions.

```text
c8c88adad769ee9811967536e2e28e3edc52f5b4338f78e95c4b278116a5775b  tp-1015.f-2024-01.pdf
107bedae94b77086642fb4bd658b02b15851a2449756441ebe97b01d41cce151  tp-1015.f-2025-01.pdf
bb013c8d2c4f3f27d5e2f031699e835ad7819bcea65365ebda19f406f4442853  tp-1015.f-2026-01.pdf
8f60a0236bcc9c7dce356537177a2101aaa25df76636b86bb25b7f9708d85a1f  tp-1015.f-2027-01.pdf
```

## Payroll taxes of the provinces and territories

We read these on December 17, 2026.

| Place | Act | Guide |
|---|---|---|
| Ontario | [Employer Health Tax Act](https://www.ontario.ca/laws/statute/90e11), s. 2 and 2.1 | [Employer Health Tax](https://www.ontario.ca/document/employer-health-tax-eht) |
| British Columbia | [Employer Health Tax Act](https://www.bclaws.gov.bc.ca/civix/document/id/complete/statreg/18042), s. 8 to 30 | [Overview](https://www2.gov.bc.ca/gov/content/taxes/employer-health-tax/employer-health-tax-overview) and [calculator](https://forms.gov.bc.ca/taxes/employer-health-tax-calculator) |
| Manitoba | [Health and Post Secondary Education Tax Levy Act](https://web2.gov.mb.ca/laws/statutes/ccsm/h024.php), s. 2 and 3 | [Levy](https://gov.mb.ca/finance/taxation/taxes/payroll.html), and budget bulletins for [2024](https://gov.mb.ca/budget2023/tax-measures.html) and [2026](https://www.gov.mb.ca/finance/taxation/pubs/bulletins/2025budget.pdf) |
| Newfoundland and Labrador | [Revenue Administration Act](http://www.assembly.nl.ca/Legislation/sr/statutes/r15-01.htm), s. 2 and 73 | [Payroll tax](https://www.gov.nl.ca/fin/tax-programs-incentives/business/education/) |
| Nunavut | [Payroll Tax Act](https://www.nunavutlegislation.ca/en/consolidated-law/payroll-tax-act-consolidation), s. 3, consolidated to June 13, 2016 | |
| Northwest Territories | [Payroll Tax Act](https://gnwt.ca/resources/payroll-tax-act), s. 1 and 3, and [Regulations](https://gnwt.ca/node/138925?justice=en), s. 2 to 7 | [Payroll tax](https://www.fin.gov.nt.ca/en/services/payroll-tax/payroll-tax-employees) |

Ontario's laws site and Nunavut's government site refuse automated downloads. A person saved Ontario's Act as consolidated
from November 27, 2025 (last amendment 2025, c. 15, Sched. 9), and we read section 2.1 in that copy. For associated employers
that were not all there for the whole year we follow its subsections (4.0.1) to (8.1), and sections 17 and 18 of British
Columbia's Act.

Manitoba's examples in `TaxLean/PayrollTax.lean` are from bulletins
[HE 001](https://www.gov.mb.ca/finance/taxation/pubs/bulletins/001he.pdf) and
[HE 003](https://www.gov.mb.ca/finance/taxation/pubs/bulletins/003he.pdf), revised in January 2026. On December 18, 2026 we
found no worked example from Newfoundland and Labrador, the Northwest Territories or Nunavut.

Nunavut's site lists five amendments since the consolidation of 2016, and we read all five: S.Nu. 2020, c. 15, s. 121,
142(3) and 147(1), S.Nu. 2023, c. 17, s. 2, S.Nu. 2024, c. 6, s. 7, S.Nu. 2025, c. 14, s. 18 and S.Nu. 2025, c. 15, s. 38.
None changes the rate, the $5,000 or the share of days. The share of days and the $5,000 are from section 3(2) to (2.21) of
each territory's Act and section 2 of each one's Payroll Tax Regulations. For the Northwest Territories we read the Act and
the Regulations (R-049-93, as amended to R-093-2024) in copies that a person saved on December 18, 2026, because the site
does not answer automated downloads. Nunavut's
[guide for employers](https://www.gov.nu.ca/sites/default/files/documents/2021-10/payroll_guide_-_guide_to_payroll_tax_withholding_and_reporting_-_web_december_2011.pdf)
says the same.

## Workers' compensation

The maximums are from the table of the
[Association of Workers' Compensation Boards of Canada](https://awcbc.org/data-and-statistics/assessments-and-premiums/maximum-assessable-insurable-earnings),
read on December 17, 2026. We checked it against [Ontario](https://www.wsib.ca/en/2027premiumrates),
[Yukon](https://www.wcb.yk.ca/web-0021/web-0022/web-0029/web-0030) and the
[Northwest Territories and Nunavut](https://www.wscc.nt.ca/employer-services/employer-rates). Quebec's are the same as
the QPIP maximum in TP-1015.F.

On December 18, 2026 we checked the other boards' own pages. All the amounts are the same as the table's:

| Board | Years | Page |
|---|---|---|
| Alberta | 2024 to 2027 | [Wage replacement](https://www.wcb.ab.ca/claims/benefits-during-your-claim/wage-replacement.html), and [WCB-529](https://www.wcb.ab.ca/assets/pdfs/employers/EFS_Reporting_Payroll_(Assessable_Earnings).pdf) for 2026 and 2027 |
| British Columbia | 2024 to 2027 | [Maximum wage rates](https://www.worksafebc.com/en/law-policy/claims-rehabilitation/compensation-related-maximum-wage-rates) |
| Manitoba | 2024 to 2027 | [Adjustment in compensation tables](https://www.wcb.mb.ca/legislation-and-policies/adjustment-in-compensation-tables/), table 2, and the [assessable payroll fact sheet](https://www.wcb.mb.ca/assessable-payroll-fact-sheet/) for 2025 and 2026 |
| New Brunswick | 2024 to 2027 | [2027 Premium Rate Guide](https://www.worksafenb.ca/media/64289/premium-rate-guide-2027.pdf), page 6 |
| Newfoundland and Labrador | 2024 to 2026 | [News for Employers, 2023](https://workplacenl.ca/site/uploads/2023/11/2023-News-for-Employers.pdf) and the [2026 bulletin](https://workplacenl.ca/site/uploads/2025/10/AAR2026-bulletin.pdf) |
| Nova Scotia | 2024 to 2027 | [Maximum assessable earnings](https://www.wcb.ns.ca/employers/workplace-injury-insurance/rates-and-premiums/maximum-assessable) |
| Prince Edward Island | 2025 to 2027 | [2027 rates](https://www.wcb.pe.ca/news/wcb-pei-announces-2027-rates-and-surplus-distribution) and [annual registration renewal](https://www.wcb.pe.ca/annual-registration-renewal) |
| Saskatchewan | 2024 to 2027 | [Maximum assessable earnings](https://www.wcbsask.com/maximum-assessable-earnings), and policy [POL 22/2026](https://www.wcbsask.com/policy-and-procedure/maximum-assessable-wage-rate-pol-222026) for 2027, which the table does not have |

A person read two amounts on December 18, 2026, on pages that refuse automated downloads: Newfoundland and Labrador's
$82,800 for 2027, on WorkplaceNL's [annual assessment](https://workplacenl.ca/employers/manage-my-account/annual-assessment/)
page, and Prince Edward Island's $78,400 for 2024, in the board's
[announcement of November 12, 2024](https://www.wcb.pe.ca/Information/NewsItem/1103).

The examples in `TaxLean/Rules/WorkersComp.lean` are from Manitoba's fact sheet, Saskatchewan's page, WCB-529, British Columbia's
[guide to form 1810](https://www.worksafebc.com/~/media/895CF5BB2F4045D2AD9C57279846CCD1.ashx) for 2025, Nova Scotia's page on
[rates and premiums](https://www.wcb.ns.ca/employers/workplace-injury-insurance/rates-premiums) and Alberta's
[help page](https://sam.wcb.ab.ca/accountregistration/helpfiles/information.htm).

The rule that the maximum isn't reduced for part of a year is from
[British Columbia](https://worksafebc.com/en/resources/law-policy/assessment-practice-directives/5-245-2-a?direct=&lang=en),
[Alberta](https://www.wcb.ab.ca/assets/pdfs/employers/EFS_Reporting_Payroll_(Assessable_Earnings).pdf) and
[New Brunswick](https://www.worksafenb.ca/policy-and-legal/policy/view-our-policies/assessable-earnings).

## T4 and RL-1 slips

The boxes are from
[T4 slip – Information for employers](https://www.canada.ca/en/revenue-agency/services/tax/businesses/topics/payroll/completing-filing-information-returns/t4-information-employers/t4-slip.html),
read on December 17, 2026. The 2025 example of a move is from guide
[RC4120](https://www.canada.ca/en/revenue-agency/services/forms-publications/publications/rc4120/employers-guide-filing-t4-slip-summary.html),
which CRA has archived.

The T4 Summary is from CRA's
[page on it](https://www.canada.ca/en/revenue-agency/services/tax/businesses/topics/payroll/completing-filing-information-returns/t4-information-employers/t4-summary.html). The rules for workers who aren't
employees are from its pages on
[fishers](https://www.canada.ca/en/revenue-agency/services/tax/businesses/topics/payroll/payroll-deductions-contributions/special-situations/fishers-employment-insurance-ei.html),
[barbers and hairdressers](https://www.canada.ca/en/revenue-agency/services/tax/businesses/topics/payroll/payroll-deductions-contributions/special-situations/barbers-hairdressers.html),
[taxi drivers](https://www.canada.ca/en/revenue-agency/services/tax/businesses/topics/payroll/payroll-deductions-contributions/special-situations/taxis-drivers-drivers-other-passenger-carrying-vehicles.html) and
[agency workers](https://www.canada.ca/en/revenue-agency/services/tax/businesses/topics/payroll/payroll-deductions-contributions/special-situations/placement-employment-agency-workers.html). All were read on
December 17, 2026.

The pension adjustment is from CRA's
[guide T4084](https://www.canada.ca/en/revenue-agency/services/forms-publications/publications/t4084/pension-adjustment-guide.html)
of 2023, with CRA's
[table of limits](https://www.canada.ca/en/revenue-agency/services/tax/registered-plans-administrators/pspa/mp-rrsp-dpsp-tfsa-limits-ympe.html).

The past service adjustment is from CRA's
[guide T4104](https://www.canada.ca/en/revenue-agency/services/forms-publications/publications/t4104/past-service-pension-adjustment-guide.html) of 2023.
CRA published a new edition on December 16, 2026 (`t4104-26e.pdf`). On December 18, 2026 its formulas and every example in
`TaxLean/Pspa.lean` were the same. We could not compare the rest of the two editions. Guide T4084 is still the edition of
2023, and form T1223 is still (25).

The clergy residence deduction is from form [T1223](https://www.canada.ca/content/dam/cra-arc/formspubs/pbg/t1223/t1223-25e.pdf)
(25) and CRA's page on
[clergy residences](https://www.canada.ca/en/revenue-agency/services/tax/businesses/topics/payroll/benefits-allowances/boarding-lodging/housing-utilities/clergy-residence.html). The rules for leaves that an
employee saves for are from its page on
[prescribed salary deferral plans](https://www.canada.ca/en/revenue-agency/services/tax/businesses/topics/payroll/payroll-deductions-contributions/special-payments/prescribed-salary-deferral-plans-arrangements.html).
All were read on December 17, 2026.

The RL-1 slip and summary are from Revenu Québec's guides
[RL-1.G-V](https://www.revenuquebec.ca/en/online-services/forms-and-publications/current-details/rl-1-g-v/) and
[RLZ-1.S.G-V](https://www.revenuquebec.ca/en/online-services/forms-and-publications/current-details/rlz-1-s-g-v/), versions
2026-10. We compared the rates and maximums for 2025 with versions 2025-10. The summary for
2024 is from version 2024-10 of its guide. A person saved that guide, form LE-39.0.2-V for 2024 and versions 2026-10 of both
guides from Revenu Québec's site on December 18, 2026. The line numbers are from form
[RLZ-1.S-V](https://www.revenuquebec.ca/en/online-services/forms-and-publications/current-details/rlz-1-s-v/) (2026-10), and the
labour standards maximums from form
[LE-39.0.2-V](https://www.revenuquebec.ca/en/online-services/forms-and-publications/current-details/le-39-0-2-v/) for 2024 to
2027.

```
5c5ebb72a76254658f57250d3f17188386a660d673c0f45e49be5bfa50d6cd31  rlz-1.s.g-v-2024-10.pdf
8f88c50e12e3cde2dcee8f4bbae10040d2e43f1d63994bc2bb16272ed2b7b959  le-39.0.2-v-2024-01.pdf
2a7e618744c3b4f9d1e74ee78d46a3ddf6eb8dc2ad9103bcccbc69e065e16da1  rl-1.g-v-2026-10.pdf
e9f02335f02b523a66d553423bb37317e4cb18f7da8778b92091833b764f9248  rlz-1.s.g-v-2026-10.pdf
```

The check of CPP after a move is from the [Canada Pension Plan](https://laws-lois.justice.gc.ca/PDF/C-8.pdf), sections 4, 8 and
12, and its [Regulations](https://laws-lois.justice.gc.ca/PDF/C.R.C.,_c._385.pdf), sections 5 to 6.1, both current to November
29, 2026.

The yearly check is from the "Verification" steps on CRA's pages for
[CPP](https://www.canada.ca/en/revenue-agency/services/tax/businesses/topics/payroll/payroll-deductions-contributions/canada-pension-plan-cpp/cpp-contribution-rates-maximums.html),
[CPP2](https://www.canada.ca/en/revenue-agency/services/tax/businesses/topics/payroll/calculating-deductions/how-to-calculate/calculate-second-cpp.html) and
[EI](https://www.canada.ca/en/revenue-agency/services/tax/businesses/topics/payroll/payroll-deductions-contributions/employment-insurance-ei/ei-premium-rate-maximum.html),
read on December 17, 2026. The exemption for a full year and the three part-year examples for 2025 are from
[T4001](https://www.canada.ca/content/dam/cra-arc/formspubs/pub/t4001/t4001-25e.pdf), which CRA has archived.
