# F-COQUILLE-052 : sans droit (RG-COQUILLE-104) : sans identifiants → 401 ; alice (demo-dev, sans « * ») → 403 auth.forbidden,
# aucun chiffre dans la réponse.
GET {{base}}/api/v1/ui/usage
HTTP 401
[Asserts]
jsonpath "$.code" == "auth.required"
jsonpath "$.componentsStored" not exists

GET {{base}}/api/v1/ui/usage
[BasicAuth]
alice: demo-alice-2026
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"
jsonpath "$.componentsStored" not exists
