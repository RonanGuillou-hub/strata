"""Essai d'US-97 (CA-8) : tirer des cartes d'un cours de langue en photos.

    uv run --with pillow python essai.py transcrire photo.jpg dossier/   # 1 appel : la photo en Markdown
    uv run python essai.py generer dossier/                              # 1 appel : les cartes
--plafond=N : le réglage « cartes par module » du cours (30 au départ, comme dans l'application).
Sans --payer, rien n'est envoyé : la demande est bâtie et mesurée. Clé lue dans ~/.cle-claude-essai, jamais affichée.
"""
import base64, io, json, re, sys, urllib.error, urllib.request
from pathlib import Path

ICI = Path(__file__).parent
MODELE, PRIX = "claude-sonnet-5-5", (2.0, 10.0)  # dollars par million de jetons (modeles_ia.dart)
TYPES = ["trou", "qcm", "traduction", "question_ouverte"]
T, L = {"type": "string"}, {"type": "array", "items": {"type": "string"}}
CHAMPS = {"section": {"type": "integer"}, "type": {"type": "string", "enum": TYPES},
          "palier": {"type": "string", "enum": ["simple", "intermédiaire", "expert"]},
          "question": T, "indice": T, "propositions": L, "reponse": T, "autres_reponses": L, "explication": T, "phrase": T}


def objet(champs):
    return {"type": "object", "properties": champs, "required": list(champs), "additionalProperties": False}


def appeler(corps, nom, dossier, payer):
    if not payer:
        print(f"{nom} : demande prête, rien n'est envoyé ({len(json.dumps(corps, ensure_ascii=False))} caractères).")
        return None
    cle = Path("~/.cle-claude-essai").expanduser().read_text().strip()
    demande = urllib.request.Request(
        "https://api.anthropic.com/v1/messages", data=json.dumps({"model": MODELE, **corps}).encode(),
        headers={"content-type": "application/json", "x-api-key": cle, "anthropic-version": "2023-06-01"})
    try:
        with urllib.request.urlopen(demande, timeout=600) as r:
            rep = json.load(r)
    except urllib.error.HTTPError as e:
        sys.exit(f"Statut {e.code} : {e.read().decode()[:500]}")
    (dossier / f"{nom}-brut.json").write_text(json.dumps(rep, ensure_ascii=False, indent=1))
    u = rep["usage"]
    cout = (u["input_tokens"] * PRIX[0] + u["output_tokens"] * PRIX[1]) / 1e6
    print(f"{nom} : {u['input_tokens']} lus, {u['output_tokens']} écrits, {cout:.3f} $, fin : {rep['stop_reason']}")
    return "".join(b["text"] for b in rep["content"] if b["type"] == "text")


def transcrire(photo, dossier, payer):
    from PIL import Image, ImageOps
    image = ImageOps.exif_transpose(Image.open(photo)).convert("RGB")
    image.thumbnail((1568, 1568))
    tampon = io.BytesIO()
    image.save(tampon, "JPEG", quality=85)
    source = (ICI / "../../lib/regles/transcription.dart").read_text()  # la consigne de l'application, telle quelle
    consigne = re.search(r"const consigneTranscription = '''\n(.*?)''';", source, re.S)[1].replace("\\$", "$")
    texte = appeler({
        "max_tokens": 8000, "system": consigne, "thinking": {"type": "adaptive"}, "output_config": {"effort": "low"},
        "messages": [{"role": "user", "content": [
            {"type": "image", "source": {"type": "base64", "media_type": "image/jpeg",
                                         "data": base64.b64encode(tampon.getvalue()).decode()}},
            {"type": "text", "text": "Transcris cette page."}]}]}, "transcription", dossier, payer)
    if texte:
        (dossier / "cours.md").write_text(texte)


def generer(dossier, payer, plafond):
    cours = (dossier / "cours.md").read_text()
    morceaux = [m.strip() for m in re.split(r"(?m)^(?=#{1,3} )", cours) if m.strip()]
    sections = "\n\n".join(f'<section numero="{i}">\n{m}\n</section>' for i, m in enumerate(morceaux, 1))
    message = ("Langue apprise : anglais. Votre langue : français. Niveau : B2.\n"
               f"Types voulus : {', '.join(TYPES)}.\nPlafond : {plafond} cartes au plus.\n\n<cours>\n{sections}\n</cours>")
    schema = objet({"cartes": {"type": "array", "items": objet(CHAMPS)}})
    texte = appeler({
        "max_tokens": 20000, "system": (ICI / "consigne.md").read_text(), "thinking": {"type": "adaptive"},
        "output_config": {"effort": "medium", "format": {"type": "json_schema", "schema": schema}},
        "messages": [{"role": "user", "content": message}]}, "cartes", dossier, payer)
    if texte:
        (dossier / "cartes.json").write_text(json.dumps(json.loads(texte), ensure_ascii=False, indent=1))


if __name__ == "__main__":
    payer = "--payer" in sys.argv
    plafond = next((int(a[10:]) for a in sys.argv if a.startswith("--plafond=")), 30)
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    dossier = Path(args[-1])
    dossier.mkdir(parents=True, exist_ok=True)
    transcrire(args[1], dossier, payer) if args[0] == "transcrire" else generer(dossier, payer, plafond)
