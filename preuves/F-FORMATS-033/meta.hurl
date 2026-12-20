# F-FORMATS-033 : chemins .meta/… (anciens fichiers de Nexus 2) : 404, sans contacter le distant.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/repository/maven-central/.meta/prefixes.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404
[Asserts]
header "Content-Type" contains "text/html"
