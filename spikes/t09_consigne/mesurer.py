"""Spike T-09 (jetable) : mesure la vérification d'un classeur (part de cartes acceptées, C2) et le seuil des doublons.

Usage : .venv/bin/python mesurer.py sortie/<module>-<version>.xlsx [autres classeurs…]
"""
import collections
import sys

from openpyxl import load_workbook


def lire(chemin):
    wb = load_workbook(chemin)
    ws = wb["Cartes"]
    entete = [c.value for c in ws[1]]
    cartes = [dict(zip(entete, [c.value for c in r])) for r in ws.iter_rows(min_row=2) if r[0].value is not None]
    wd = wb["Doublons"]
    ent = [c.value for c in wd[1]]
    paires = [dict(zip(ent, [c.value for c in r])) for r in wd.iter_rows(min_row=2) if r[0].value is not None]
    return cartes, paires


total = acceptees = 0
for chemin in sys.argv[1:]:
    cartes, paires = lire(chemin)
    decisions = collections.Counter((c.get("Décision") or "").strip() for c in cartes)
    motifs = collections.Counter((c.get("Motif") or "sans motif").strip() for c in cartes
                                 if (c.get("Décision") or "").startswith("rejet"))
    types = collections.Counter((c["Type"], (c.get("Décision") or "").strip()) for c in cartes)
    n, a = len(cartes), decisions.get("acceptée", 0)
    total += n
    acceptees += a
    print(f"== {chemin}")
    print(f"  {n} cartes : {a} acceptées, {decisions.get('rejetée', 0)} rejetées, "
          f"{n - a - decisions.get('rejetée', 0)} sans décision ; part acceptée = {a / n:.0%}")
    print("  par type :", {f"{t} {d}": k for (t, d), k in sorted(types.items())})
    print("  motifs :", dict(motifs))
    for c in cartes:
        if (c.get("Décision") or "").startswith("rejet") or c.get("Commentaire"):
            print(f"  - n°{c['N°']} [{c.get('Décision')}/{c.get('Motif') or '-'}] {c['Question']}"
                  + (f"  // {c['Commentaire']}" if c.get("Commentaire") else ""))
    jugees = [p for p in paires if p.get("Vrai doublon ? (oui/non)")]
    print(f"  doublons jugés : {len(jugees)}")
    for p in jugees:
        print(f"    {p['Ressemblance']:.2f} → {p['Vrai doublon ? (oui/non)']} : {p['Question A']} | {p['Question B']}")
if len(sys.argv) > 2:
    print(f"== Total : {acceptees}/{total} acceptées = {acceptees / total:.0%} (cible C2 : 80 % sur au moins 50 cartes)")
