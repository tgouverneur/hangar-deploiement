# F-SECURITE-042 : authentification et droits par l'annuaire (RG-SECURITE-062, 093 ; royaume ldap actif dans la
# démonstration) : ldapuser se connecte avec le mot de passe de l'annuaire ; ses droits sont ceux de son groupe
# ldap-developers (rôle de correspondance : demo-deploy, recherche) ; il ne gère pas les utilisateurs (403) ; mauvais
# mot de passe : 401 ; utilisateur inconnu : 401. Par Basic aussi, sur deux requêtes (répartiteur sans affinité, X-002).
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/session
[BasicAuth]
ldapuser: faux-mot-de-passe-de-preuve
HTTP 401

POST {{base}}/api/v1/session
{"username": "ldapuser", "password": "faux-mot-de-passe-de-preuve"}
HTTP 401

POST {{base}}/api/v1/session
{"username": "personne-absente", "password": "faux-mot-de-passe-de-preuve"}
HTTP 401

POST {{base}}/api/v1/session
{"username": "ldapuser", "password": "{{ldap_mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
jsonpath "$.userId" == "ldapuser"
jsonpath "$.administrator" == false

GET {{base}}/api/v1/session
HTTP 200
[Asserts]
jsonpath "$.userId" == "ldapuser"

GET {{base}}/api/v1/security/users?source=local
HTTP 403

GET {{base}}/api/v1/session
[BasicAuth]
ldapdan: {{ldap_mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.userId" == "ldapdan"

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

GET {{base}}/api/v1/security/users/ldap/ldapuser
HTTP 200
[Asserts]
jsonpath "$.source" == "ldap"
jsonpath "$.externalRoles" includes "ldap-developers"
jsonpath "$.email" == "ldapuser@example.org"
