# F-ADMIN-064 : vidage des fils d'exécution (texte), et en pièce jointe.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/metrics/threads
HTTP 200
[Asserts]
body contains "state="
body contains "java.base"

GET {{base}}/api/v1/metrics/threads?download=true
HTTP 200
[Asserts]
header "Content-Disposition" contains "attachment"
