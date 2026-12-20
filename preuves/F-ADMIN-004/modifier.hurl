# F-ADMIN-004 : enregistrer la configuration du courriel (voir aussi l'écran F-ADMIN-003) ; même scénario que F-ADMIN-008.
# le mot de passe enregistré est gardé masqué. Configuration de la pile (Mailpit) remise à la fin.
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
PUT {{base}}/api/v1/email
X-XSRF-TOKEN: {{xsrf}}
{
  "enabled": true, "host": "mailpit", "port": 70000, "fromAddress": "hangar@example.org", "subjectPrefix": "[Hangar]",
  "username": null, "password": null, "startTlsEnabled": false, "startTlsRequired": false, "sslOnConnectEnabled": false,
  "sslCheckServerIdentityEnabled": false, "useTruststore": false
}
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "port"

PUT {{base}}/api/v1/email
X-XSRF-TOKEN: {{xsrf}}
{
  "enabled": true, "host": "mailpit", "port": 1025, "fromAddress": "preuve@example.org", "subjectPrefix": "[Preuve]",
  "username": "preuve", "password": "preuve-secret", "startTlsEnabled": false, "startTlsRequired": false, "sslOnConnectEnabled": false,
  "sslCheckServerIdentityEnabled": false, "useTruststore": false
}
HTTP 200
[Asserts]
jsonpath "$.fromAddress" == "preuve@example.org"
jsonpath "$.password" == null
jsonpath "$.passwordSet" == true

GET {{base}}/api/v1/email
HTTP 200
[Asserts]
jsonpath "$.subjectPrefix" == "[Preuve]"
jsonpath "$.username" == "preuve"
body not contains "preuve-secret"

PUT {{base}}/api/v1/email
X-XSRF-TOKEN: {{xsrf}}
{
  "enabled": true, "host": "mailpit", "port": 1025, "fromAddress": "hangar@example.org", "subjectPrefix": "[Hangar]",
  "username": null, "password": "", "startTlsEnabled": false, "startTlsRequired": false, "sslOnConnectEnabled": false,
  "sslCheckServerIdentityEnabled": false, "useTruststore": false
}
HTTP 200
[Asserts]
jsonpath "$.fromAddress" == "hangar@example.org"
jsonpath "$.passwordSet" == false
