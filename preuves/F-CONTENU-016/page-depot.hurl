# F-CONTENU-016 : page d'un dépôt sans parcours natif (maven2) ouverte sur /repository/<nom>/ : page HTML avec les liens
# vers Browse et l'index HTML.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/repository/demo-maven/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
header "Content-Type" contains "text/html"
body contains "/browse/demo-maven"
body contains "/api/v1/listing/demo-maven?path=/"
