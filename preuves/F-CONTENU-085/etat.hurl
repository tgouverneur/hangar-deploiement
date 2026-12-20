# F-CONTENU-085 : état envoyé aux écrans : formats parcourables, limites de l'arbre, dépôts en reconstruction.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/ui/state
HTTP 200
[Asserts]
jsonpath "$.values.browseableFormats" contains "maven2"
jsonpath "$.values.browseableFormats" contains "raw"
jsonpath "$.values.rebuildingRepositories" exists
