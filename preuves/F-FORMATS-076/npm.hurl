# F-FORMATS-074 à -077, -079 : npm comme le client npm : npm login (jeton), npm whoami, npm publish de preuve-outil
# 1.0.0 dans un hosted et 1.1.0 dans un autre, document du paquet et document abrégé, archive (sha1), refus de republier
# une version (403), npm search, npm dist-tag, npm audit non disponible (501) ; groupe : documents réunis, publication
# refusée (405). D-023 : chaque version publiée est un composant de CONTENU (recherche).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "npm", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW_ONCE"}}
HTTP 201
[Captures]
h1: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "npm", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW_ONCE"}}
HTTP 201
[Captures]
h2: jsonpath "$.name"

# npm login : jeton rendu une fois ; npm whoami avec ce jeton ; mauvais mot de passe : 401.
PUT {{base}}/repository/{{h1}}/-/user/org.couchdb.user:{{utilisateur}}
[Options]
retry: 30
retry-interval: 200
{"_id": "org.couchdb.user:{{utilisateur}}", "name": "{{utilisateur}}", "password": "{{mot_de_passe}}", "type": "user", "roles": []}
HTTP 201
[Captures]
jeton: jsonpath "$.token"
[Asserts]
jsonpath "$.ok" == true

PUT {{base}}/repository/{{h1}}/-/user/org.couchdb.user:{{utilisateur}}
{"_id": "org.couchdb.user:{{utilisateur}}", "name": "{{utilisateur}}", "password": "mauvais-mot-de-passe", "type": "user", "roles": []}
HTTP 401
[Asserts]
jsonpath "$.error" exists

GET {{base}}/repository/{{h1}}/-/whoami
Authorization: Bearer {{jeton}}
HTTP 200
[Asserts]
jsonpath "$.username" == "{{utilisateur}}"

# npm publish (jeton npm).
PUT {{base}}/repository/{{h1}}/preuve-outil
Authorization: Bearer {{jeton}}
Content-Type: application/json
{"_id": "preuve-outil", "name": "preuve-outil", "description": "Paquet d essai des preuves Hangar", "dist-tags": {"latest": "1.0.0"}, "versions": {"1.0.0": {"name": "preuve-outil", "version": "1.0.0", "description": "Paquet d essai des preuves Hangar", "license": "Apache-2.0", "keywords": ["preuve"], "_id": "preuve-outil@1.0.0", "dist": {"shasum": "4cc3021f2d23b12b877568f370efc6e9421c29b1", "integrity": "sha512-uFaxOsm8QJjCfvIJTpXPU0MgRvXsnXuJG1RuwDW3/KDFqgRKcXcF4hUx1kN9XkqFUKRNghi6it30YCS/eXTVjA==", "tarball": "http://localhost/preuve-outil/-/preuve-outil-1.0.0.tgz"}}}, "access": null, "_attachments": {"preuve-outil-1.0.0.tgz": {"content_type": "application/octet-stream", "data": "H4sIAAAAAAAC/+2UMU/DMBCFM/MrLC9daDinaZCKOrAxsiMGKz4V09R2fU4pQvx3jjRiQIwQCdXfctI7+9mW/C7odqs3eGWdwWP5TMUfAABNXYuf9IFFJYrFsgGlmgZ4HSi4roBrMQE9JR35Kr/wSEZ81X/Czpu+wxKPwcdEYi1mqoQSZjcXReYMCGP+x8oTwLuJ818p9T3/alnn/E/Cm3R6h3IlQ8T+gHPfJ9vJS3nASNY7bgzzgBWD1EYb0km91/sekzACibQV3BQnBxJ32m105B2dbdHRp/ktf68nnFeD0RZfX3w0JFcP46ny8T2Pm0wmk5mWD1Dwrz8ADAAA", "length": 255}}}
HTTP 200
[Asserts]
status == 200

