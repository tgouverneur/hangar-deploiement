# F-SECURITE-099 : configuration des royaumes enregistrée : relue telle qu'enregistrée ; remise ensuite à celle de la démonstration.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

PUT {{base}}/api/v1/security/realms
X-XSRF-TOKEN: {{xsrf}}
{
  "active": ["local-authenticating"]
}
HTTP 200
[Asserts]
jsonpath "$.active[0]" == "local-authenticating"

GET {{base}}/api/v1/security/realms
HTTP 200
[Asserts]
jsonpath "$.active" count == 1

# Remis à l'état de la démonstration (local, LDAP, user-token, rôle par défaut) : les preuves des jetons et de LDAP en dépendent.
PUT {{base}}/api/v1/security/realms
X-XSRF-TOKEN: {{xsrf}}
{
  "active": ["local-authenticating", "ldap", "user-token", "npm-token", "default-role"]
}
HTTP 200
[Asserts]
jsonpath "$.active" count == 4
