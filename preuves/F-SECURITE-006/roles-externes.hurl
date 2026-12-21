# F-SECURITE-006 : rôles locaux d'un utilisateur de l'annuaire (RG-SECURITE-013, 093) : ldapdan (groupe ldap-operators,
# sans rôle de correspondance) reçoit demo-dev : il le garde en plus de ses rôles externes, et le perd quand la liste est
# vidée ; rôle inconnu : 400 ; utilisateur absent de l'annuaire : 404 ; alice (sans users:update) : 403.
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

PUT {{base}}/api/v1/security/users/ldap/ldapdan/roles
X-XSRF-TOKEN: {{xsrf}}
{"roles": ["demo-dev"]}
HTTP 200
[Asserts]
jsonpath "$.userId" == "ldapdan"
jsonpath "$.source" == "ldap"
jsonpath "$.roles" includes "demo-dev"
jsonpath "$.externalRoles" includes "ldap-operators"

GET {{base}}/api/v1/security/users/ldap/ldapdan
HTTP 200
[Asserts]
jsonpath "$.roles" includes "demo-dev"

PUT {{base}}/api/v1/security/users/ldap/ldapdan/roles
X-XSRF-TOKEN: {{xsrf}}
{"roles": ["role-inconnu-de-preuve"]}
HTTP 400

PUT {{base}}/api/v1/security/users/ldap/personne-absente/roles
X-XSRF-TOKEN: {{xsrf}}
{"roles": ["demo-dev"]}
HTTP 404

POST {{base}}/api/v1/session
{"username": "alice", "password": "demo-alice-2026"}
HTTP 200

PUT {{base}}/api/v1/security/users/ldap/ldapdan/roles
X-XSRF-TOKEN: {{xsrf}}
{"roles": []}
HTTP 403

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

PUT {{base}}/api/v1/security/users/ldap/ldapdan/roles
X-XSRF-TOKEN: {{xsrf}}
{"roles": []}
HTTP 200
[Asserts]
jsonpath "$.roles" not includes "demo-dev"

GET {{base}}/api/v1/security/users/ldap/ldapdan
HTTP 200
[Asserts]
jsonpath "$.roles" not includes "demo-dev"
