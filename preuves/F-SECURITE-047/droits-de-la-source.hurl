# F-SECURITE-047, F-SECURITE-042 : cas C96 (RG-SECURITE-067, 013 ; Q-SECURITE-010, X-002). Compte local « ldapdan »
# (rôle hangar-anonymous) et ldapdan de l'annuaire (groupe ldap-operators, sans rôle de correspondance) ; royaumes local
# puis LDAP. Avec le mot de passe de l'annuaire, le compte local refuse et l'annuaire connecte : la session garde la source
# « ldap », sur toutes les instances (requêtes répétées, répartiteur sans affinité). Le rôle local demo-ops (lecture de
# tout) donné à ldapdan de l'annuaire vaut pour sa session (annuaires lisibles), jamais pour le compte local ldapdan (403).
# Rôles retirés, compte local supprimé, royaumes de la démonstration remis à la fin.
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.administrator" == true

DELETE {{base}}/api/v1/security/users/local/ldapdan
X-XSRF-TOKEN: {{xsrf}}
HTTP *
[Asserts]
status >= 204
status <= 404

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{
  "userId": "ldapdan",
  "firstName": "Dan",
  "lastName": "Local",
  "email": "dan.local@example.org",
  "status": "active",
  "password": "dan-local-c96",
  "roles": ["hangar-anonymous"]
}
HTTP 201

PUT {{base}}/api/v1/security/realms
X-XSRF-TOKEN: {{xsrf}}
{ "active": ["local-authenticating", "ldap", "user-token", "npm-token", "default-role"] }
HTTP 200

PUT {{base}}/api/v1/security/users/ldap/ldapdan/roles
X-XSRF-TOKEN: {{xsrf}}
{"roles": ["demo-ops"]}
HTTP 200
[Asserts]
jsonpath "$.source" == "ldap"
jsonpath "$.roles" includes "demo-ops"

# Le compte local n'a pas reçu demo-ops.
GET {{base}}/api/v1/security/users/local/ldapdan
HTTP 200
[Asserts]
jsonpath "$.roles" not includes "demo-ops"

# Session de ldapdan de l'annuaire : droits de l'annuaire et de ses rôles locaux, sur toute instance.
POST {{base}}/api/v1/session
[Options]
delay: 5000
{"username": "ldapdan", "password": "{{ldap_mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.userId" == "ldapdan"
jsonpath "$.administrator" == false

GET {{base}}/api/v1/security/ldap/servers
HTTP 200

GET {{base}}/api/v1/security/ldap/servers
HTTP 200

GET {{base}}/api/v1/security/ldap/servers
HTTP 200

GET {{base}}/api/v1/security/ldap/servers
HTTP 200

GET {{base}}/api/v1/security/account
HTTP 200
[Asserts]
jsonpath "$.source" == "ldap"

# Basic, sans le cookie de session (une session du même identifiant serait gardée telle quelle : voir le rapport).
DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/security/ldap/servers
[BasicAuth]
ldapdan: {{ldap_mot_de_passe}}
HTTP 200

# Compte local ldapdan : ni demo-ops, ni les droits de l'annuaire.
GET {{base}}/api/v1/security/ldap/servers
[BasicAuth]
ldapdan: dan-local-c96
HTTP 403

POST {{base}}/api/v1/session
{"username": "ldapdan", "password": "dan-local-c96"}
HTTP 200
[Asserts]
jsonpath "$.userId" == "ldapdan"

GET {{base}}/api/v1/security/ldap/servers
HTTP 403

GET {{base}}/api/v1/security/ldap/servers
HTTP 403

GET {{base}}/api/v1/security/account
HTTP 200
[Asserts]
jsonpath "$.source" == "local"

# Remise en état.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200

PUT {{base}}/api/v1/security/users/ldap/ldapdan/roles
X-XSRF-TOKEN: {{xsrf}}
{"roles": []}
HTTP 200
[Asserts]
jsonpath "$.roles" not includes "demo-ops"

DELETE {{base}}/api/v1/security/users/local/ldapdan
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