PUT {{base}}/repository/{{h1}}/preuve-outil
Authorization: Bearer {{jeton}}
Content-Type: application/json
{"_id": "preuve-outil", "name": "preuve-outil", "description": "Paquet d essai des preuves Hangar", "dist-tags": {"latest": "1.0.0"}, "versions": {"1.0.0": {"name": "preuve-outil", "version": "1.0.0", "description": "Paquet d essai des preuves Hangar", "license": "Apache-2.0", "keywords": ["preuve"], "_id": "preuve-outil@1.0.0", "dist": {"shasum": "4cc3021f2d23b12b877568f370efc6e9421c29b1", "integrity": "sha512-uFaxOsm8QJjCfvIJTpXPU0MgRvXsnXuJG1RuwDW3/KDFqgRKcXcF4hUx1kN9XkqFUKRNghi6it30YCS/eXTVjA==", "tarball": "http://localhost/preuve-outil/-/preuve-outil-1.0.0.tgz"}}}, "access": null, "_attachments": {"preuve-outil-1.0.0.tgz": {"content_type": "application/octet-stream", "data": "H4sIAAAAAAAC/+2UMU/DMBCFM/MrLC9daDinaZCKOrAxsiMGKz4V09R2fU4pQvx3jjRiQIwQCdXfctI7+9mW/C7odqs3eGWdwWP5TMUfAABNXYuf9IFFJYrFsgGlmgZ4HSi4roBrMQE9JR35Kr/wSEZ81X/Czpu+wxKPwcdEYi1mqoQSZjcXReYMCGP+x8oTwLuJ818p9T3/alnn/E/Cm3R6h3IlQ8T+gHPfJ9vJS3nASNY7bgzzgBWD1EYb0km91/sekzACibQV3BQnBxJ32m105B2dbdHRp/ktf68nnFeD0RZfX3w0JFcP46ny8T2Pm0wmk5mWD1Dwrz8ADAAA", "length": 255}}}
HTTP 403
[Asserts]
jsonpath "$.error" contains "1.0.0"

PUT {{base}}/repository/{{h2}}/preuve-outil
Content-Type: application/json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
{"_id": "preuve-outil", "name": "preuve-outil", "description": "Paquet d essai des preuves Hangar", "dist-tags": {"latest": "1.1.0"}, "versions": {"1.1.0": {"name": "preuve-outil", "version": "1.1.0", "description": "Paquet d essai des preuves Hangar", "license": "Apache-2.0", "keywords": ["preuve"], "_id": "preuve-outil@1.1.0", "dist": {"shasum": "63257ad0ca025df6c0a55a54cadd2170c6df8d26", "integrity": "sha512-L99yP67f5tsUDDkBluHVJPjMFBIjIG/xfKRGgaFT+lkAGVE8k6uRghgSZ5655D13kLIU3Pi3vuT6+3ky1Pizjg==", "tarball": "http://localhost/preuve-outil/-/preuve-outil-1.1.0.tgz"}}}, "access": null, "_attachments": {"preuve-outil-1.1.0.tgz": {"content_type": "application/octet-stream", "data": "H4sIAAAAAAAC/+2UMU/DMBCFM/MrTl660GCnaZCKOrAxsiMGKz4V09R2fU4pQvx3jjRiQIwQCdXfctI7+9mW/C7odqs3eGWdwWP5TMUfIKVs6hp+0gcWFRSLZSOVahrJ66SS15XkWkxAT0lHvsovPJKBr/pP2HnTd1jiMfiYCNYwU6Uq5ezmosicAWHM/1h5Ang3cf4rpb7nXy3rnP9JeBNO71CsRIjYH3Du+2Q7cSkOGMl6x41hHrBikNpoQzqp93rfYwIDSKQtcBNODgR32m105B2dbdHRp/ktf68nnFeD0RZfX3w0JFYP46ni8T2Pm0wmk5mWD+iJSrsADAAA", "length": 255}}}
HTTP 200
[Asserts]
status == 200

# npm install : document, document abrégé, archive.
GET {{base}}/repository/{{h1}}/preuve-outil
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.dist-tags.latest" == "1.0.0"
jsonpath "$.versions['1.0.0'].dist.shasum" == "4cc3021f2d23b12b877568f370efc6e9421c29b1"
jsonpath "$.versions['1.0.0'].dist.tarball" contains "/repository/{{h1}}/preuve-outil/-/preuve-outil-1.0.0.tgz"
jsonpath "$._rev" exists

