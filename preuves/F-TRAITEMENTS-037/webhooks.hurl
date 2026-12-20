# F-TRAITEMENTS-037 : webhooks globaux proposés (audit, repository) ; F-TRAITEMENTS-038 : webhooks de dépôt.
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
GET {{base}}/api/v1/webhooks?scope=global
HTTP 200
[Asserts]
jsonpath "$.items[*].name" includes "audit"
jsonpath "$.items[*].name" includes "repository"
jsonpath "$.items[*].scope" not includes "repository"

GET {{base}}/api/v1/webhooks
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "scope"
