# F-STOCKAGE-055 : privilèges du domaine datastores (bases de données), créés au démarrage (RG-STOCKAGE-098) : « all »,
# create, read, update, delete, chacun avec la lecture, intégrés (builtIn) : non modifiables ni supprimables.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

GET {{base}}/api/v1/security/privileges?q=hangar-datastores
HTTP 200
[Asserts]
jsonpath "$.items[?(@.properties.domain == 'datastores')]" count == 5
jsonpath "$.items[?(@.name == 'hangar-datastores-all')].permission" nth 0 == "datastores:*"
jsonpath "$.items[?(@.name == 'hangar-datastores-create')].permission" nth 0 == "datastores:create,read"
jsonpath "$.items[?(@.name == 'hangar-datastores-read')].permission" nth 0 == "datastores:read"
jsonpath "$.items[?(@.name == 'hangar-datastores-update')].permission" nth 0 == "datastores:update,read"
jsonpath "$.items[?(@.name == 'hangar-datastores-delete')].permission" nth 0 == "datastores:delete,read"
jsonpath "$.items[?(@.builtIn == false)]" count == 0
jsonpath "$.items" count == 5

GET {{base}}/api/v1/security/privileges/hangar-datastores-all
HTTP 200
[Asserts]
jsonpath "$.type" == "application"
jsonpath "$.builtIn" == true

DELETE {{base}}/api/v1/security/privileges/hangar-datastores-all
X-XSRF-TOKEN: {{xsrf}}
HTTP *
[Asserts]
status >= 400
status < 500

GET {{base}}/api/v1/security/privileges/hangar-datastores-all
HTTP 200
[Asserts]
jsonpath "$.permission" == "datastores:*"
