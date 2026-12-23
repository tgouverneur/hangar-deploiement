"""Fichier des versions d'essai (X-017, RG-ADMIN-118, RG-ADMIN-119) pour exigences/X-014-ADMIN/setup-admin.py.

Serveur HTTP minimal (bibliothèque standard, aucun appel sortant), lancé sur le réseau interne de la pile sous le nom
« versions-essai ». Il sert les fichiers du dossier donné (GET /<nom>) et écrit chaque requête reçue (méthode, chemin,
chaîne de requête, en-têtes) en une ligne JSON dans <dossier>/journal.jsonl, que le scénario relit pour vérifier que
Hangar n'envoie rien (ni cookie, ni identifiant, ni paramètre ; User-Agent « Hangar »).

  python -I versions-essai.py <dossier> <port>
"""
import json
import os
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit

DOSSIER = sys.argv[1]


class Fichiers(BaseHTTPRequestHandler):
    server_version = "versions-essai"
    sys_version = ""

    def _noter(self):
        url = urlsplit(self.path)
        ligne = {"methode": self.command, "chemin": url.path, "requete": url.query,
                 "entetes": {k.lower(): v for k, v in self.headers.items()}}
        with open(os.path.join(DOSSIER, "journal.jsonl"), "a", encoding="utf-8") as f:
            f.write(json.dumps(ligne) + "\n")
        return url.path

    def _servir(self, corps_seul):
        chemin = self._noter()
        nom = os.path.basename(chemin)
        fichier = os.path.join(DOSSIER, nom)
        if not nom or nom == "journal.jsonl" or not os.path.isfile(fichier):
            self.send_response(404)
            self.send_header("Content-Length", "0")
            self.end_headers()
            return
        with open(fichier, "rb") as f:
            donnees = f.read()
        self.send_response(200)
        self.send_header("Content-Type", "text/html" if nom.endswith(".html") else "application/json")
        self.send_header("Content-Length", str(len(donnees)))
        self.end_headers()
        if corps_seul:
            self.wfile.write(donnees)

    def do_GET(self):  # noqa: N802
        self._servir(True)

    def do_HEAD(self):  # noqa: N802
        self._servir(False)

    def do_POST(self):  # noqa: N802
        self._noter()
        self.send_response(405)
        self.send_header("Content-Length", "0")
        self.end_headers()

    def log_message(self, *_):
        pass


ThreadingHTTPServer(("0.0.0.0", int(sys.argv[2])), Fichiers).serve_forever()
