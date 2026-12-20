# F-DEPOTS-084 : rapport CSV de l'aperçu d'une politique : en-tête et la ligne du fichier retenu de demo-raw.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/cleanup-previews/csv
X-XSRF-TOKEN: {{xsrf}}
{"repository": "demo-raw", "format": "raw", "criteria": {"fileNamePattern": ".*a\\.txt"}}
HTTP 200
[Asserts]
header "Content-Type" contains "text/csv"
body contains "docs/a.txt"
