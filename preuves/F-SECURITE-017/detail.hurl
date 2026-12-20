# F-SECURITE-017 : détail d'un privilège : type, permission calculée, propriétés.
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

GET {{base}}/api/v1/security/privileges/demo-deploy
HTTP 200
[Asserts]
jsonpath "$.type" == "application"
jsonpath "$.permission" == "deploy:read"
jsonpath "$.builtIn" == false

GET {{base}}/api/v1/security/privileges/inexistant-{{newUuid}}
HTTP 404
[Asserts]
jsonpath "$.status" == 404
