# Sources

The documents that the amounts and formulas were taken from. They belong to CRA and Revenu Québec and are
not in this repository. If you keep copies, put them in `spec/`, which git ignores.

## T4127, Payroll Deductions Formulas (CRA)

CRA publishes these as web pages. The checksum is of the text that `scripts/fetch_text.mjs` saved, so it
changes if CRA edits the page or its layout. CRA does edit pages. The 122nd edition is marked as revised in May 2026.

| Edition | In force from | Revision |
|---|---|---|
| [119th](https://www.canada.ca/en/revenue-agency/services/forms-publications/payroll/payroll-deductions-t4127-payroll-deductions-formulas/t4127-jan-119th-edition-effective-january-1-2024/t4127-jan-payroll-deductions-formulas-computer-programs.html) | January 1, 2024 | 23/11 |
| [120th](https://www.canada.ca/en/revenue-agency/services/forms-publications/payroll/payroll-deductions-t4127-payroll-deductions-formulas/t4127-jan-120th-edition-effective-january-1-2025/t4127-jan-payroll-deductions-formulas-computer-programs.html) | January 1, 2025 | 24/11 |
| [121st](https://www.canada.ca/en/revenue-agency/services/forms-publications/payroll/payroll-deductions-t4127-payroll-deductions-formulas/t4127-jul-121st-edition-effective-july-1-2025/t4127-jul-payroll-deductions-formulas.html) | July 1, 2025 | 25/05 |
| [122nd](https://www.canada.ca/en/revenue-agency/services/forms-publications/payroll/payroll-deductions-t4127-payroll-deductions-formulas/t4127-jan-122nd-edition-effective-january-1-2026/t4127-jan-payroll-deductions-formulas-computer-programs.html) | January 1, 2026 | 26/05 |
| [123rd](https://www.canada.ca/en/revenue-agency/services/forms-publications/payroll/payroll-deductions-t4127-payroll-deductions-formulas/t4127-jul-123rd-edition-effective-july-1-2026/t4127-jul-payroll-deductions-formulas.html) | July 1, 2026 | 26/06 |
| [124th](https://www.canada.ca/en/revenue-agency/services/forms-publications/payroll/t4127-payroll-deductions-formulas/t4127-jan/t4127-jan-payroll-deductions-formulas-computer-programs.html) | January 1, 2027 | 26/11 |

The address of the 124th edition is CRA's page for the current January edition, so a later one will replace
it there.

```text
44ba2c774eb946708c54b0c3ccbe863de5a26fda82ca00c19711fd14e2256705  t4127-2024-01.txt
4d934e4ff15c9cbf33a9b27499ea3c3707fc3bc72ddf059018f19fbeda57eb63  t4127-2025-01.txt
ff482afbbc7c58dbb162d70444ec4f4938681e223a621985bf9fcfb21d193dc4  t4127-2025-07.txt
d3521e2282c0581fc49679f40e03e0f8aa0a396b9438cf79929dfcde2e3286a6  t4127-2026-01.txt
dae14b735b0dda813d6add6c1ce065b5b37b3b874e41ee8f4e0823cedfd1966e  t4127-2026-07.txt
bbf0eb9b16b4fc6a91bd47fd7cee6c082cef3ee677d690bf1d8c32a6b278f450  t4127-2027.txt
```

## TP-1015.F-V, Formulas to Calculate Source Deductions and Contributions (Revenu Québec)

Revenu Québec publishes these as PDF files, for 2024-01, 2025-01, 2026-01 and 2027-01. Its site refuses
automated downloads, so save them by hand from the
[current](https://www.revenuquebec.ca/en/online-services/forms-and-publications/current-details/tp-1015-f-v/) and
[previous](https://www.revenuquebec.ca/en/online-services/forms-and-publications/previous-details/tp-1015-f-v/)
versions.

```text
c8c88adad769ee9811967536e2e28e3edc52f5b4338f78e95c4b278116a5775b  tp-1015.f-2024-01.pdf
107bedae94b77086642fb4bd658b02b15851a2449756441ebe97b01d41cce151  tp-1015.f-2025-01.pdf
bb013c8d2c4f3f27d5e2f031699e835ad7819bcea65365ebda19f406f4442853  tp-1015.f-2026-01.pdf
8f60a0236bcc9c7dce356537177a2101aaa25df76636b86bb25b7f9708d85a1f  tp-1015.f-2027-01.pdf
```