GET {{base}}/repository/{{h1}}/preuve-outil
Accept: application/vnd.npm.install-v1+json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.versions['1.0.0'].dist.shasum" == "4cc3021f2d23b12b877568f370efc6e9421c29b1"

GET {{base}}/repository/{{h1}}/preuve-outil/1.0.0
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.version" == "1.0.0"

GET {{base}}/repository/{{h1}}/preuve-outil/-/preuve-outil-1.0.0.tgz
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
sha256 == hex,353f5b2c3f81ce52fc7072d5ccf880d54a8ebfa42d8536d3d5cc4928339efdb9;

# npm search.
GET {{base}}/repository/{{h1}}/-/v1/search?text=preuve-outil&size=20
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.objects[*].package.name" contains "preuve-outil"
jsonpath "$.objects[0].package.maintainers" isCollection

# npm dist-tag (Q-FORMATS-004) ; npm audit non disponible.
PUT {{base}}/repository/{{h1}}/-/package/preuve-outil/dist-tags/beta
Authorization: Bearer {{jeton}}
Content-Type: application/json
"1.0.0"
HTTP 200
[Asserts]
jsonpath "$.ok" == true

GET {{base}}/repository/{{h1}}/-/package/preuve-outil/dist-tags
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.beta" == "1.0.0"

POST {{base}}/repository/{{h1}}/-/npm/v1/security/audits/quick
Authorization: Bearer {{jeton}}
Content-Type: application/json
{}
HTTP 501
[Asserts]
jsonpath "$.error" contains "audit"

# Groupe : versions réunies, archive servie par le groupe ; publication refusée.
POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "npm", "kind": "group", "online": true, "storage": {"name": "default", "checkContentType": false}, "group": {"memberNames": ["{{h1}}", "{{h2}}"]}}
HTTP 201
[Captures]
g: jsonpath "$.name"

GET {{base}}/repository/{{g}}/preuve-outil
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.versions['1.0.0'].version" == "1.0.0"
jsonpath "$.versions['1.1.0'].version" == "1.1.0"
jsonpath "$.versions['1.1.0'].dist.tarball" contains "/repository/{{g}}/"

GET {{base}}/repository/{{g}}/preuve-outil/-/preuve-outil-1.1.0.tgz
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
sha256 == hex,0e9bb469a29f73754987948ab3975ac7c0e43e86c71aab1dd6729fe4424281a9;

PUT {{base}}/repository/{{g}}/preuve-outil
Content-Type: application/json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
{"_id": "preuve-outil", "name": "preuve-outil", "description": "Paquet d essai des preuves Hangar", "dist-tags": {"latest": "1.1.0"}, "versions": {"1.1.0": {"name": "preuve-outil", "version": "1.1.0", "description": "Paquet d essai des preuves Hangar", "license": "Apache-2.0", "keywords": ["preuve"], "_id": "preuve-outil@1.1.0", "dist": {"shasum": "63257ad0ca025df6c0a55a54cadd2170c6df8d26", "integrity": "sha512-L99yP67f5tsUDDkBluHVJPjMFBIjIG/xfKRGgaFT+lkAGVE8k6uRghgSZ5655D13kLIU3Pi3vuT6+3ky1Pizjg==", "tarball": "http://localhost/preuve-outil/-/preuve-outil-1.1.0.tgz"}}}, "access": null, "_attachments": {"preuve-outil-1.1.0.tgz": {"content_type": "application/octet-stream", "data": "H4sIAAAAAAAC/+2UMU/DMBCFM/MrTl660GCnaZCKOrAxsiMGKz4V09R2fU4pQvx3jjRiQIwQCdXfctI7+9mW/C7odqs3eGWdwWP5TMUfIKVs6hp+0gcWFRSLZSOVahrJ66SS15XkWkxAT0lHvsovPJKBr/pP2HnTd1jiMfiYCNYwU6Uq5ezmosicAWHM/1h5Ang3cf4rpb7nXy3rnP9JeBNO71CsRIjYH3Du+2Q7cSkOGMl6x41hHrBikNpoQzqp93rfYwIDSKQtcBNODgR32m105B2dbdHRp/ktf68nnFeD0RZfX3w0JFYP46ni8T2Pm0wmk5mWD+iJSrsADAAA", "length": 255}}}
HTTP 405
[Asserts]
jsonpath "$.error" exists

