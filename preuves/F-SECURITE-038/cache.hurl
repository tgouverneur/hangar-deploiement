# F-SECURITE-038 : vider le cache des annuaires (RG-SECURITE-112, 093), pour toute la grappe : alice (sans ldap:delete) :
# 403 ; administrateur : 204 ; ldapuser se connecte ensuite (lu de nouveau dans l'annuaire), sur chaque instance.
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/session
{"username": "alice", "password": "demo-alice-2026"}
HTTP 200

DELETE {{base}}/api/v1/security/ldap/cache
X-XSRF-TOKEN: {{xsrf}}
HTTP 403

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

DELETE {{base}}/api/v1/security/ldap/cache
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/security/users/ldap/ldapuser
HTTP 200
[Asserts]
jsonpath "$.userId" == "ldapuser"
jsonpath "$.source" == "ldap"

GET {{base}}/api/v1/session
[BasicAuth]
ldapuser: {{ldap_mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.userId" == "ldapuser"

GET {{base}}/api/v1/session
[BasicAuth]
ldapuser: {{ldap_mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.userId" == "ldapuser"
