# F-ADMIN-011 : configuration initiale du courriel (RG-ADMIN-010) : tant que rien n'est enregistré, envoi coupé, localhost,
# port 25, expéditeur hangar@example.org, options TLS coupées, sans utilisateur ni mot de passe. Effacée (RG-ADMIN-009),
# la configuration redevient l'initiale ; celle de la démonstration (Mailpit) est remise à la fin.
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

DELETE {{base}}/api/v1/email
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/email
HTTP 200
[Asserts]
jsonpath "$.enabled" == false
jsonpath "$.host" == "localhost"
jsonpath "$.port" == 25
jsonpath "$.fromAddress" == "hangar@example.org"
jsonpath "$.username" == null
jsonpath "$.passwordSet" == false
jsonpath "$.startTlsEnabled" == false
jsonpath "$.startTlsRequired" == false
jsonpath "$.sslOnConnectEnabled" == false
jsonpath "$.sslCheckServerIdentityEnabled" == false
jsonpath "$.useTruststore" == false

# Lue par l'autre instance aussi (configuration en base, RG-ADMIN-012).
GET {{base}}/api/v1/email
HTTP 200
[Asserts]
jsonpath "$.host" == "localhost"
jsonpath "$.port" == 25

PUT {{base}}/api/v1/email
X-XSRF-TOKEN: {{xsrf}}
{
  "enabled": true, "host": "mailpit", "port": 1025, "fromAddress": "hangar@example.org", "subjectPrefix": "[Hangar]",
  "username": null, "password": null, "startTlsEnabled": false, "startTlsRequired": false, "sslOnConnectEnabled": false,
  "sslCheckServerIdentityEnabled": false, "useTruststore": false
}
HTTP 200
[Asserts]
jsonpath "$.enabled" == true
jsonpath "$.host" == "mailpit"
