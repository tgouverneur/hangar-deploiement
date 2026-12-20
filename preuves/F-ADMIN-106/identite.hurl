# F-ADMIN-106 : identifiant du nœud qui répond, et identifiant de la grappe (le même sur les deux instances).
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/node-identity
HTTP 200
[Captures]
grappe: jsonpath "$.clusterId"
[Asserts]
jsonpath "$.instanceId" matches /^[0-9A-F]{40}$/

GET {{base}}/api/v1/node-identity
HTTP 200
[Asserts]
jsonpath "$.clusterId" == "{{grappe}}"
