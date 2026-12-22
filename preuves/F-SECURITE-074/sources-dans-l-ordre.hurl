# F-SECURITE-074, F-SECURITE-042 : cas C94 et C95 (RG-SECURITE-076, 067 ; Q-SECURITE-010). Un compte local « ldapdan »
# (rôle d'administration) porte le même identifiant que ldapdan de l'annuaire de la démonstration (groupe ldap-operators,
# sans rôle de correspondance). Royaumes : LDAP puis local. Avec le mot de passe de l'annuaire, par Basic comme par session,
# ldapdan est connecté par l'annuaire, avec ses seuls droits : la liste des utilisateurs lui est refusée (403), son compte
# est celui de l'annuaire. Avec le mot de passe local, l'annuaire refuse et le compte local connecte : administrateur. Un
# mot de passe que ni l'un ni l'autre n'accepte : 401 auth.bad-credentials. Compte local supprimé et royaumes de la
# démonstration remis à la fin (un passage interrompu est nettoyé au début).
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
  "password": "dan-local-c94-c95",
  "roles": ["hangar-admin"]
}
HTTP 201
[Asserts]
jsonpath "$.userId" == "ldapdan"

PUT {{base}}/api/v1/security/realms
X-XSRF-TOKEN: {{xsrf}}
{ "active": ["ldap", "local-authenticating", "user-token", "npm-token", "default-role"] }
HTTP 200
[Asserts]
jsonpath "$.active[0]" == "ldap"

# C94, Basic : vu par toutes les instances en 5 s au plus (X-002, D-009).
GET {{base}}/api/v1/session
[BasicAuth]
ldapdan: {{ldap_mot_de_passe}}
[Options]
delay: 5000
HTTP 200
[Asserts]
jsonpath "$.userId" == "ldapdan"
jsonpath "$.administrator" == false

GET {{base}}/api/v1/security/users?source=local
[BasicAuth]
ldapdan: {{ldap_mot_de_passe}}
HTTP 403

GET {{base}}/api/v1/security/users?source=local
[BasicAuth]
ldapdan: {{ldap_mot_de_passe}}
HTTP 403

GET {{base}}/api/v1/security/account
[BasicAuth]
ldapdan: {{ldap_mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.source" == "ldap"

# C94, session : la source qui a connecté est gardée avec la session, sur toute instance.
POST {{base}}/api/v1/session
{"username": "ldapdan", "password": "{{ldap_mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.userId" == "ldapdan"
jsonpath "$.administrator" == false
jsonpath "$.privileges" not includes "*"

GET {{base}}/api/v1/security/users?source=local
HTTP 403

GET {{base}}/api/v1/security/users?source=local
HTTP 403

GET {{base}}/api/v1/security/account
HTTP 200
[Asserts]
jsonpath "$.source" == "ldap"
jsonpath "$.email" == "ldapdan@example.org"

# C95 : le mot de passe local ; l'annuaire le refuse, le compte local l'accepte.
POST {{base}}/api/v1/session
{"username": "ldapdan", "password": "dan-local-c94-c95"}
HTTP 200
[Asserts]
jsonpath "$.userId" == "ldapdan"
jsonpath "$.administrator" == true

GET {{base}}/api/v1/security/users?source=local
HTTP 200

GET {{base}}/api/v1/security/account
HTTP 200
[Asserts]
jsonpath "$.source" == "local"
jsonpath "$.email" == "dan.local@example.org"

POST {{base}}/api/v1/session
{"username": "ldapdan", "password": "ni-l-un-ni-l-autre"}
HTTP 401
[Asserts]
jsonpath "$.code" == "auth.bad-credentials"

# Basic sans le cookie de session (une session du même identifiant serait gardée telle quelle : voir le rapport).
DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP *
[Asserts]
status >= 200
status <= 401

GET {{base}}/api/v1/security/users?source=local
[BasicAuth]
ldapdan: dan-local-c94-c95
HTTP 200

GET {{base}}/api/v1/session
[BasicAuth]
ldapdan: ni-l-un-ni-l-autre
HTTP 401

# Remise en état : royaumes de la démonstration, compte local supprimé.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200

PUT {{base}}/api/v1/security/realms
X-XSRF-TOKEN: {{xsrf}}
{ "active": ["local-authenticating", "ldap", "user-token", "npm-token", "default-role"] }
HTTP 200

DELETE {{base}}/api/v1/security/users/local/ldapdan
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

# Royaumes remis vus par toutes les instances avant la preuve suivante.
GET {{base}}/api/v1/session
[Options]
delay: 5000
HTTP 200
