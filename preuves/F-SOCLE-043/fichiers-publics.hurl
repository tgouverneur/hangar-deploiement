# F-SOCLE-043 : les fichiers de l'application sont publiés sous leur chemin, avec un type tiré de leur extension ; un
# dossier n'est jamais listé (RG-SOCLE-092, RG-SOCLE-094 : servis par hangar-frontend, E-SOCLE-007).
GET {{base}}/
HTTP 200
[Captures]
feuille: xpath "string(//link[@rel='stylesheet']/@href)"

GET {{base}}/{{feuille}}
HTTP 200
[Asserts]
header "Content-Type" contains "text/css"

GET {{base}}/hangar-mark.svg
HTTP 200
[Asserts]
header "Content-Type" contains "image/svg+xml"

GET {{base}}/robots.txt
HTTP 200
[Asserts]
header "Content-Type" contains "text/plain"

GET {{base}}/media/
HTTP *
[Asserts]
body not contains "Index of"
body not contains "robots.txt"
