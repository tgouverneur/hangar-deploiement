# F-DEPOTS-126, sans session (vérification DEPOTS, rattrapage E, 2026-12-21) : ni création, ni lecture, ni liste du webhook
# global « repository » (401). Fichier à part : Hurl garde les cookies d'une session ouverte plus haut dans un même fichier.
POST {{base}}/api/v1/capabilities
Content-Type: application/json
{"typeId": "webhook.global", "properties": {"names": ["repository"], "url": "http://recepteur-webhooks:8080/f-depots-126-anonyme"}}
HTTP 401
[Asserts]
body not contains "recepteur-webhooks"

GET {{base}}/api/v1/capabilities
HTTP 401
[Asserts]
body not contains "recepteur-webhooks"
