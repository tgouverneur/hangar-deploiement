# F-FORMATS-002 : page de description d'une requête de dépôt (?describe) : HTML par défaut, JSON sur demande ; elle dit
# le dépôt, le format et la réponse.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/repository/demo-raw/docs/guide.txt?describe
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
header "Content-Type" contains "text/html"
body contains "demo-raw"

GET {{base}}/repository/demo-raw/docs/guide.txt?describe=json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
header "Content-Type" contains "json"
jsonpath "$.response.status" == 200

GET {{base}}/repository/inconnu-preuve-depot/x?describe=json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.response.status" == 404
