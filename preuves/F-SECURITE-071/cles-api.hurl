# F-SECURITE-071, F-SECURITE-106 (RG-SECURITE-130, RG-SECURITE-131) : rechiffrement des clés d'API et des jetons
# utilisateur, tâche masquée. Itérations sous 1 : 400 ; algorithme autre que celui de Hangar : 400 ; sinon 202 et
# l'identifiant de la tâche ; la tâche n'est pas listée. alice (sans la permission totale) : 403.
# Jeton anti-CSRF : le cookie XSRF-TOKEN n'est posé qu'une fois par visiteur (pas à chaque connexion) : lu au début.
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/session
{"username": "alice", "password": "demo-alice-2026"}
HTTP 200

POST {{base}}/api/v1/security/api-keys/re-encryption
X-XSRF-TOKEN: {{xsrf}}
{}
HTTP 403

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200

POST {{base}}/api/v1/security/api-keys/re-encryption
X-XSRF-TOKEN: {{xsrf}}
{"iterations": 0}
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "iterations"
jsonpath "$.errors[0].code" == "value.number.min"
jsonpath "$.errors[0].message" == "1 or more"

POST {{base}}/api/v1/security/api-keys/re-encryption
X-XSRF-TOKEN: {{xsrf}}
{"algorithm": "PBKDF2WithHmacSHA1"}
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "algorithm"
jsonpath "$.errors[0].code" == "securite.api-keys.algorithm.unsupported"

# Une tâche précédente peut encore tourner (409) : la demande est refaite jusqu'à 202.
POST {{base}}/api/v1/security/api-keys/re-encryption
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 60
retry-interval: 1000
{"algorithm": "AES-256-GCM", "iterations": 10, "notifyEmail": "admin@example.org"}
HTTP 202
[Captures]
tache: jsonpath "$.taskId"
[Asserts]
jsonpath "$.taskId" matches "^[0-9a-f-]{36}$"

GET {{base}}/api/v1/task-kinds?size=100
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
body not contains "security.api-keys.re-encrypt"
