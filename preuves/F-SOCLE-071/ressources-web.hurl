# F-SOCLE-071 : service des fichiers des écrans par hangar-frontend (RG-SOCLE-093, RG-SOCLE-094, E-SOCLE-007) : la racine
# sert la page, jamais gardée en cache ; un fichier à empreinte est gardé 30 jours, porte Last-Modified, répond 304 à
# If-Modified-Since ; /index.html demandé par son nom revient à la racine ; un fichier inconnu à la racine répond 404.
GET {{base}}/
HTTP 200
[Captures]
script: xpath "string(//script[contains(@src,'main-')]/@src)"
[Asserts]
header "Content-Type" contains "text/html"
header "Cache-Control" contains "no-store"
header "X-XSS-Protection" == "0"
header "X-Frame-Options" == "DENY"
xpath "string(//script[contains(@src,'main-')]/@src)" matches /^main-[A-Za-z0-9_]{8}\.js$/

GET {{base}}/{{script}}
HTTP 200
[Captures]
date: header "Last-Modified"
[Asserts]
header "Content-Type" contains "javascript"
header "Cache-Control" == "max-age=2592000"
header "Last-Modified" exists
header "Content-Length" exists

GET {{base}}/{{script}}
If-Modified-Since: {{date}}
HTTP 304

HEAD {{base}}/{{script}}
HTTP 200
[Asserts]
header "Cache-Control" == "max-age=2592000"

GET {{base}}/index.html
HTTP 301
[Asserts]
header "Location" == "./"

GET {{base}}/inconnu-preuve-socle.js
HTTP 404
[Asserts]
xpath "string(//title)" == "404 · Hangar"
