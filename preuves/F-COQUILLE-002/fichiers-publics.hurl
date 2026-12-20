# F-COQUILLE-002 : fichiers publics : robots.txt (API et dépôts exclus), icône.
GET {{base}}/robots.txt
HTTP 200
[Asserts]
body contains "Disallow: /api/"
body contains "Disallow: /repository/"

GET {{base}}/favicon-32.svg
HTTP 200
[Asserts]
header "Content-Type" contains "svg"