# D-023 : versions publiées visibles dans la recherche de CONTENU.
GET {{base}}/api/v1/search/components?repository={{h1}}
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "preuve-outil"

# npm unpublish (Q-FORMATS-004) : droit delete exigé ; révision périmée refusée (409) ; une version retirée n'est
# jamais republiable ; retrait du paquet entier.
PUT {{base}}/repository/{{h1}}/preuve-outil
Authorization: Bearer {{jeton}}
Content-Type: application/json
{"_id": "preuve-outil", "name": "preuve-outil", "description": "Paquet d essai des preuves Hangar", "dist-tags": {"latest": "1.1.0"}, "versions": {"1.1.0": {"name": "preuve-outil", "version": "1.1.0", "description": "Paquet d essai des preuves Hangar", "license": "Apache-2.0", "keywords": ["preuve"], "_id": "preuve-outil@1.1.0", "dist": {"shasum": "63257ad0ca025df6c0a55a54cadd2170c6df8d26", "integrity": "sha512-L99yP67f5tsUDDkBluHVJPjMFBIjIG/xfKRGgaFT+lkAGVE8k6uRghgSZ5655D13kLIU3Pi3vuT6+3ky1Pizjg==", "tarball": "http://localhost/preuve-outil/-/preuve-outil-1.1.0.tgz"}}}, "access": null, "_attachments": {"preuve-outil-1.1.0.tgz": {"content_type": "application/octet-stream", "data": "H4sIAAAAAAAC/+2UMU/DMBCFM/MrTl660GCnaZCKOrAxsiMGKz4V09R2fU4pQvx3jjRiQIwQCdXfctI7+9mW/C7odqs3eGWdwWP5TMUfIKVs6hp+0gcWFRSLZSOVahrJ66SS15XkWkxAT0lHvsovPJKBr/pP2HnTd1jiMfiYCNYwU6Uq5ezmosicAWHM/1h5Ang3cf4rpb7nXy3rnP9JeBNO71CsRIjYH3Du+2Q7cSkOGMl6x41hHrBikNpoQzqp93rfYwIDSKQtcBNODgR32m105B2dbdHRp/ktf68nnFeD0RZfX3w0JFYP46ni8T2Pm0wmk5mWD+iJSrsADAAA", "length": 255}}}
HTTP 200
[Asserts]
status == 200

GET {{base}}/repository/{{h1}}/preuve-outil
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Captures]
rev: jsonpath "$._rev"
[Asserts]
jsonpath "$.versions['1.1.0'].version" == "1.1.0"

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "description": "Preuve", "type": "repository-view", "properties": {"format": "npm", "repository": "{{h1}}", "actions": ["browse", "read", "edit"]}}
HTTP 201
[Captures]
priv: jsonpath "$.name"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-npm-{{newUuid}}", "name": "Preuve npm {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["{{priv}}"], "roles": []}
HTTP 201
[Captures]
role: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Npm", "email": "preuve-npm@example.org", "status": "active", "password": "mot-de-passe-de-preuve", "roles": ["{{role}}"]}
HTTP 201
[Captures]
dev: jsonpath "$.userId"

PUT {{base}}/repository/{{h1}}/preuve-outil/-rev/{{rev}}
Content-Type: application/json
[BasicAuth]
{{dev}}: mot-de-passe-de-preuve
[Options]
retry: 20
retry-interval: 300
{"_id": "preuve-outil", "_rev": "{{rev}}", "name": "preuve-outil", "dist-tags": {"latest": "1.0.0"}, "versions": {"1.0.0": {"name": "preuve-outil", "version": "1.0.0", "dist": {"shasum": "4cc3021f2d23b12b877568f370efc6e9421c29b1", "tarball": "http://localhost/x"}}}}
HTTP 403
[Asserts]
jsonpath "$.error" exists

