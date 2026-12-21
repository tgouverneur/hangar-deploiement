# F-ADMIN-027, sans session (vérification ADMIN, rattrapage E, 2026-12-21) : ni création ni liste du webhook global « audit »,
# ni niveau de journal posé (401). Fichier à part : Hurl garde les cookies d'une session ouverte plus haut dans un même fichier.
POST {{base}}/api/v1/capabilities
Content-Type: application/json
{"typeId": "webhook.global", "properties": {"names": ["audit"], "url": "http://recepteur-webhooks:8080/f-admin-027-anonyme"}}
HTTP 401
[Asserts]
body not contains "recepteur-webhooks"

GET {{base}}/api/v1/capabilities
HTTP 401
[Asserts]
body not contains "recepteur-webhooks"

POST {{base}}/api/v1/log-levels
Content-Type: application/json
{"name": "com.example.preuve.anonyme", "level": "DEBUG"}
HTTP 401
