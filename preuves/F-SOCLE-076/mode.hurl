# F-SOCLE-076 (RG-SOCLE-133, X-014) : le mode de déploiement est donné par le déploiement ; la pile docker compose pose
# « compose » ; il est montré dans les informations système de chaque instance (hangar-status.deployment-mode). Le mode
# vm (installeur VM) est joué par le scénario exigences/X-014/setup-socle.py (F-SOCLE-077 à F-SOCLE-079).
# Vérification SOCLE X-012 à X-017 (2026-12-22).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/system-information/instances
HTTP 200
[Captures]
i1: jsonpath "$.items[0].id"
i2: jsonpath "$.items[1].id"
[Asserts]
jsonpath "$.items" count == 2

GET {{base}}/api/v1/system-information/instances/{{i1}}
HTTP 200
[Asserts]
jsonpath "$['hangar-status']['deployment-mode']" == "compose"

GET {{base}}/api/v1/system-information/instances/{{i2}}
HTTP 200
[Asserts]
jsonpath "$['hangar-status']['deployment-mode']" == "compose"

# Mode compose : Hangar ne gère pas le HTTPS (RG-SOCLE-138), conséquence du mode.
GET {{base}}/api/v1/system/https-certificate
HTTP 409
[Asserts]
jsonpath "$.code" == "https.not-managed"

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
