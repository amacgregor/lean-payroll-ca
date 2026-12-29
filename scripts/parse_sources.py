"""Read the amounts that T4127 and TP-1015.F print, and write them to printed/.

    python3 scripts/parse_sources.py

It reads the documents in spec/ that docs/sources.md gives a checksum for, and
stops if one has another checksum. The PDF files need pdftotext (poppler). If a
document isn't in spec/, its file in printed/ stays as it is.

It fails, and names the document, if the document isn't the English T4127 or
TP-1015.F-V of the edition in its file name, or if a table or a formula isn't
there in a form that it knows. The file in printed/ then stays as it is.

Each amount is found by its table, row and column, or by the words of its
formula. It is written as the document prints it, with the place. A name such
as provinces.BC.basic is the amount's path in amounts/<yyyy-mm>.json. Names that
start with `rules` are for the amounts that are in the Lean rules instead. An
amount printed in several places has several entries.

This script never reads amounts/, so scripts/check_amounts.py compares two
independent copies.
"""
import hashlib, json, pathlib, re, subprocess
from collections import defaultdict

root = pathlib.Path(__file__).resolve().parent.parent
PLACES = {"Federal": "Federal", "AB": "Alberta", "BC": "British Columbia", "MB": "Manitoba",
          "NB": "New Brunswick", "NL": "Newfoundland and Labrador", "NS": "Nova Scotia",
          "NT": "Northwest Territories", "NU": "Nunavut", "ON": "Ontario",
          "PE": "Prince Edward Island", "SK": "Saskatchewan", "YT": "Yukon"}
MONEY = r"\$(\d+(?:,\d{3})*(?:\.\d\d)?)"

class Missing(Exception):
    """The document isn't the one expected, or a table or a formula isn't there in a form that this script knows."""

def need(match, what):
    if match is None:
        raise Missing(f"{what} isn't there, or has another form")
    return match

def plain(text):
    for old, new in (("\u00a0", " "), ("\u2013", "-"), ("\u2011", "-"), ("\u2019", "'")):
        text = text.replace(old, new)
    return text

def squeeze(text):
    return " ".join(text.split())

class Printed:
    """The amounts of one document, by path. Each has the places that print it."""

    def __init__(self):
        self.amounts = defaultdict(list)

    def add(self, path, at, printed):
        if isinstance(printed, list):
            printed = [x.rstrip("* ") for x in printed]
        else:
            printed = printed.rstrip("* ")
        assert printed, f"{path}: nothing at {at}"
        entry = {"at": at, "printed": printed}
        if entry not in self.amounts[path]:
            self.amounts[path].append(entry)

