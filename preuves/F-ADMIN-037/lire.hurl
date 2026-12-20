# F-ADMIN-037 : afficher un fichier journal : la fin (last, valeurs permises seulement) ou depuis un octet (from).
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/logs/instances
HTTP 200
[Captures]
i2: jsonpath "$.items[1].id"

GET {{base}}/api/v1/logs/instances/{{i2}}/files/content?name=hangar.log&last=25600
HTTP 200
[Asserts]
bytes count <= 25600
body contains "INFO"

GET {{base}}/api/v1/logs/instances/{{i2}}/files/content?name=hangar.log&last=300
HTTP 400
[Asserts]
jsonpath "$.errors[0].code" == "request.last.not-allowed"

GET {{base}}/api/v1/logs/instances/{{i2}}/files/content?name=hangar.log&from=0
HTTP 200
[Asserts]
bytes count > 0

GET {{base}}/api/v1/logs/instances/{{i2}}/files/content?name=../../etc/passwd&last=25600
HTTP *
[Asserts]
status >= 400
body not contains "root:"
