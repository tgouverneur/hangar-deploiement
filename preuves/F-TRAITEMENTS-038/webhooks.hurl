# F-TRAITEMENTS-038 : webhooks de dépôt proposés (component, asset).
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
GET {{base}}/api/v1/webhooks?scope=repository
HTTP 200
[Asserts]
jsonpath "$.items[*].name" includes "component"
jsonpath "$.items[*].name" includes "asset"
jsonpath "$.items[*].scope" not includes "global"
