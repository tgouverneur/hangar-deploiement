# F-STOCKAGE-040 : un nom vide (ou d'espaces) est refusé à la création ; rien n'est créé.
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
POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "file", "name": " ", "usageAlert": null, "file": { "path": "vide" } }
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "name"
