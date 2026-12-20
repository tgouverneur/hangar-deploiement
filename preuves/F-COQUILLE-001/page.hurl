# F-COQUILLE-001 : page de l'application : titre « Hangar », écran de chargement, aucune mise en cache de la page.
GET {{base}}/
HTTP 200
[Asserts]
header "Content-Type" contains "text/html"
xpath "string(//title)" == "Hangar"
body contains "app-boot"
header "Cache-Control" contains "no-store"
body not contains "googletagmanager"
