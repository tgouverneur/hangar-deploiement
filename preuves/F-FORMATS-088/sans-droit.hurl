# F-FORMATS-088 : sans identifiants : 401 ; alice (demo-dev, sans « * ») lit les formats (tout utilisateur connecté), mais ne
# change rien (403 auth.forbidden). Rien n'est changé sur la pile.
GET {{base}}/api/v1/formats
HTTP 401
[Asserts]
jsonpath "$.code" == "auth.required"

GET {{base}}/api/v1/formats
[BasicAuth]
alice: demo-alice-2026
HTTP 200
[Asserts]
jsonpath "$.items" count == 7
jsonpath "$.items[2].format" == "raw"

# Sans le droit complet : 403, rien ne change.
PUT {{base}}/api/v1/formats/helm
[BasicAuth]
alice: demo-alice-2026
{"enabled": false}
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"
