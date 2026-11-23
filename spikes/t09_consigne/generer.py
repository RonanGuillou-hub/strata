"""Spike T-09 (jetable) : génère les cartes d'un module avec une version de la consigne, puis écarte les doublons
et prépare le classeur de vérification.

Usage : .venv/bin/python generer.py <notebook> <version de consigne> [--plafond 30] [--appris sortie/<classeur vérifié>.xlsx]
La clé d'accès est lue dans ~/.config/strata/cle-anthropic (jamais affichée ni écrite ailleurs).
Sorties (ignorées par git, elles contiennent du texte de cours) : sortie/<module>-<version>.json et .xlsx.
"""
import argparse
import json
import os
import re
import time
import unicodedata
from itertools import combinations
from pathlib import Path

import anthropic
from openpyxl import Workbook, load_workbook
from openpyxl.styles import Alignment, Font
from openpyxl.worksheet.datavalidation import DataValidation

from sections import decouper

MODELE = "claude-opus-5-5"
PRIX = {"entree": 4.00, "sortie": 20.00}  # dollars par million de jetons (tarif du 3 novembre 2026)
ICI = Path(__file__).parent
MOTIFS = ["fausse", "hors sujet", "en double", "mal formulée"]

SCHEMA = {
    "type": "object",
    "properties": {
        "cartes": {
            "type": "array",
            "items": {
                "type": "object",
                "properties": {
                    "section": {"type": "integer", "description": "Numéro de la section qui justifie la réponse."},
                    "type": {"type": "string", "enum": ["qcm", "question_ouverte"]},
                    "question": {"type": "string"},
                    "reponse": {"type": "string"},
                    "propositions": {
                        "type": "array",
                        "items": {"type": "string"},
                        "description": "Quatre propositions pour un QCM, dont la réponse ; liste vide sinon.",
                    },
                },
                "required": ["section", "type", "question", "reponse", "propositions"],
                "additionalProperties": False,
            },
        }
    },
    "required": ["cartes"],
    "additionalProperties": False,
}


def message_module(nom: str, sections, plafond: int, appris: str) -> str:
    blocs = "\n\n".join(f'<section numero="{s.numero}" titre="{s.titre}">\n{s.texte}\n</section>' for s in sections)
    return (f"Module : {nom}\nPlafond : {plafond} cartes au plus.\n\n"
            + (f"{appris}\n\n" if appris else "")
            + f"<module>\n{blocs}\n</module>")


def lecons_des_rejets(classeur: str) -> str:
    """RG-09 : ce que la vérification d'un module précédent apprend à la génération suivante."""
    ws = load_workbook(classeur)["Cartes"]
    lignes = [dict(zip([c.value for c in ws[1]], [c.value for c in r])) for r in ws.iter_rows(min_row=2)]
    rejetees = [l for l in lignes if (l.get("Décision") or "").startswith("rejet")]
    acceptees = [l for l in lignes if (l.get("Décision") or "").startswith("accept")]
    if not rejetees and not acceptees:
        return ""
    texte = ["Leçons de la vérification du module précédent (même cours) :",
             f"{len(acceptees)} cartes acceptées, {len(rejetees)} rejetées."]
    if rejetees:
        texte.append("Cartes rejetées, avec leur motif et le commentaire de l'auteur — évite ces défauts :")
        for l in rejetees:
            com = f" ; commentaire : {l['Commentaire']}" if l.get("Commentaire") else ""
            texte.append(f"- [{l.get('Motif') or 'sans motif'}] {l['Question']} → {l['Réponse']}{com}")
    if acceptees:
        texte.append("Exemples de cartes acceptées — inspire-toi de leur forme :")
        for l in acceptees[:8]:
            texte.append(f"- {l['Question']} → {l['Réponse']}")
    return "\n".join(texte)


# ------------------------------------------------------------------ Doublons (DT-13)
VIDES = set("a an the of to in on for and or is are be by with what which how why does do it its this that as "
            "le la les un une des de du et ou est sont en au aux pour par avec que quoi quel quelle".split())


def mots(texte: str) -> set:
    t = unicodedata.normalize("NFD", texte.lower())
    t = "".join(c for c in t if unicodedata.category(c) != "Mn")
    return {m for m in re.findall(r"[a-z0-9]+", t) if m not in VIDES}


def ressemblance(a: str, b: str) -> float:
    """Part de mots communs (indice de Jaccard) entre deux questions mises en forme commune."""
    x, y = mots(a), mots(b)
    return len(x & y) / len(x | y) if x | y else 0.0


