# F-COQUILLE-048 : capacité « Page banners » : absente par défaut, aucun bandeau transmis.
GET {{base}}/api/v1/ui/state
HTTP 200
[Asserts]
jsonpath "$.values.banners" not exists
