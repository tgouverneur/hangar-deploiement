# F-DEPOTS-040 : nom d'un dépôt docker : les majuscules sont refusées (noms d'images docker en minuscules).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "Preuve-Docker", "format": "docker", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}}
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "name"
jsonpath "$.errors[0].message" == "A docker repository name must be in lower case."
