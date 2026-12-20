# F-ADMIN-040 : liste des niveaux de journalisation (ROOT compris, niveau et « modifié »).
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/log-levels?size=100
HTTP 200
[Asserts]
jsonpath "$.items[?(@.name=='ROOT')].level" count == 1
jsonpath "$.items[0].overridden" exists
