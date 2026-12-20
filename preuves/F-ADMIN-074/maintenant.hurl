# F-ADMIN-074 : générer et télécharger directement le support ZIP de l'instance qui répond (pièce jointe ZIP).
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
POST {{base}}/api/v1/support-zips/now
X-XSRF-TOKEN: {{xsrf}}
{}
HTTP 200
[Asserts]
header "Content-Type" contains "application/zip"
header "Content-Disposition" contains "attachment; filename=\"support-"
bytes count > 1000
