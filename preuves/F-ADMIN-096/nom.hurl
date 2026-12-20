# F-ADMIN-096 : modifier le nom convivial d'un nœud, relu par la liste ; caractères hors nom refusés ; remis à vide.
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
GET {{base}}/api/v1/instances
HTTP 200
[Captures]
i1: jsonpath "$.items[0].id"

PUT {{base}}/api/v1/instances/{{i1}}/display-name
X-XSRF-TOKEN: {{xsrf}}
{ "displayName": "Noeud preuve" }
HTTP 400
[Asserts]
jsonpath "$.errors[0].code" == "value.name.characters"

PUT {{base}}/api/v1/instances/{{i1}}/display-name
X-XSRF-TOKEN: {{xsrf}}
{ "displayName": "noeud-preuve" }
HTTP 200
[Asserts]
jsonpath "$.displayName" == "noeud-preuve"

GET {{base}}/api/v1/instances
HTTP 200
[Asserts]
jsonpath "$.items[?(@.id=='{{i1}}')].displayName" includes "noeud-preuve"

PUT {{base}}/api/v1/instances/{{i1}}/display-name
X-XSRF-TOKEN: {{xsrf}}
{ "displayName": null }
HTTP 200
[Asserts]
jsonpath "$.displayName" == null