class T4127(Printed):
    """CRA's web page, saved as text. Cells are separated by tabs. A July edition prints only what changed."""

    def __init__(self, text, edition):
        super().__init__()
        self.lines = [line.strip(" ") for line in plain(text).split("\n")]
        self.identify(edition)
        self.brackets()
        self.other_rates()
        if any(line.startswith("Table 8.3 ") for line in self.lines):
            self.contributions()
        self.claim_codes()
        self.basic_amount("BPAF", "federal.bpaStart", "federal.bpaMax", "federal.bpaEnd", "federal.bpaMin")
        for p in ("MB", "NS"):
            claim = f"provinces.{p}.claim"
            self.basic_amount(f"BPA{p}", f"{claim}.start", f"provinces.{p}.basic", f"{claim}.stop", f"{claim}.floor")
        self.province_rules()

    def identify(self, edition):
        """The first line names the edition: "Payroll Deductions Formulas - 124th Edition Effective January 1, 2027"."""
        first = next((line for line in self.lines if line.strip()), "")
        m = re.match(r"Payroll Deductions Formulas - \w+ Edition -? ?Effective (January|July) 1, (\d{4})", first)
        if not m:
            french = "Formules pour le calcul des retenues sur la paie" in first or any("T4127(F)" in x for x in self.lines[:5])
            raise Missing("this is the French T4127. Save the English page" if french else
                          f"this isn't T4127, whose first line is \"Payroll Deductions Formulas - ... Edition Effective ...\". "
                          f"Its first line is \"{first[:80]}\"")
        found = f"{m[2]}-{'01' if m[1] == 'January' else '07'}"
        if found != edition:
            raise Missing(f"this is the T4127 edition for {found}, and the file name says {edition}")

    def after_last(self, start, end, what):
        """The lines between `start` and `end`. The last match is the text, and the ones before are the contents."""
        at = max((i for i, line in enumerate(self.lines) if re.match(start, line)), default=None)
        if at is None:
            raise Missing(f"{what} isn't there")
        rest = self.lines[at + 1:]
        return rest[:next((i for i, line in enumerate(rest) if re.match(end, line)), len(rest))]

    def table(self, title):
        return self.after_last(title, r"Table 8\.|Claim codes ", table_name(title))

    def chapter(self, n):
        return squeeze(" ".join(self.after_last(f"Chapter {n} -", f"Chapter {n + 1} -", f"Chapter {n}")))

    def grid(self, title, first):
        """The rows of a table by label, as {column: cell}. `first` is the label of the first row."""
        lines = self.table(title)
        top = next((i for i, line in enumerate(lines) if line.split("\t")[0].strip() == first), None)
        if top is None:
            raise Missing(f"{table_name(title)}: the row {first} isn't there")
        # A long column title goes over more than one line.
        header = [squeeze(c).rstrip("*") for c in " ".join(lines[:top]).split("\t")]
        rows = {}
        for line in lines[top:]:
            cells = [squeeze(c) for c in line.split("\t")]
            if len(cells) == len(header):
                rows.setdefault(cells[0], dict(zip(header[1:], cells[1:])))
        return rows

    def cell(self, path, name, rows, row, column):
        if row not in rows:
            raise Missing(f"{name}: the row {row} isn't there")
        match = [h for h in rows[row] if re.fullmatch(column, h)]
        assert len(match) == 1, f"{name}, {row}: {len(match)} columns match {column}"
        self.add(path, f"{name}, {row}, {match[0]}", rows[row][match[0]])

    def brackets(self):
        """Table 8.1. Some editions break a row over several lines, so this reads cell by cell."""
        cells = [c.strip() for line in self.table(r"Table 8\.1 ") for c in line.split("\t") if c.strip()]
        rows, row = defaultdict(list), [None, None]
        for c in cells[cells.index("Federal"):]:
            if c in PLACES:
                row = [c, None]
            elif c in ("A", "R", "K", "V", "KP"):
                row = [row[0], c]
            elif re.fullmatch(r"\d[\d,.]*\*?", c):
                rows[tuple(row)].append(c)
            else:
                break
        want = [(p, x) for p in PLACES for x in (("A", "R", "K") if p == "Federal" else ("A", "V", "KP"))]
        assert sorted(rows) == sorted(want), "Table 8.1 has other rows"
        for p, x in want:
            assert len(rows[p, x]) == len(rows[p, "A"]), f"Table 8.1, {p}, {x}: cells are missing"
            self.add(f"federal.{x}" if p == "Federal" else f"provinces.{p}.{x}", f"Table 8.1, {p}, {x}", rows[p, x])

    def other_rates(self):
        name = "Table 8.2"
        rows = self.grid(r"Table 8\.2 ", "Federal")
        for p in list(PLACES)[1:]:
            if "Basic amount" not in rows.get(p, {}):
                raise Missing(f"{name}: the row {p}, or its column Basic amount, isn't there")
            # A name, such as BPAMB, stands for an amount that a formula gives.
            if not rows[p]["Basic amount"].startswith("BPA"):
                self.cell(f"provinces.{p}.basic", name, rows, p, "Basic amount")
        for p in ("Federal", "YT"):
            self.cell("federal.cea", name, rows, p, "CEA")
        for p in ("BC", "ON"):
            self.cell(f"provinces.{p}.rule.reductionBase", name, rows, p, "S2")
        self.cell("quebec.abatement", name, rows, "QC", "Abatement")
        for p in ("Federal", "MB", "NB", "NS", "SK"):
            self.cell(f"rules.fund.{p}.rate", name, rows, p, "LCP rate")
            self.cell(f"rules.fund.{p}.max", name, rows, p, "LCP amount")
        # Ontario's surtax is on the two lines after its own. Each has a T4 to V1 and a V1 rate.
        lines = [[c for c in (x.strip() for x in line.split("\t")) if c] for line in self.table(r"Table 8\.2 ")]
        on = next((i for i, cells in enumerate(lines) if cells and cells[0] == "ON"), None)
        if on is None:
            raise Missing(f"{name}: the row ON isn't there")
        for i in (1, 2):
            cells = [c for c in lines[on + i] if c != "ON"]
            assert len(cells) == 2, f"Table 8.2, ON: not a surtax line: {cells}"
            self.add(f"provinces.ON.rule.surtax{i}", f"Table 8.2, ON, line {i + 1}, T4 to V1", cells[0])
            self.add(f"rules.surtax{i}", f"Table 8.2, ON, line {i + 1}, V1 rate", cells[1])

    def contributions(self):
        cpp, qpp = "CPP (Canada except QC)", "QPP (QC)"
        ympe = r"Year's Maximum Pensionable Earnings \(YMPE\)"
        columns = {
            3: {"ympe": ympe, "exemption": "Basic Exemption", "rate": "Employee and Employer Total Contribution Rate",
                "maxTotal": "Maximum Employee and Employer Total Contribution"},
            4: {"ympe": ympe, "baseRate": "Base Employee and Employer Contribution Rate",
                "maxBase": "Maximum Base Employee and Employer Contribution"},
            6: {"ympe": ympe, "yampe": r"Year's Additional Maximum Pensionable Earnings \(YAMPE\)",
                "rate2": "Second Additional .* Rate", "max2": "Maximum Second Additional .*"}}
        own = ("rate", "baseRate", "maxTotal", "maxBase")  # The other columns are the same for both plans.
        for n, wanted in columns.items():
            rows = self.grid(rf"Table 8\.{n} ", cpp)
            for key, column in wanted.items():
                self.cell(f"cpp.{key}", f"Table 8.{n}", rows, cpp, column)
                self.cell(f"quebec.qpp.{key}" if key in own else f"cpp.{key}", f"Table 8.{n}", rows, qpp, column)
        ei = {"maxInsurable": "Maximum Annual Insurable Earnings", "rate": "Employee Contribution Rate",
              "maxPremium": "Maximum Annual Employee Premium"}
        rows = self.grid(r"Table 8\.7 ", "Canada except QC")
        for key, column in ei.items():
            self.cell(f"ei.{key}", "Table 8.7", rows, "Canada except QC", column)
            self.cell("ei.maxInsurable" if key == "maxInsurable" else f"quebec.ei.{key}", "Table 8.7", rows, "QC", column)
        rows = self.grid(r"Table 8\.8 ", "QC")
        for key, column in (ei | {"employerRate": "Employer Contribution Rate",
                                  "employerMax": "Maximum Annual Employer Premium"}).items():
            self.cell(f"quebec.qpip.{key}", "Table 8.8", rows, "QC", column)

    def claim_codes(self):
        """Claim code 1 is the basic amount. It gives the ones that Table 8.2 has only a name for."""
        for p, place in PLACES.items():
            title = rf"(Table 8\.\d+) {place} [Cc]laim [Cc]odes"
            if found := [m[1] for line in self.lines if (m := re.match(title, line))]:
                rows = self.grid(title, "0")
                path = "federal.bpaMax" if p == "Federal" else f"provinces.{p}.basic"
                self.cell(path, f"{found[-1]} ({place})", rows, "1", r"Option 1, TCP? \(\$\)")

    def basic_amount(self, name, start, full, stop, floor):
        """The formula of a basic amount that changes with income, in Chapter 2."""
        text = self.chapter(2)
        if not re.search(rf"{name}\** = ", text):
            return
        for sign, income, amount in (("≤", start, full), ("≥", stop, floor)):
            m = re.search(rf"Where (?:NI\*|A) {sign} {MONEY}, {name} (?:=|is equal to) {MONEY}", text)
            assert m, f"{name}: no line for {sign}"
            self.add(income, f"Chapter 2, {name}", m[1])
            self.add(amount, f"Chapter 2, {name}", m[2])

    def province_rules(self):
        """The reductions and credits that only the formulas in Chapter 4 print in full."""
        text = self.chapter(4)
        rule, at = "provinces.AB.rule", "Chapter 4, Alberta, K5P"
        if "K5P = (" in text:
            m = re.search(rf"K5P = \(\(K1P \+ K2P\*?\) - {MONEY}\) × \(?([\d./]+)", text)
            assert m, f"{at} has another form"
            self.add(f"{rule}.floor", at, m[1])
            self.add(f"{rule}.rate", at, m[2])
        rule, at = "provinces.BC.rule", "Chapter 4, British Columbia, S"
        if "S = Where A" in text:
            lesser = r"S is equal to the lesser of: \(i\) T4; \(ii\)"
            m = re.search(rf"S = Where A ≤ {MONEY}, {lesser} {MONEY} = Where {MONEY} < A ≤ {MONEY}\*?, {lesser} {MONEY} "
                          rf"- \[\(A - {MONEY}\) × ([\d.]+%)\] = Where A > {MONEY}", text)
            assert m, f"{at} has another form"
            keys = ("Start", "Base", "Start", "End", "Base", "Start", "Rate", "End")
            for key, value in zip(keys, m.groups()):
                self.add(f"{rule}.reduction{key}", at, value)
        rule, at = "provinces.ON.rule", "Chapter 4, Ontario"
        if "V1 = Where T4" in text:
            m = need(re.search(rf"Where {MONEY} < T4 ≤ {MONEY}", text), f"{at}, V1, the thresholds")
            self.add(f"{rule}.surtax1", f"{at}, V1", m[1])
            self.add(f"{rule}.surtax2", f"{at}, V1", m[2])
            m = need(re.search(rf"\[2 × \({MONEY} \+ Y\)\]", text), f"{at}, S")
            self.add(f"{rule}.reductionBase", f"{at}, S", m[1])
            for who in ("disabled dependants", "dependants under age 19"):
                m = need(re.search(rf"{MONEY} multiplied by the number of {who}", text), f"{at}, Y, {who}")
                self.add(f"{rule}.dependant", f"{at}, Y, {who}", m[1])
            m = need(re.search(rf"V1 = \(?([\d.]+) × \(T4 - {MONEY}\)\)? \+ \(?([\d.]+) × \(T4 - {MONEY}\)", text),
                     f"{at}, V1, the rates")
            self.add("rules.surtax1", f"{at}, V1", m[1])
            self.add("rules.surtax2", f"{at}, V1", m[3])
            steps = re.findall(rf"Where (?:{MONEY} < A ≤ {MONEY}|A > {MONEY}), V2 = the lesser of: "
                               rf"\(i\) {MONEY}; \(ii\) (?:{MONEY} \+ \()?([\d.]+) × \(A - {MONEY}\)", text)
            for key, column in (("A", 6), ("rate", 5), ("max", 3)):
                self.add(f"rules.healthPremium.{key}", f"{at}, V2", [step[column] for step in steps])

