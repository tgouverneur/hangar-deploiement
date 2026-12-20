# F-ADMIN-069 : informations système d'une instance choisie, en JSON téléchargeable ; F-ADMIN-070 : les deux instances.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/system-information/instances
HTTP 200
[Captures]
i2: jsonpath "$.items[1].id"
[Asserts]
jsonpath "$.items" count == 2

GET {{base}}/api/v1/system-information/instances/{{i2}}
HTTP 200
[Asserts]
jsonpath "$['hangar-node']['node-id']" == "{{i2}}"
jsonpath "$['hangar-status'].version" exists
body not contains "Nexus"

GET {{base}}/api/v1/system-information/instances/{{i2}}?download=true
HTTP 200
[Asserts]
header "Content-Disposition" contains "attachment"
