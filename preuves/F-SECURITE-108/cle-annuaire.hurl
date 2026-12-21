# F-SECURITE-108 : clés d'API (RG-SECURITE-128) d'une personne de l'annuaire, qui n'a pas de compte local : ldapdan fait
# « npm login » sur le dépôt npm de la démonstration avec son mot de passe LDAP ; la clé rendue l'identifie (npm whoami,
# sur deux requêtes : répartiteur sans affinité) ; « npm logout » la supprime : refusée ensuite (401).
PUT {{base}}/repository/npm-hosted-ex/-/user/org.couchdb.user:ldapdan
{"_id": "org.couchdb.user:ldapdan", "name": "ldapdan", "password": "{{ldap_mot_de_passe}}", "type": "user", "roles": []}
HTTP 201
[Captures]
cle: jsonpath "$.token"
[Asserts]
jsonpath "$.ok" == true
jsonpath "$.id" == "org.couchdb.user:ldapdan"

GET {{base}}/repository/npm-hosted-ex/-/whoami
Authorization: Bearer {{cle}}
HTTP 200
[Asserts]
jsonpath "$.username" == "ldapdan"

GET {{base}}/repository/npm-hosted-ex/-/whoami
Authorization: Bearer {{cle}}
HTTP 200
[Asserts]
jsonpath "$.username" == "ldapdan"

PUT {{base}}/repository/npm-hosted-ex/-/user/org.couchdb.user:ldapdan
{"_id": "org.couchdb.user:ldapdan", "name": "ldapdan", "password": "faux-mot-de-passe-de-preuve", "type": "user", "roles": []}
HTTP 401

DELETE {{base}}/repository/npm-hosted-ex/-/user/token/{{cle}}
Authorization: Bearer {{cle}}
HTTP 200

GET {{base}}/repository/npm-hosted-ex/-/whoami
Authorization: Bearer {{cle}}
HTTP 401
