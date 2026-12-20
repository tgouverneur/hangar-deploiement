# F-ADMIN-010 : effacer la configuration du courriel : envoi coupé ; la configuration de la pile (Mailpit) est remise ensuite.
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
jsonpath "$.passwordSet" == false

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
