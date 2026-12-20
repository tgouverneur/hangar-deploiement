# F-COQUILLE-036 : indicateur « contrôles d'état en échec » transmis aux écrans (aucun contrôle encore déclaré : faux).
GET {{base}}/api/v1/ui/state
HTTP 200
[Asserts]
jsonpath "$.values.healthChecksFailed" == false
