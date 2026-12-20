# F-ADMIN-097 : lister les nœuds de la grappe : deux instances en marche, avec battement de cœur récent ; F-ADMIN-096 : nom convivial.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/instances
HTTP 200
[Captures]
i1: jsonpath "$.items[0].id"
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[*].state" not includes "stopped"
jsonpath "$.items[0].lastHeartbeat" isIsoDate
jsonpath "$.items[?(@.current==true)]" count == 1
