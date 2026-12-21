"""Récepteur de webhooks local (D-027) : enregistre les appels que Hangar lui envoie et les rend lisibles aux preuves.

Aucune sortie : ce programme ne fait qu'écouter (bibliothèque standard de Python, aucun appel sortant).

  <méthode> /<chemin quelconque>     appel enregistré, réponse 200 {"recu": <numéro>}
  <méthode> /echec/<code>/<suite>    appel enregistré, réponse <code> (100-599) : essai d'un envoi refusé
  GET    /_appels[?chemin=<début>]   journal des appels reçus (JSON, le plus ancien d'abord), filtré sur le début du chemin
  DELETE /_appels                    vide le journal
  GET    /_sante                     200 « ok »

Le journal est en mémoire (perdu au redémarrage), borné aux 1000 derniers appels ; un corps est gardé jusqu'à 1 Mio.
Chaque appel : numero, recu (UTC ISO 8601), methode, chemin, requete (chaîne de requête), entetes, corps (texte UTF-8,
caractères illisibles remplacés), json (le corps lu en JSON, ou null).
"""
import json
import sys
import threading
from collections import deque
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit

MAX_APPELS = 1000
MAX_CORPS = 1024 * 1024

_appels = deque(maxlen=MAX_APPELS)
_verrou = threading.Lock()
_numero = 0


class Recepteur(BaseHTTPRequestHandler):
    server_version = "recepteur-webhooks"
    sys_version = ""
    protocol_version = "HTTP/1.1"

    def _repondre(self, code, corps, type_="application/json"):
        donnees = corps.encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", type_ + "; charset=utf-8")
        self.send_header("Content-Length", str(len(donnees)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(donnees)

    def _corps(self):
        longueur = int(self.headers.get("Content-Length") or 0)
        brut = self.rfile.read(longueur) if longueur > 0 else b""
        return brut[:MAX_CORPS]

    def _traiter(self):
        global _numero
        url = urlsplit(self.path)
        if url.path == "/_sante":
            return self._repondre(200, "ok", "text/plain")
        if url.path == "/_appels":
            if self.command == "GET":
                debut = parse_qs(url.query).get("chemin", [""])[0]
                with _verrou:
                    liste = [a for a in _appels if a["chemin"].startswith(debut)]
                return self._repondre(200, json.dumps(liste, ensure_ascii=False))
            if self.command == "DELETE":
                with _verrou:
                    _appels.clear()
                return self._repondre(204, "")
            return self._repondre(405, json.dumps({"erreur": "GET ou DELETE"}))
        corps = self._corps()
        texte = corps.decode("utf-8", errors="replace")
        try:
            lu = json.loads(texte) if texte.strip() else None
        except ValueError:
            lu = None
        code = 200
        morceaux = url.path.split("/")
        if len(morceaux) > 2 and morceaux[1] == "echec" and morceaux[2].isdigit() and 100 <= int(morceaux[2]) <= 599:
            code = int(morceaux[2])
        with _verrou:
            _numero += 1
            numero = _numero
            _appels.append({
                "numero": numero,
                "recu": datetime.now(timezone.utc).isoformat(timespec="milliseconds"),
                "methode": self.command,
                "chemin": url.path,
                "requete": url.query,
                "entetes": {k: v for k, v in self.headers.items()},
                "corps": texte,
                "json": lu,
            })
        sys.stderr.write(f"appel {numero} : {self.command} {url.path} -> {code}\n")
        return self._repondre(code, json.dumps({"recu": numero}))

    do_GET = do_POST = do_PUT = do_PATCH = do_DELETE = do_HEAD = do_OPTIONS = _traiter

    def log_message(self, format, *args):  # noqa: A002 (signature imposée)
        pass


def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8080
    serveur = ThreadingHTTPServer(("0.0.0.0", port), Recepteur)
    sys.stderr.write(f"récepteur de webhooks à l'écoute sur le port {port}\n")
    serveur.serve_forever()


if __name__ == "__main__":
    main()
