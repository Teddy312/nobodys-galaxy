"""Writes scripts/galaxy/star_catalogue.gd: real stars in their real places.

STARS are the Milky Way's catalogued stars. BUBBLE are the 600 the simulation lives in:
real stars round Sol in a slab of the disc, spread as the game needs them.

Source: the HYG database, https://github.com/astronexus/HYG-Database (CC BY-SA 4.0),
file hyg/CURRENT/hygdata_v41.csv. Takes every star with a proper name and every star
within 50 light years. Run: python3 -I tools/stars/make.py hygdata_v41.csv

A star's place in the list is part of its id in saved games: never reorder the output
of a catalogue that has shipped.
"""
import csv, math, os, sys

PC = 3.261564          # light years in a parsec
NEAR = 50.0
SYSTEMS = 600          # as GalaxyMap.SYSTEMS
RADIUS = 141.0         # as GalaxyMap.RADIUS
THICK = 15.0           # light years above and below the plane the settled stars are taken from
SPACING = 7.0          # aimed at between two of them, across the plane
# Always among the bubble's systems.
KNOWN = ["Sol", "Alpha Centauri", "Barnard's Star", "Wolf 359", "Sirius", "Epsilon Eridani", "Procyon", "Tau Ceti",
         "Luyten's Star", "Altair", "Vega", "Fomalhaut", "Pollux", "Arcturus", "Capella", "Castor", "Aldebaran", "Regulus"]
ALSO_KNOWN = {"Rigil Kentaurus", "Toliman", "Proxima Centauri", "Ran"}
CLASS = {"M": 0, "L": 0, "T": 0, "S": 0, "C": 0, "K": 1, "G": 2, "F": 3, "A": 3, "D": 3, "B": 4, "O": 4, "W": 4}
# J2000 equatorial to galactic (IAU).
ROT = [[-0.0548755604, -0.8734370902, -0.4838350155],
       [0.4941094279, -0.4448296300, 0.7469822445],
       [-0.8676661490, -0.1980763734, 0.4559837762]]


def place(row):
    d = float(row["dist"]) * PC
    a, b = float(row["rarad"]), float(row["decrad"])
    v = [math.cos(b) * math.cos(a), math.cos(b) * math.sin(a), math.sin(b)]
    g = [sum(ROT[i][j] * v[j] for j in range(3)) * d for i in range(3)]
    # the game's axes: x to the galaxy's centre, y out of the plane, z along longitude 90
    return (g[0], g[2], g[1])


GREEK = {"Alp": "Alpha", "Bet": "Beta", "Gam": "Gamma", "Del": "Delta", "Eps": "Epsilon", "Zet": "Zeta", "Eta": "Eta",
         "The": "Theta", "Iot": "Iota", "Kap": "Kappa", "Lam": "Lambda", "Mu": "Mu", "Nu": "Nu", "Xi": "Xi", "Omi": "Omicron",
         "Pi": "Pi", "Rho": "Rho", "Sig": "Sigma", "Tau": "Tau", "Ups": "Upsilon", "Phi": "Phi", "Chi": "Chi", "Psi": "Psi",
         "Ome": "Omega"}


def class_of(row):
    spect = row["spect"].strip()
    for dwarf in ("esd", "usd", "sd", "d"):      # "dM5" is a main sequence M, "DA" a white dwarf
        if spect.startswith(dwarf):
            spect = spect[len(dwarf):]
            break
    return CLASS.get(spect[:1].upper(), 0 if float(row["absmag"]) > 8 else 2)


def rank_of(row):
    """How good a name a star has: the better, the sooner it is picked for the bubble."""
    for i, key in enumerate(["proper", "bayer", "flam", "gl", "hd", "hip"]):
        if row[key]:
            return i
    return 9


def name_of(row):
    if row["proper"]:
        return row["proper"]
    if row["con"] and row["bayer"]:
        letter, _, number = row["bayer"].partition("-")
        if letter in GREEK:
            return "%s%s %s" % (GREEK[letter], " " + number if number else "", row["con"])
    if row["con"] and row["flam"]:
        return "%s %s" % (row["flam"], row["con"])
    if row["gl"]:
        g = " ".join(row["gl"].split())
        for old, new in (("Gl ", "Gliese "), ("GJ ", "GJ "), ("NN ", "NN "), ("Wo ", "Woolley ")):
            if g.startswith(old):
                g = new + g[len(old):]
        return None if g.startswith("NN") else g
    if row["hip"]:
        return "HIP " + row["hip"]
    if row["hd"]:
        return "HD " + row["hd"]
    return None


