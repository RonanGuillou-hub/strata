"""Spike T-09 (jetable) : découpage d'un notebook en sections, selon les règles du spike T-07.

Une ligne Markdown qui commence par # ouvre une section (niveau = nombre de #) ; le code reste dans la section en cours ;
les sorties des cellules sont ignorées. Une section sans texte est écartée.
"""
import json
import re
from dataclasses import dataclass, field

TITRE = re.compile(r"^(#{1,6})\s+(.+?)\s*#*\s*$")


@dataclass
class Section:
    numero: int
    niveau: int
    titre: str
    lignes: list = field(default_factory=list)

    @property
    def texte(self) -> str:
        return "\n".join(self.lignes).strip()


def decouper(chemin: str) -> list[Section]:
    with open(chemin, encoding="utf-8") as f:
        notebook = json.load(f)
    sections = [Section(0, 0, "(début)")]
    for cellule in notebook["cells"]:
        source = cellule.get("source", "")
        texte = "".join(source) if isinstance(source, list) else source
        if cellule.get("cell_type") == "markdown":
            for ligne in texte.splitlines():
                titre = TITRE.match(ligne)
                if titre:
                    sections.append(Section(len(sections), len(titre.group(1)), titre.group(2)))
                else:
                    sections[-1].lignes.append(ligne)
        elif cellule.get("cell_type") == "code":
            sections[-1].lignes.append("```python\n" + texte + "\n```")
    gardees = [s for s in sections if s.texte]
    for i, s in enumerate(gardees, 1):
        s.numero = i
    return gardees


if __name__ == "__main__":
    import sys
    for s in decouper(sys.argv[1]):
        print(f"{s.numero:>2} {'  ' * s.niveau}[H{s.niveau}] {s.titre}  ({len(s.texte)} car.)")
