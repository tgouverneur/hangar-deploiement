# F-SECURITE-032 : écran LDAP, liste des annuaires (RG-SECURITE-107) : l'annuaire OpenLDAP de la démonstration paraît, avec
# son ordre et son adresse ; aucun mot de passe dans la liste ; quatre modèles. Sans session : 401 ; sans droit ldap:read : 403.
GET {{base}}/api/v1/security/ldap/servers
HTTP 401

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

GET {{base}}/api/v1/security/ldap/servers
HTTP 200
[Asserts]
jsonpath "$.items[?(@.name=='Demo directory')].url" includes "ldap://openldap:389/dc=example,dc=org"
jsonpath "$.items[?(@.name=='Demo directory')].order" count == 1
body not contains "authPassword"

GET {{base}}/api/v1/security/ldap/templates
HTTP 200
[Asserts]
jsonpath "$.items" count == 4

# alice (demo-dev, aucun droit ldap) : 403.
POST {{base}}/api/v1/session
{"username": "alice", "password": "demo-alice-2026"}
HTTP 200

GET {{base}}/api/v1/security/ldap/servers
HTTP 403