def main():
    rows = list(csv.DictReader(open(sys.argv[1], newline="", encoding="utf-8")))
    out = []
    want = []
    for r in rows:
        if float(r["dist"]) >= 100000:     # distance unknown
            continue
        if r["proper"] != "Sol" and ( float(r["dist"]) * PC <= NEAR or r["proper"]):
            want.append(r)
    # named first, then the brightest: a companion closer than 0.3 light years is the same system
    want.sort(key=lambda r: (not r["proper"], float(r["mag"])))
    taken = {}

    def close(p):
        key = tuple(int(math.floor(c / 2)) for c in p)
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    for q in taken.get((key[0] + dx, key[1] + dy, key[2] + dz), []):
                        if math.dist(p, q) < 0.3:
                            return True
        taken.setdefault(key, []).append(p)
        return False

    chosen = []          # (name, place, class)
    by_name = {r["proper"]: r for r in rows if r["proper"]}
    for n in KNOWN:
        r = by_name.get({"Alpha Centauri": "Rigil Kentaurus", "Epsilon Eridani": "Ran"}.get(n, n))
        if n == "Tau Ceti":         # famous, but only its letter is in the catalogue
            r = next(x for x in rows if x["bayer"] == "Tau" and x["con"] == "Cet")
        if r is None:
            sys.exit("not in the catalogue: " + n)
        chosen.append((n, place(r), class_of(r)))
    names = set(KNOWN) | ALSO_KNOWN
    slab = []
    for r in rows:
        if float(r["dist"]) >= 100000 or r["proper"] == "Sol":
            continue
        p = place(r)
        n = name_of(r)
        if n and abs(p[1]) <= THICK and math.hypot(p[0], p[2]) <= RADIUS:
            slab.append((rank_of(r), float(r["mag"]), n, p, class_of(r)))
    slab.sort(key=lambda s: (s[0], s[1], s[2]))
    spacing = SPACING
    while len(chosen) < SYSTEMS:
        for _, _, n, p, cls in slab:
            if len(chosen) == SYSTEMS:
                break
            if n not in names and all((p[0] - q[0]) ** 2 + (p[2] - q[2]) ** 2 >= spacing ** 2 for _, q, _ in chosen):
                names.add(n)
                chosen.append((n, p, cls))
        spacing *= 0.95
    print(len(slab), "stars to choose from; spaced", round(spacing / 0.95, 2))
    bubble = [p for _, p, _ in chosen]
    for p in bubble:
        close(p)
    used = set(names)
    for r in want:
        n = name_of(r)
        if not n or n in used:
            continue
        p = place(r)
        if close(p):
            continue
        used.add(n)
        cls = class_of(r)
        out.append((math.dist(p, (0, 0, 0)), n, p, cls))
    out.sort(key=lambda s: (s[0], s[1]))
    path = os.path.join(os.path.dirname(__file__), "..", "..", "scripts", "galaxy", "star_catalogue.gd")
    with open(path, "w", encoding="utf-8") as f:
        f.write("## Real stars: name, light years from Sol (towards the centre, up, towards longitude 90),\n"
                "## and class as in Atlas.SUNS. Made by tools/stars/make.py from the HYG database\n"
                "## (CC BY-SA 4.0, https://github.com/astronexus/HYG-Database). Do not edit by hand.\n"
                "class_name StarCatalogue\nextends RefCounted\n\nconst STARS := [\n")
        for _, n, p, cls in out:
            f.write('\t[%s, %.2f, %.2f, %.2f, %d],\n' % ('"%s"' % n.replace('"', "'"), p[0], p[1], p[2], cls))
        f.write("]\n\n## The simulation's systems, in the same form. Sol and the famous ones first.\nconst BUBBLE := [\n")
        for n, p, cls in chosen:
            f.write('\t[%s, %.2f, %.2f, %.2f, %d],\n' % ('"%s"' % n.replace('"', "'"), p[0], p[1], p[2], cls))
        f.write("]\n")
    print(len(out), "stars")


main()