def main():
    p = argparse.ArgumentParser()
    p.add_argument("notebook")
    p.add_argument("version")
    p.add_argument("--plafond", type=int, default=30)
    p.add_argument("--appris", help="classeur vérifié d'un module précédent (RG-09)")
    p.add_argument("--seuil", type=float, default=0.6, help="seuil de ressemblance au-delà duquel une carte est écartée")
    a = p.parse_args()

    os.environ.setdefault("ANTHROPIC_API_KEY", Path("~/.config/strata/cle-anthropic").expanduser().read_text().strip())
    client = anthropic.Anthropic()

    nom = Path(a.notebook).stem
    sections = decouper(a.notebook)
    consigne = (ICI / "consignes" / f"{a.version}.md").read_text(encoding="utf-8")
    appris = lecons_des_rejets(a.appris) if a.appris else ""
    contenu = message_module(nom, sections, a.plafond, appris)

    debut = time.time()
    with client.beta.messages.stream(
        model=MODELE,
        max_tokens=64000,
        system=consigne,
        messages=[{"role": "user", "content": contenu}],
        thinking={"type": "adaptive"},
        output_config={"effort": "high", "format": {"type": "json_schema", "schema": SCHEMA}},
        betas=["server-side-fallback-2026-07-01"],
        fallbacks="default",
    ) as flux:
        reponse = flux.get_final_message()
    duree = time.time() - debut
    if reponse.stop_reason == "refusal":
        raise SystemExit(f"Refus du service : {reponse.stop_details}")
    if reponse.stop_reason == "max_tokens":
        raise SystemExit("Réponse coupée (max_tokens) : rien n'est écrit.")

    texte = next(b.text for b in reponse.content if b.type == "text")
    cartes = json.loads(texte)["cartes"]
    u = reponse.usage
    cout = u.input_tokens / 1e6 * PRIX["entree"] + u.output_tokens / 1e6 * PRIX["sortie"]

    # Contrôles automatiques : plafond, section existante, QCM bien formé.
    titres = {s.numero: s.titre for s in sections}
    anomalies = []
    for i, c in enumerate(cartes, 1):
        if c["section"] not in titres:
            anomalies.append(f"carte {i} : section {c['section']} inconnue")
        if c["type"] == "qcm" and (len(c["propositions"]) != 4 or c["reponse"] not in c["propositions"]):
            anomalies.append(f"carte {i} : QCM mal formé")
    if len(cartes) > a.plafond:
        anomalies.append(f"{len(cartes)} cartes pour un plafond de {a.plafond}")

    # Doublons : paires les plus proches ; une carte au-delà du seuil est écartée (la seconde de la paire).
    paires = sorted(((ressemblance(x["question"], y["question"]), i, j)
                     for (i, x), (j, y) in combinations(enumerate(cartes, 1), 2)), reverse=True)
    ecartees = {j for r, i, j in paires if r >= a.seuil}

    sortie = ICI / "sortie"
    sortie.mkdir(exist_ok=True)
    base = sortie / f"{nom}-{a.version}"
    base.with_suffix(".json").write_text(json.dumps(
        {"module": nom, "version": a.version, "modele": reponse.model, "duree_s": round(duree, 1),
         "jetons_entree": u.input_tokens, "jetons_sortie": u.output_tokens, "cout_dollars": round(cout, 3),
         "anomalies": anomalies, "ecartees": sorted(ecartees), "cartes": cartes}, ensure_ascii=False, indent=2),
        encoding="utf-8")
    ecrire_classeur(base.with_suffix(".xlsx"), cartes, sections, titres, paires[:20], ecartees)

    qcm = sum(c["type"] == "qcm" for c in cartes)
    print(f"{nom} / {a.version} : {len(cartes)} cartes ({qcm} QCM, {len(cartes) - qcm} questions ouvertes), "
          f"{len(ecartees)} écartées comme doublons ; modèle {reponse.model} ; {duree:.0f} s ; "
          f"{u.input_tokens} jetons envoyés, {u.output_tokens} reçus ; coût ≈ {cout:.2f} $")
    for x in anomalies:
        print("  anomalie :", x)
    print("Classeur :", base.with_suffix(".xlsx"))


def ecrire_classeur(chemin, cartes, sections, titres, paires, ecartees):
    wb = Workbook()
    ws = wb.active
    ws.title = "Cartes"
    entete = ["N°", "Section", "Type", "Question", "Réponse", "Propositions", "Décision", "Motif", "Commentaire"]
    ws.append(entete)
    for i, c in enumerate(cartes, 1):
        if i in ecartees:
            continue
        ws.append([i, f"{c['section']}. {titres.get(c['section'], '?')}", c["type"].replace("_", " "),
                   c["question"], c["reponse"], "\n".join(c["propositions"]), None, None, None])
    decision = DataValidation(type="list", formula1='"acceptée,rejetée"', allow_blank=True)
    motif = DataValidation(type="list", formula1='"' + ",".join(MOTIFS) + '"', allow_blank=True)
    ws.add_data_validation(decision)
    ws.add_data_validation(motif)
    decision.add(f"G2:G{ws.max_row}")
    motif.add(f"H2:H{ws.max_row}")
    for col, larg in zip("ABCDEFGHI", [5, 28, 14, 55, 55, 45, 12, 15, 35]):
        ws.column_dimensions[col].width = larg
    for ligne in ws.iter_rows(min_row=2):
        for c in ligne:
            c.alignment = Alignment(wrap_text=True, vertical="top")
    for c in ws[1]:
        c.font = Font(bold=True)
    ws.freeze_panes = "A2"

    wd = wb.create_sheet("Doublons")
    wd.append(["Ressemblance", "Carte A", "Question A", "Carte B", "Question B", "Écartée", "Vrai doublon ? (oui/non)"])
    for r, i, j in paires:
        wd.append([round(r, 2), i, cartes[i - 1]["question"], j, cartes[j - 1]["question"],
                   "oui" if j in ecartees else "", None])
    oui_non = DataValidation(type="list", formula1='"oui,non"', allow_blank=True)
    wd.add_data_validation(oui_non)
    oui_non.add(f"G2:G{wd.max_row}")
    for col, larg in zip("ABCDEFG", [12, 8, 60, 8, 60, 9, 14]):
        wd.column_dimensions[col].width = larg

    wsx = wb.create_sheet("Sections")
    wsx.append(["N°", "Titre", "Texte"])
    for s in sections:
        wsx.append([s.numero, s.titre, s.texte[:32000]])
    wsx.column_dimensions["B"].width = 40
    wsx.column_dimensions["C"].width = 120
    for ligne in wsx.iter_rows(min_row=2):
        for c in ligne:
            c.alignment = Alignment(wrap_text=True, vertical="top")
    wb.save(chemin)


if __name__ == "__main__":
    main()