class TP1015(Printed):
    """Revenu Québec's PDF, through pdftotext -layout."""

    def __init__(self, text, edition):
        super().__init__()
        self.identify(plain(text), edition)
        self.pages = [page.split("\n") for page in plain(text).split("\f")]
        self.brackets()
        self.row("quebec.tax.basic", "Basic personal amount")
        self.row("cpp.ympe", "Maximum pensionable earnings")
        self.row("cpp.exemption", "Basic exemption")
        self.row("cpp.yampe", r"Additional maximum pensionable earnings(?: \(.*\))?")
        self.row("cpp.rate2", "Second additional contribution rate")
        self.row("cpp.max2", "Employee's maximum second additional contribution")
        self.row("quebec.qpp.rate", r"Contribution rate \(base contribution rate of .* and first additional .*\)")
        self.row("quebec.qpp.maxTotal", "Employee's maximum contribution")
        self.row("quebec.qpip.maxInsurable", "Maximum insurable earnings")
        self.row("quebec.qpip.rate", "Employee's premium rate")
        self.row("quebec.qpip.maxPremium", r"Employee's maximum premium \(.*\)")
        self.row("quebec.qpip.employerRate", "Employer's premium rate")
        self.row("quebec.qpip.employerMax", r"Employer's maximum premium \(per employee\) \(.*\)")
        text = squeeze(plain(text))
        m = need(re.search(r"Contribution rate \(base contribution rate of ([\d.]+%)", text), "QPP data, base contribution rate")
        self.add("quebec.qpp.baseRate", "QPP data, base contribution rate", m[1])
        m = need(re.search(rf"The maximum deduction for (?:workers|employment income) is {MONEY} for 20\d\d", text),
                 "the maximum deduction for workers")
        self.add("quebec.tax.workersMax", "maximum deduction for workers", m[1])
        self.health_fund(text)

    def identify(self, text, edition):
        """Each page ends with the form's number and version, such as "TP-1015.F-V (2027-01)"."""
        versions = set(re.findall(r"TP-1015\.F-V \((\d{4}-\d\d)\)", text))
        if not versions:
            french = re.search(r"TP-1015\.F \(\d{4}-\d\d\)", text)
            raise Missing("this is TP-1015.F, the French guide. Save TP-1015.F-V, the English one" if french else
                          "this isn't TP-1015.F-V. No page has its number, \"TP-1015.F-V (yyyy-mm)\"")
        if versions != {edition}:
            raise Missing(f"this is TP-1015.F-V ({', '.join(sorted(versions))}), and the file name says {edition}")

    def brackets(self):
        page, at = max(((i, j) for i, lines in enumerate(self.pages) for j, line in enumerate(lines)
                        if re.search(r"constants for 20\d\d$", line.rstrip())), default=(None, None))
        if page is None:
            raise Missing("the table of income tax rates, thresholds and constants isn't there")
        rows = []
        for line in self.pages[page][at:at + 20]:
            amounts, rates = re.findall(MONEY, line), re.findall(r"[\d.]+%", line)
            if len(rates) == 1 and len(amounts) >= 2:
                # "Not more than" begins the first row, which has no lower limit. The last row has no upper limit.
                amounts = ["0"] * ("Not more than" in line) + amounts
                rows.append((amounts[0], amounts[1:-1], rates[0], amounts[-1]))
        assert all(a[1] == [b[0]] for a, b in zip(rows, rows[1:])) and rows[-1][1] == [], "income tax table: a gap"
        for x, column in (("A", 0), ("T", 2), ("K", 3)):
            self.add(f"quebec.tax.{x}", f"page {page + 1}, income tax rates, thresholds and constants, {x}",
                     [row[column] for row in rows])

    def row(self, path, label):
        found = [(i, squeeze(m[1]), m[2]) for i, lines in enumerate(self.pages) for line in lines
                 if (m := re.fullmatch(rf"\s*({label})\s+(\$?[\d,.]+%?)(?:\s+\d+)?\s*", line))]
        if not found:
            raise Missing(f"the row {label} isn't there")
        for page, text, value in found:
            self.add(path, f"page {page + 1}, {text}", value.lstrip("$"))

    def health_fund(self, text):
        at = "health services fund, W for "
        for m in re.finditer(r" W(?:\(%\))? = ([\d.]+) \+ \(([\d.]+) × S\)", text):
            who = text[text.rindex("If you are ", 0, m.start()):]
            if who.startswith(("If you are neither an employer", "If you are not an employer")):
                self.add("quebec.hsf.general", at + "other employers", [m[1], m[2]])
            else:
                assert re.match("If you are an employer (whose total payroll is more than 50%|in the primary)", who)
                self.add("quebec.hsf.primary", at + "primary and manufacturing", [m[1], m[2]])
        for upper in re.findall(rf"S = [\d.]+, if the total payroll is (?:≥|greater than or equal to) {MONEY}", text):
            self.add("quebec.hsf.upper", "health services fund, S", upper)
        m = need(re.search(r"If you are a public sector employer, your contribution rate is ([\d.]+)%", text),
                 at + "the public sector")
        self.add("quebec.hsf.public", at + "the public sector", m[1])

