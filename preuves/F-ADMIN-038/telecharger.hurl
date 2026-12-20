# F-ADMIN-038 : télécharger un fichier journal (pièce jointe).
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
i1: jsonpath "$.items[0].id"

GET {{base}}/api/v1/logs/instances/{{i1}}/files/download?name=hangar.log
HTTP 200
[Asserts]
header "Content-Disposition" contains "attachment"
header "Content-Disposition" contains "hangar.log"
bytes count > 0
