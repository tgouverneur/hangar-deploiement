# F-DEPOTS-145 (même parcours que F-DEPOTS-075 ; sélecteurs enregistrés en base, évalués en SQL) : aperçu d'un sélecteur sur le contenu réel (raccord CONTENU, évaluation CSEL en SQL) : demo-raw contient
# /docs/guide.txt et /docs/a.txt (démonstration) ; un dépôt nommé limite l'aperçu ; une expression invalide est refusée.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/content-selector-previews
X-XSRF-TOKEN: {{xsrf}}
{"expression": "format == \"raw\" and path =^ \"/docs/\"", "repository": "demo-raw"}
HTTP 200
[Asserts]
jsonpath "$.items[*].path" contains "/docs/guide.txt"
jsonpath "$.items[*].repository" not contains "demo-maven"

POST {{base}}/api/v1/content-selector-previews
X-XSRF-TOKEN: {{xsrf}}
{"expression": "format == \"maven2\" and path =^ \"/com/example/\"", "repository": "*"}
HTTP 200
[Asserts]
jsonpath "$.items[*].repository" contains "demo-maven"
jsonpath "$.items[*].repository" not contains "demo-raw"

POST {{base}}/api/v1/content-selector-previews
X-XSRF-TOKEN: {{xsrf}}
{"expression": "format ==", "repository": "*"}
HTTP 400
[Asserts]
jsonpath "$.status" == 400
