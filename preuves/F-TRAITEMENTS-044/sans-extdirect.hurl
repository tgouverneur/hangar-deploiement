# F-TRAITEMENTS-044 : Ext.Direct n'est pas repris (RG-TRAITEMENTS-074, RG-TRAITEMENTS-067 ; D-005). /service/extdirect
# n'est pas servi par l'API (page des écrans en HTML ; un appel POST est refusé, 405). L'équivalent fonctionnel, l'API de
# Hangar appelée par les écrans, garde ce que le canal d'origine garantissait : X-Frame-Options DENY, jeton anti-CSRF exigé
# sur une écriture avec session (403 sans X-XSRF-TOKEN, accepté avec).
POST {{base}}/service/extdirect
Content-Type: application/json
{"action":"coreui_Task","method":"read","data":null,"type":"rpc","tid":1}
HTTP 405

GET {{base}}/service/extdirect/api.js
HTTP 200
[Asserts]
header "Content-Type" contains "text/html"
body not contains "Ext.direct"
body not contains "REMOTING_API"

POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
header "X-Frame-Options" == "DENY"

GET {{base}}/api/v1/tasks
HTTP 200
[Asserts]
header "X-Frame-Options" == "DENY"

POST {{base}}/api/v1/tasks
Content-Type: application/json
{"kind":"blobstore.metrics.reconcile","name":"p44-{{newUuid}}","enabled":true,"properties":{"blobstoreName":"demo-m1"},"frequency":{"kind":"on-demand","utcOffset":"+00:00"}}
HTTP 403
[Asserts]
header "Content-Type" contains "application/problem+json"
jsonpath "$.code" == "auth.csrf"
header "X-Frame-Options" == "DENY"

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{"kind":"blobstore.metrics.reconcile","name":"p44-{{newUuid}}","enabled":true,"properties":{"blobstoreName":"demo-m1"},"frequency":{"kind":"on-demand","utcOffset":"+00:00"}}
HTTP 201
[Captures]
id: jsonpath "$.id"

DELETE {{base}}/api/v1/tasks/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
