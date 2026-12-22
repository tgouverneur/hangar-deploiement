# F-SECURITE-102 (RG-SECURITE-124, 125 ; RG-TRAITEMENTS-002) : la tâche masquée « rechiffrer les secrets avec la clé donnée »,
# soumise par l'opération de rechiffrement (clé k1, active dans le fichier de clés de la pile) : 202 et l'identifiant de la
# tâche ; elle n'apparaît ni dans la liste des tâches ni parmi les types créables ; une fois finie, une nouvelle demande est
# acceptée (202 ; 409 tant qu'elle existe) ; ensuite, chaque instance dit « All secrets use the same key. ».
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.administrator" == true

# Une tâche de rechiffrement d'une autre preuve peut encore exister (409) : redemandé jusqu'à 202.
POST {{base}}/api/v1/security/secrets/re-encryption
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 120
retry-interval: 1000
{"keyId": "k1"}
HTTP 202
[Captures]
tache: jsonpath "$.taskId"
[Asserts]
jsonpath "$.taskId" matches "^[0-9a-f-]{36}$"

GET {{base}}/api/v1/tasks?size=100
HTTP 200
[Asserts]
body not contains "{{tache}}"

GET {{base}}/api/v1/task-kinds?size=100
HTTP 200
[Asserts]
body not contains "secrets.re-encryption"

POST {{base}}/api/v1/security/secrets/re-encryption
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 120
retry-interval: 1000
{"keyId": "k1"}
HTTP 202
[Asserts]
jsonpath "$.taskId" != "{{tache}}"

GET {{base}}/api/v1/instances
HTTP 200
[Captures]
i1: jsonpath "$.items[0].id"
i2: jsonpath "$.items[1].id"
[Asserts]
jsonpath "$.items" count == 2

# Contrôles republiés toutes les 15 s par chaque instance.
GET {{base}}/api/v1/health/{{i1}}
[Options]
retry: 60
retry-interval: 2000
HTTP 200
[Asserts]
jsonpath "$.checks[?(@.name=='Re-encryption')].message" nth 0 == "All secrets use the same key."

GET {{base}}/api/v1/health/{{i2}}
[Options]
retry: 60
retry-interval: 2000
HTTP 200
[Asserts]
jsonpath "$.checks[?(@.name=='Re-encryption')].message" nth 0 == "All secrets use the same key."
