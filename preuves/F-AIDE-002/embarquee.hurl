# F-AIDE-002 (RG-AIDE-004, RG-AIDE-010 ; X-015, D-033) : la documentation est embarquée dans l'image des écrans, servie
# par la pile elle-même (aucune autre adresse) : sommaire avec la version, chaque rubrique, une page rendue avec ses
# images, l'index de recherche ; aucune page ne pointe hors de Hangar. La version de la documentation est celle de
# Hangar (About), au suffixe de développement près (« -SNAPSHOT », modules/aide/ecarts.md, 2026-12-23).
# Vérification AIDE X-012 à X-017 (2026-12-23).
GET {{base}}/api/v1/ui/about
HTTP 200
[Captures]
version_hangar: jsonpath "$.version" regex "^(\\d+\\.\\d+\\.\\d+)"

GET {{base}}/help-content/index.json
HTTP 200
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.version" == {{version_hangar}}
jsonpath "$.sections[*].id" contains "getting-started"
jsonpath "$.sections[*].id" contains "install"
jsonpath "$.sections[*].id" contains "using"
jsonpath "$.sections[*].id" contains "clients"
jsonpath "$.sections[*].id" contains "repositories"
jsonpath "$.sections[*].id" contains "storage"
jsonpath "$.sections[*].id" contains "security"
jsonpath "$.sections[*].id" contains "system"
jsonpath "$.sections[*].id" contains "support"
jsonpath "$.sections[*].id" contains "reference"
jsonpath "$.sections[*].pages[*]" count > 60
jsonpath "$.pages['storage/blob-stores']" exists

GET {{base}}/help-content/pages/storage/blob-stores.json
HTTP 200
[Asserts]
jsonpath "$.id" == "storage/blob-stores"
jsonpath "$.title" == "Blob stores"
jsonpath "$.section" == "storage"
jsonpath "$.toc[*].id" contains "blob-stores"
jsonpath "$.html" contains "/help-content/images/storage/blob-stores/blob-stores.png"
jsonpath "$.html" not contains "href=\"http"
jsonpath "$.html" not contains "src=\"http"

GET {{base}}/help-content/images/storage/blob-stores/blob-stores.png
HTTP 200
[Asserts]
header "Content-Type" == "image/png"
bytes count > 10000

GET {{base}}/help-content/pages/clients/docker.json
HTTP 200
[Asserts]
jsonpath "$.title" == "Docker"
jsonpath "$.html" not contains "href=\"http"
jsonpath "$.html" not contains "src=\"http"

GET {{base}}/help-content/search.json
HTTP 200
[Asserts]
jsonpath "$" count > 300
jsonpath "$[*].page" contains "clients/docker"
