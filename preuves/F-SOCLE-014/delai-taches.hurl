# F-SOCLE-014 (RG-SOCLE-035) : hangar.startup.task-delay-seconds vaut 0 par défaut sur chaque instance : les composants
# de la phase TASKS démarrent sans délai.
# Vérification SOCLE (rattrapage F, 2026-12-22).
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
jsonpath "$['hangar-properties']['hangar.startup.task-delay-seconds']" == "0"

GET {{base}}/api/v1/system-information/instances/{{i2}}
HTTP 200
[Asserts]
jsonpath "$['hangar-properties']['hangar.startup.task-delay-seconds']" == "0"

GET {{base}}/api/v1/lifecycle/phase
HTTP 200
[Asserts]
jsonpath "$.phase" == "TASKS"

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
