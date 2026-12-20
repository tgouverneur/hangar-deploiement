# F-ADMIN-009 : API, vérifier la configuration du courriel : un courriel d'essai part vers Mailpit (lu dans Mailpit).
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
DELETE {{mailpit}}/api/v1/search?query=to:preuve-admin-009@example.org
HTTP 200
[Asserts]
status == 200

POST {{base}}/api/v1/email/test
X-XSRF-TOKEN: {{xsrf}}
{ "recipient": "preuve-admin-009@example.org" }
HTTP 200
[Asserts]
jsonpath "$.success" == true

GET {{mailpit}}/api/v1/search?query=to:preuve-admin-009@example.org
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.messages_count" == 1
jsonpath "$.messages[0].Subject" contains "mail settings test"
jsonpath "$.messages[0].From.Address" == "hangar@example.org"

POST {{base}}/api/v1/email/test
X-XSRF-TOKEN: {{xsrf}}
{ "recipient": "preuve@example.org", "settings": { "enabled": true, "host": "absent.invalid", "port": 25, "fromAddress": "hangar@example.org",
  "subjectPrefix": null, "username": null, "password": null, "startTlsEnabled": false, "startTlsRequired": false,
  "sslOnConnectEnabled": false, "sslCheckServerIdentityEnabled": false, "useTruststore": false } }
HTTP 200
[Asserts]
jsonpath "$.success" == false
jsonpath "$.reason" exists
