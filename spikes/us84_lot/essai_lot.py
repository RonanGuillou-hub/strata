"""Essai réel d'US-84 (CA-6) : générer les cartes d'un module par le service par lot d'Anthropic ou de Mistral, relever
délai et coût.

La demande (consigne, motifs, sections, schéma) est bâtie par le code de l'application et lue dans un fichier JSON
({system, message, schema}). Mêmes réglages que la génération de l'application (service_ia.dart), sans flux (un lot
n'en a pas) :
- Claude : Sonnet 5.5, réflexion adaptative, effort élevé, sortie structurée, 64 000 jetons au plus, sans repli ;
- Mistral : Large (modèle par défaut), sans effort indiqué, sortie structurée stricte, 32 000 jetons au plus.

    python essai_lot.py envoyer claude|mistral demande.json dossier/   # crée le lot, garde son identifiant et l'heure
    python essai_lot.py suivre dossier/                                # où il en est ; une fois fini, cartes et coût

Clés lues dans ~/.cle-claude-essai et ~/.config/strata/cle-mistral, jamais affichées.
"""

import json
import sys
import time
import urllib.request
from datetime import datetime
from pathlib import Path

SERVICES = {
    "claude": {
        "url": "https://api.anthropic.com/v1/messages/batches",
        "cle": "~/.cle-claude-essai",
        "modele": "claude-sonnet-5-5",
        # Dollars par million de jetons, prix normal (modeles_ia.dart) ; le lot en coûte la moitié.
        "prix": (2.0, 10.0),
    },
    "mistral": {
        "url": "https://api.mistral.ai/v1/batch/jobs",
        "cle": "~/.config/strata/cle-mistral",
        "modele": "mistral-large-latest",
        # Estimation du prototype T-09, à vérifier sur mistral.ai/pricing (l'application n'a pas ce prix).
        "prix": (1.36, 4.18),
    },
}


def appeler(service, methode, url, corps=None):
    cle = Path(SERVICES[service]["cle"]).expanduser().read_text().strip()
    entetes = {"content-type": "application/json"}
    if service == "claude":
        entetes |= {"x-api-key": cle, "anthropic-version": "2023-06-01"}
    else:
        entetes |= {"authorization": f"Bearer {cle}"}
    demande = urllib.request.Request(
        url, method=methode, data=None if corps is None else json.dumps(corps).encode(), headers=entetes
    )
    try:
        with urllib.request.urlopen(demande, timeout=120) as r:
            return r.read().decode()
    except urllib.error.HTTPError as e:
        sys.exit(f"Statut {e.code} : {e.read().decode()[:500]}")


def envoyer(service, fichier, dossier):
    d = json.loads(Path(fichier).read_text())
    s = SERVICES[service]
    if service == "claude":
        params = {
            "model": s["modele"],
            "max_tokens": 64000,
            "system": d["system"],
            "messages": [{"role": "user", "content": d["message"]}],
            "thinking": {"type": "adaptive"},
            "output_config": {"effort": "high", "format": {"type": "json_schema", "schema": d["schema"]}},
        }
        corps = {"requests": [{"custom_id": "module-1", "params": params}]}
    else:
        body = {
            "max_tokens": 32000,
            "messages": [{"role": "system", "content": d["system"]}, {"role": "user", "content": d["message"]}],
            "response_format": {
                "type": "json_schema",
                "json_schema": {"name": "cartes", "schema": d["schema"], "strict": True},
            },
        }
        corps = {
            "endpoint": "/v1/chat/completions",
            "model": s["modele"],
            "requests": [{"custom_id": "module-1", "body": body}],
        }
    lot = json.loads(appeler(service, "POST", s["url"], corps))
    dossier = Path(dossier)
    dossier.mkdir(parents=True, exist_ok=True)
    (dossier / "lot.json").write_text(json.dumps({"service": service, "id": lot["id"], "envoye": time.time()}))
    etat = lot.get("processing_status") or lot.get("status")
    print(f"Lot {lot['id']} envoyé à {datetime.now().strftime('%H:%M:%S')}, état : {etat}")


def suivre(dossier):
    dossier = Path(dossier)
    suivi = json.loads((dossier / "lot.json").read_text())
    service = suivi.get("service", "claude")
    s = SERVICES[service]
    lot = json.loads(appeler(service, "GET", f"{s['url']}/{suivi['id']}"))
    ecoule = (time.time() - suivi["envoye"]) / 60
    if service == "claude":
        etat, fini = lot["processing_status"], lot["processing_status"] == "ended"
    else:
        etat = lot["status"]
        fini = etat in ("SUCCESS", "FAILED", "TIMEOUT_EXCEEDED", "CANCELLED")
    print(f"État : {etat}, {ecoule:.1f} min depuis l'envoi")
    if not fini:
        return

    if service == "claude":
        ligne = json.loads(appeler(service, "GET", lot["results_url"]).strip().splitlines()[0])
        res = ligne["result"]
        if res["type"] != "succeeded":
            sys.exit(f"Échec : {res}")
        msg = res["message"]
        texte = next(b["text"] for b in msg["content"] if b["type"] == "text")
        lus, ecrits, arret = msg["usage"]["input_tokens"], msg["usage"]["output_tokens"], msg["stop_reason"]
        fin = datetime.fromisoformat(lot["ended_at"].replace("Z", "+00:00")).timestamp()
    else:
        if not lot.get("output_file"):
            sys.exit(f"Pas de résultat : {lot.get('errors')}")
        ligne = json.loads(appeler(service, "GET", f"https://api.mistral.ai/v1/files/{lot['output_file']}/content")
                           .strip().splitlines()[0])
        if ligne["response"]["status_code"] != 200:
            sys.exit(f"Échec : {ligne}")
        corps = ligne["response"]["body"]
        choix = corps["choices"][0]
        contenu = choix["message"]["content"]
        # Large réfléchit : son contenu peut être une liste de blocs (réflexion, puis texte).
        texte = contenu if isinstance(contenu, str) else "".join(b.get("text", "") for b in contenu if b.get("type") == "text")
        lus, ecrits, arret = corps["usage"]["prompt_tokens"], corps["usage"]["completion_tokens"], choix["finish_reason"]
        fin = lot["completed_at"]
        fin = fin / 1000 if fin > 1e11 else fin

    (dossier / "resultat.json").write_text(json.dumps(ligne, ensure_ascii=False, indent=1))
    cartes = json.loads(texte)["cartes"]
    (dossier / "cartes.json").write_text(json.dumps(cartes, ensure_ascii=False, indent=1))
    pe, ps = s["prix"]
    normal = (lus * pe + ecrits * ps) / 1e6
    print(
        f"Fini en {(fin - suivi['envoye']) / 60:.1f} min ; {len(cartes)} cartes, arrêt : {arret}\n"
        f"Jetons : {lus} lus, {ecrits} écrits\n"
        f"Coût : {normal / 2:.4f} $ par lot, au lieu de {normal:.4f} $ en direct"
    )


if __name__ == "__main__":
    if sys.argv[1] == "envoyer":
        envoyer(sys.argv[2], sys.argv[3], sys.argv[4])
    else:
        suivre(sys.argv[2])
