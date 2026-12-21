# F-SECURITE-015 : chercher les rôles d'une source externe (RG-SECURITE-031) : les groupes de l'annuaire OpenLDAP de la
# pile, filtrés par le texte cherché ; source inconnue : 404 ; alice (sans roles:read) : 403.
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

GET {{base}}/api/v1/security/user-sources/ldap/roles?q=ldap
HTTP 200
[Asserts]
jsonpath "$.items[*].id" includes "ldap-developers"
jsonpath "$.items[*].id" includes "ldap-operators"

GET {{base}}/api/v1/security/user-sources/ldap/roles?q=operators
HTTP 200
[Asserts]
jsonpath "$.items[*].id" includes "ldap-operators"
jsonpath "$.items[*].id" not includes "ldap-developers"

GET {{base}}/api/v1/security/user-sources/inconnue/roles?q=ldap
HTTP 404

POST {{base}}/api/v1/session
{"username": "alice", "password": "demo-alice-2026"}
HTTP 200

GET {{base}}/api/v1/security/user-sources/ldap/roles?q=ldap
HTTP 403