def table_name(title):
    """A table's name from the pattern of its title: r"Table 8\\.2 " is Table 8.2."""
    return title.replace("\\", "").strip()

def write(path, document, sha, amounts):
    """One line for each place, so that a diff shows each amount that changed."""
    out = [f'{{\n  "document": {json.dumps(document)},\n  "sha256": "{sha}",\n  "amounts": {{']
    blocks = []
    for name in sorted(amounts):
        entries = ",\n".join("      " + json.dumps(x, ensure_ascii=False) for x in amounts[name])
        blocks.append(f'    "{name}": [\n{entries}\n    ]')
    path.write_text("\n".join(out) + "\n" + ",\n".join(blocks) + "\n  }\n}\n")

if __name__ == "__main__":
    (root / "printed").mkdir(exist_ok=True)
    sources = (root / "docs/sources.md").read_text()
    failed = False
    for sha, name in re.findall(r"^([0-9a-f]{64})  ((?:t4127|tp-1015\.f)-\S+)$", sources, re.M):
        path = root / "spec" / name
        guide, year, month = re.fullmatch(r"(.+)-(\d{4})(-\d\d)?\.\w+", name).groups()
        out = root / "printed" / f"{guide}-{year}{month or '-01'}.json"
        if not path.exists():
            print(f"{name} is not in spec/: {out.name} stays as it is")
            continue
        assert hashlib.sha256(path.read_bytes()).hexdigest() == sha, f"{name}: not the checksum in docs/sources.md"
        edition = f"{year}{month or '-01'}"
        try:
            if guide == "t4127":
                found = T4127(path.read_text(), edition)
            else:
                run = subprocess.run(["pdftotext", "-layout", path, "-"], capture_output=True, text=True, check=True)
                found = TP1015(run.stdout, edition)
        except (Missing, AssertionError) as error:
            print(f"spec/{name}: {error}. printed/{out.name} stays as it is")
            failed = True
            continue
        write(out, name, sha, found.amounts)
        print(f"{name} -> printed/{out.name}: {len(found.amounts)} amounts in "
              f"{sum(len(x) for x in found.amounts.values())} places")
    raise SystemExit(failed)
