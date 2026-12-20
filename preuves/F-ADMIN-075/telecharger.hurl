# F-ADMIN-075 : télécharger un support ZIP : archive construite pour une instance, servie par n'importe quelle instance
# (dossier partagé) ; jeton de téléchargement : mauvais mot de passe refusé, jeton consommé une fois ; nom avec « .. » : 404.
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
GET {{base}}/api/v1/logs/instances
HTTP 200
[Captures]
i1: jsonpath "$.items[0].id"

POST {{base}}/api/v1/support-zips
X-XSRF-TOKEN: {{xsrf}}
{ "instanceId": "{{i1}}" }
HTTP 202
[Asserts]
status == 202

GET {{base}}/api/v1/support-zips
[Options]
retry: 30
retry-interval: 1000
HTTP 200
[Captures]
zip: jsonpath "$.items[?(@.instance.id=='{{i1}}')].latest.name" nth 0
[Asserts]
jsonpath "$.items[?(@.instance.id=='{{i1}}')].latest.status" includes "ready"

POST {{base}}/api/v1/download-tickets
X-XSRF-TOKEN: {{xsrf}}
{ "username": "{{utilisateur}}", "password": "faux-{{newUuid}}" }
HTTP 403
[Asserts]
header "Content-Type" contains "application/problem+json"

POST {{base}}/api/v1/download-tickets
X-XSRF-TOKEN: {{xsrf}}
{ "username": "{{utilisateur}}", "password": "{{mot_de_passe}}" }
HTTP 201
[Captures]
ticket: jsonpath "$.ticket"

GET {{base}}/api/v1/support-zips/{{zip}}/file?ticket={{ticket}}
HTTP 200
[Asserts]
header "Content-Type" contains "application/zip"
header "Content-Disposition" contains "{{zip}}"
bytes count > 1000

GET {{base}}/api/v1/support-zips/{{zip}}/file?ticket={{ticket}}
HTTP 403
[Asserts]
jsonpath "$.code" == "admin.download-ticket.invalid"

GET {{base}}/api/v1/support-zips/{{zip}}/file
HTTP 200
[Asserts]
header "Content-Type" contains "application/zip"

GET {{base}}/api/v1/support-zips/..%2F..%2Fetc%2Fpasswd/file
HTTP 404
[Asserts]
body not contains "root:"
