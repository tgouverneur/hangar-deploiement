# F-COQUILLE-008 : état des écrans par empreintes : la première lecture rend tout ; renvoyer les empreintes connues ne
# rend plus que ce qui a changé (rien) ; la même réponse quelle que soit l'instance (deploymentId commun).
GET {{base}}/api/v1/ui/state
HTTP 200
[Captures]
h: jsonpath "$.hashes.uiSettings"
d: jsonpath "$.deploymentId"
[Asserts]
jsonpath "$.values.uiSettings.title" == "Hangar"

GET {{base}}/api/v1/ui/state?known=uiSettings:{{h}}
HTTP 200
[Asserts]
jsonpath "$.values.uiSettings" not exists
jsonpath "$.deploymentId" == "{{d}}"

GET {{base}}/api/v1/ui/state?known=uiSettings:{{h}}
HTTP 200
[Asserts]
jsonpath "$.values.uiSettings" not exists
jsonpath "$.deploymentId" == "{{d}}"
