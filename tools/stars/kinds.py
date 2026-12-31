"""Writes scripts/galaxy/star_spectra.gd: what each catalogued star really is, where its
class in Atlas.SUNS does not say it all. Run after make.py, on the same database:
python3 -I tools/stars/kinds.py hygdata_v41.csv
"""
import csv, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
exec(open(os.path.join(HERE, "make.py")).read().replace("\nmain()\n", "\n"))
ROOT = os.path.join(HERE, "..", "..", "scripts", "galaxy")
ALIAS = {"Alpha Centauri": "Rigil Kentaurus", "Epsilon Eridani": "Ran"}
# The kind a class stands for when nothing more is said.
PLAIN = {0: "M", 1: "K", 2: "G", 3: "A", 4: "B"}


def kind_of(row):
    s = row["spect"].strip()
    if s.startswith("D"):
        return "WHITE_DWARF"
    for dwarf in ("esd", "usd", "sd", "d"):
        if s.startswith(dwarf):
            s = s[len(dwarf):]
            break
    letter = s[:1].upper()
    lum = re.match(r"[OBAFGKM][0-9.+\-/:]*\s*\(?(Ia|Iab|Ib|III|II|IV|V|I)?", s)
    lum = lum.group(1) if lum else None
    if letter in ("L", "T", "Y"):
        return "BROWN_DWARF"
    if letter in ("C", "S"):
        return "CARBON"
    if letter == "W":
        return "WOLF_RAYET"
    if lum in ("Ia", "Iab", "Ib", "I"):
        if letter in "KM":
            return "RED_SUPERGIANT"
        if letter in "OBA":
            return "BLUE_SUPERGIANT"
    if lum in ("III", "II") and letter in "KM":
        return "RED_GIANT"
    return letter if letter in "OBAFGKM" and letter else None


def main_kinds():
    rows = list(csv.DictReader(open(sys.argv[1], newline="", encoding="utf-8")))
    by = {}
    for r in sorted(rows, key=lambda r: float(r["mag"])):
        n = name_of(r)
        if n:
            by.setdefault(n.replace('"', "'"), r)
        if r["proper"] == "":
            continue
    by["Tau Ceti"] = next(x for x in rows if x["bayer"] == "Tau" and x["con"] == "Cet")
    listed = re.findall(r'\["([^"]*)", [^\]]*?, (\d)\]', open(os.path.join(ROOT, "star_catalogue.gd"), encoding="utf-8").read())
    out = {}
    lost = 0
    for name, cls in listed:
        r = by.get(ALIAS.get(name, name))
        if r is None:
            lost += 1
            continue
        k = kind_of(r)
        if k and k != PLAIN[int(cls)]:
            out[name] = k
    with open(os.path.join(ROOT, "star_spectra.gd"), "w", encoding="utf-8") as f:
        f.write("## Real stars that are more than their class says: name to kind, as in StarKinds. Made\n"
                "## by tools/stars/kinds.py from the HYG database (CC BY-SA 4.0). Do not edit by hand.\n"
                "class_name StarSpectra\nextends RefCounted\n\nconst KINDS := {\n")
        for name in sorted(out):
            f.write('\t"%s": "%s",\n' % (name, out[name]))
        f.write("}\n")
    import collections
    print(len(listed), "listed", lost, "not found", collections.Counter(out.values()))
    for n in ["Betelgeuse", "Antares", "Rigel", "Deneb", "Arcturus", "Aldebaran", "Pollux", "Capella", "Mira", "La Superba", "Gacrux", "Van Maanen's Star", "Alnitak", "Sol", "Gliese 634", "Canopus", "Polaris", "Sirius", "Vega", "Gamma 2 Vel", "Regor", "Naos"]:
        print(n, out.get(n), [c for m, c in listed if m == n], by.get(n, {}).get("spect"))


main_kinds()
