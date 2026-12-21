# F-SOCLE-015 : rejouer une phase (RG-SOCLE-036, RG-SOCLE-037) par l'API du cycle de vie d'ADMIN (PUT /lifecycle/bounce) :
# CAPABILITIES rejouée sur l'instance qui répond, qui redescend juste avant puis remonte à sa phase courante (TASKS) et
# continue de servir ; phase inconnue refusée ; droit « * » exigé (alice, demo-dev : 403).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/lifecycle/phase
HTTP 200
[Asserts]
jsonpath "$.phase" == "TASKS"

PUT {{base}}/api/v1/lifecycle/bounce
X-XSRF-TOKEN: {{xsrf}}
{"phase": "CAPABILITIES"}
HTTP 200
[Captures]
instance: header "X-Hangar-Instance"
[Asserts]
jsonpath "$.phase" == "TASKS"
header "X-Hangar-Instance" exists

# Les deux instances servent toujours, à leur phase courante.
GET {{base}}/api/v1/lifecycle/phase
HTTP 200
[Asserts]
jsonpath "$.phase" == "TASKS"

GET {{base}}/api/v1/lifecycle/phase
HTTP 200
[Asserts]
jsonpath "$.phase" == "TASKS"

GET {{base}}/api/v1/session
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

PUT {{base}}/api/v1/lifecycle/bounce
X-XSRF-TOKEN: {{xsrf}}
{"phase": "NIMPORTE"}
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "phase"
jsonpath "$.errors[0].code" == "admin.lifecycle.phase.unknown"

POST {{base}}/api/v1/session
{"username": "alice", "password": "demo-alice-2026"}
HTTP 200
[Asserts]
jsonpath "$.userId" == "alice"

PUT {{base}}/api/v1/lifecycle/bounce
X-XSRF-TOKEN: {{xsrf}}
{"phase": "CAPABILITIES"}
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"
