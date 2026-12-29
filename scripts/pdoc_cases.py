"""What a PDOC record means for the rules, when not all of the pay is taxed,
pensionable and insurable. gen_pdoc_tests.py, export_vectors.py, check_pdoc.py and readiness.py use this.

PDOC's field for pay has the income on a reserve in it, and not the benefits or the
employer's RRSP contribution. `pay` gives what the rules take:

  I      what income tax is on
  PI     pensionable earnings
  IE     insurable earnings
  GROSS  all of it, which PDOC uses in four places instead of PI
"""
# PDOC's results, and the oracle's names for them.
PAIRS = [("fed", "fedTax"), ("prov", "provTax"), ("cpp", "C"), ("cpp2", "C2"), ("ei", "EI")]
BONUS_PAIRS = [("fedB", "fedBonus"), ("provB", "provBonus")]
EMPLOYER_PAIRS = [("cppR", "employerC"), ("cpp2R", "employerC2"), ("eiR", "employerEI")]  # in newer results

def compared(v):
    """Whether the build compares the record: PDOC gave a result, and it isn't a known difference."""
    return not ("err" in v or v.get("fed") is None or "knownDifference" in v)

PARTS = ("VAC", "TBC", "TBI", "TBN", "RRSPER", "RES", "TIPS", "QTB")
EXEMPT = ("CPPX", "EIX", "QPIPX", "PENSION")

def pay(v, entered):
    """`entered` is the pay typed in PDOC, in cents."""
    g = lambda k: v.get(k) or 0
    insurable = entered + g("VAC") + g("TBC") + g("TBI") + g("TIPS")
    gross = insurable + g("TBN") + g("RRSPER") + g("QTB")
    return {"I": insurable + g("TBN") - g("RES"), "PI": gross - (0 if v.get("RESP") else g("RES")), "IE": insurable, "GROSS": gross}

def commission_year(v):
    """`I1` without the year's income on a reserve. PDOC counts that income in the
    CPP and EI for the year, also when it is not pensionable."""
    on_reserve = v.get("RESA") or 0
    i1 = v["I1"] - on_reserve
    return {"I1": i1, **({"PI1": v["I1"], "IE1": v["I1"]} if on_reserve else {})}

def commission_inputs(v):
    """The oracle's inputs for the year. Income on a reserve is insurable, and
    pensionable only if the employer chose so."""
    on_reserve = v.get("RESA") or 0
    if not on_reserve:
        return {"I1": v["I1"]}
    return {"I1": v["I1"] - on_reserve, "IE1": v["I1"], "GROSS1": v["I1"], **({"PI1": v["I1"]} if v.get("RESP") else {})}

def lean_pay(v, entered):
    """The extra fields of the Lean input."""
    if not any(v.get(k) for k in PARTS):
        return entered, []
    p = pay(v, entered)
    adj = [("adjPI", "PI"), ("adjIE", "IE")] + ([] if "G" in v else [("adjIP", "IE")]) + [("adjGross", "GROSS")]
    return p["I"], [f"{a} := {p[k] - p['I']}" for a, k in adj if p[k] != p["I"]]

def lean_edition(v, name):
    """The edition as PDOC applies it, without the plans the employee is exempt from."""
    calls = {"CPPX": "noCpp", "EIX": "noEi", "QPIPX": "noQpip", "PENSION": "pension"}
    chain = "".join("." + calls[k] for k in EXEMPT if v.get(k))
    return name + ".asPdoc" + chain

def inputs(v, entered):
    """The oracle's inputs for the pay, with only those that are needed."""
    if not any(v.get(k) for k in PARTS):
        return {"I": entered}
    p = pay(v, entered)
    return {k: x for k, x in p.items() if k == "I" or x != (p["PI"] if k == "GROSS" else p["I"])}
