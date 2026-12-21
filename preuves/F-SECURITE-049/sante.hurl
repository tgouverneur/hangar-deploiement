# F-SECURITE-049 : contrôle d'état « Default role » (RG-SECURITE-070), sur chaque instance : sain, « Default role:
# demo-signed-in. » (rôle par défaut de la démonstration, royaume default-role en usage). alice (sans metrics:read) : 403.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

GET {{base}}/api/v1/health
HTTP 200
[Captures]
i1: jsonpath "$.items[0].instance.id"
i2: jsonpath "$.items[1].instance.id"
[Asserts]
jsonpath "$.items" count == 2

GET {{base}}/api/v1/health/{{i1}}
HTTP 200
[Asserts]
jsonpath "$.checks[?(@.name=='Default role')].healthy" includes true
jsonpath "$.checks[?(@.name=='Default role')].message" includes "Default role: demo-signed-in."

GET {{base}}/api/v1/health/{{i2}}
HTTP 200
[Asserts]
jsonpath "$.checks[?(@.name=='Default role')].healthy" includes true
jsonpath "$.checks[?(@.name=='Default role')].message" includes "Default role: demo-signed-in."

POST {{base}}/api/v1/session
{"username": "alice", "password": "demo-alice-2026"}
HTTP 200

GET {{base}}/api/v1/health/{{i1}}
HTTP 403
