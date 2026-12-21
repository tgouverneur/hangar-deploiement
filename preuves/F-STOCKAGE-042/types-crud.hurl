# F-STOCKAGE-042 : équivalent dans l'API de Hangar du canal Ext.Direct coreui_Blobstore (D-005) : types de stockage et types
# d'alerte d'usage par type (File : usedSpace, freeSpace ; S3 : usedSpace ; Group : les deux), puis créer, modifier et
# supprimer un stockage ; nom unique sans tenir compte de la casse (RG-STOCKAGE-009, RG-STOCKAGE-080).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

GET {{base}}/api/v1/storage-kinds
HTTP 200
[Asserts]
jsonpath "$.kinds" count == 3
jsonpath "$.kinds[?(@.kind == 'file')].usageAlertKinds[*]" count == 2
jsonpath "$.kinds[?(@.kind == 'file')].usageAlertKinds[*]" includes "freeSpace"
jsonpath "$.kinds[?(@.kind == 's3')].usageAlertKinds[*]" count == 1
jsonpath "$.kinds[?(@.kind == 's3')].usageAlertKinds[*]" includes "usedSpace"
jsonpath "$.kinds[?(@.kind == 'group')].usageAlertKinds[*]" count == 2
jsonpath "$.s3Regions" includes "DEFAULT"

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{"kind": "file", "name": "p42-{{newUuid}}", "usageAlert": {"kind": "freeSpace", "limitBytes": 1048576}, "file": {"path": "p42-{{newUuid}}"}}
HTTP 201
[Captures]
nom: jsonpath "$.name"
chemin: jsonpath "$.file.path"
suffixe: jsonpath "$.name" regex "^p42-(.*)$"
[Asserts]
jsonpath "$.usageAlert.kind" == "freeSpace"

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{"kind": "file", "name": "P42-{{suffixe}}", "usageAlert": null, "file": {"path": "p42-autre-{{newUuid}}"}}
HTTP 409
[Asserts]
jsonpath "$.code" == "stockage.storage.name-taken"
jsonpath "$.detail" == "This name is already taken (case is ignored)."

PUT {{base}}/api/v1/storages/{{nom}}
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 10
retry-interval: 500
{"kind": "file", "usageAlert": {"kind": "usedSpace", "limitBytes": 2097152}, "file": {"path": "{{chemin}}"}}
HTTP 200
[Asserts]
jsonpath "$.usageAlert.kind" == "usedSpace"
jsonpath "$.usageAlert.limitBytes" == 2097152

DELETE {{base}}/api/v1/storages/{{nom}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/storages/{{nom}}
[Options]
retry: 10
retry-interval: 500
HTTP 404
[Asserts]
jsonpath "$.code" == "stockage.storage.not-found"