PUT {{base}}/repository/{{h1}}/preuve-outil/-rev/1-00000000000000000000000000000000
Content-Type: application/json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
{"_id": "preuve-outil", "_rev": "1-00000000000000000000000000000000", "name": "preuve-outil", "dist-tags": {"latest": "1.0.0"}, "versions": {"1.0.0": {"name": "preuve-outil", "version": "1.0.0", "dist": {"shasum": "4cc3021f2d23b12b877568f370efc6e9421c29b1", "tarball": "http://localhost/x"}}}}
HTTP 409
[Asserts]
jsonpath "$.error" exists

PUT {{base}}/repository/{{h1}}/preuve-outil/-rev/{{rev}}
Content-Type: application/json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
{"_id": "preuve-outil", "_rev": "{{rev}}", "name": "preuve-outil", "dist-tags": {"latest": "1.0.0"}, "versions": {"1.0.0": {"name": "preuve-outil", "version": "1.0.0", "dist": {"shasum": "4cc3021f2d23b12b877568f370efc6e9421c29b1", "tarball": "http://localhost/x"}}}}
HTTP 200
[Asserts]
jsonpath "$.ok" == true

GET {{base}}/repository/{{h1}}/preuve-outil
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Captures]
rev2: jsonpath "$._rev"
[Asserts]
jsonpath "$.versions['1.1.0']" not exists
jsonpath "$.versions['1.0.0'].version" == "1.0.0"

GET {{base}}/repository/{{h1}}/preuve-outil/-/preuve-outil-1.1.0.tgz
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404
[Asserts]
status == 404

PUT {{base}}/repository/{{h1}}/preuve-outil
Authorization: Bearer {{jeton}}
Content-Type: application/json
{"_id": "preuve-outil", "name": "preuve-outil", "description": "Paquet d essai des preuves Hangar", "dist-tags": {"latest": "1.1.0"}, "versions": {"1.1.0": {"name": "preuve-outil", "version": "1.1.0", "description": "Paquet d essai des preuves Hangar", "license": "Apache-2.0", "keywords": ["preuve"], "_id": "preuve-outil@1.1.0", "dist": {"shasum": "63257ad0ca025df6c0a55a54cadd2170c6df8d26", "integrity": "sha512-L99yP67f5tsUDDkBluHVJPjMFBIjIG/xfKRGgaFT+lkAGVE8k6uRghgSZ5655D13kLIU3Pi3vuT6+3ky1Pizjg==", "tarball": "http://localhost/preuve-outil/-/preuve-outil-1.1.0.tgz"}}}, "access": null, "_attachments": {"preuve-outil-1.1.0.tgz": {"content_type": "application/octet-stream", "data": "H4sIAAAAAAAC/+2UMU/DMBCFM/MrTl660GCnaZCKOrAxsiMGKz4V09R2fU4pQvx3jjRiQIwQCdXfctI7+9mW/C7odqs3eGWdwWP5TMUfIKVs6hp+0gcWFRSLZSOVahrJ66SS15XkWkxAT0lHvsovPJKBr/pP2HnTd1jiMfiYCNYwU6Uq5ezmosicAWHM/1h5Ang3cf4rpb7nXy3rnP9JeBNO71CsRIjYH3Du+2Q7cSkOGMl6x41hHrBikNpoQzqp93rfYwIDSKQtcBNODgR32m105B2dbdHRp/ktf68nnFeD0RZfX3w0JFYP46ni8T2Pm0wmk5mWD+iJSrsADAAA", "length": 255}}}
HTTP 403
[Asserts]
jsonpath "$.error" contains "1.1.0"

DELETE {{base}}/repository/{{h1}}/preuve-outil/-rev/{{rev2}}
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.ok" == true

GET {{base}}/repository/{{h1}}/preuve-outil
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404
[Asserts]
jsonpath "$.error" exists

DELETE {{base}}/api/v1/security/users/local/{{dev}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{role}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/privileges/{{priv}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

# npm logout.
DELETE {{base}}/repository/{{h1}}/-/user/token/{{jeton}}
Authorization: Bearer {{jeton}}
HTTP 200
[Asserts]
status == 200

GET {{base}}/repository/{{h1}}/-/whoami
Authorization: Bearer {{jeton}}
HTTP 401
[Asserts]
status == 401

DELETE {{base}}/api/v1/repositories/{{g}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{h2}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{h1}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
