# F-CONTENU-088 : API, créer une étiquette (Q-CONTENU-002) : 201 avec ses attributs ; même nom à la casse près → 409
# contenu.tag.name-taken (cas C100) ; nom invalide (« _essai ») → 400 ; un compte sans tags:write → 403 ; relue par GET.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/tags
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-tag-{{newUuid}}", "attributes": {"branch": "main", "pipeline": 142}}
HTTP 201
[Captures]
t: jsonpath "$.name"
id: jsonpath "$.name" regex "preuve-tag-(.*)"
[Asserts]
jsonpath "$.attributes.pipeline" == 142
jsonpath "$.createdAt" exists

GET {{base}}/api/v1/tags/{{t}}
HTTP 200
[Asserts]
jsonpath "$.name" == "{{t}}"
jsonpath "$.attributes.branch" == "main"

POST {{base}}/api/v1/tags
X-XSRF-TOKEN: {{xsrf}}
{"name": "PREUVE-TAG-{{id}}"}
HTTP 409
[Asserts]
jsonpath "$.code" == "contenu.tag.name-taken"

POST {{base}}/api/v1/tags
X-XSRF-TOKEN: {{xsrf}}
{"name": "_essai"}
HTTP 400
[Asserts]
jsonpath "$.code" == "request.invalid"

# Aucun privilège prédéfini pour les étiquettes (l'origine n'en a pas en CORE) : un privilège « application » tags:read.
POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-tags-read-{{newUuid}}", "description": "preuve", "type": "application", "properties": {"domain": "tags", "actions": ["read"]}}
HTTP 201
[Captures]
priv: jsonpath "$.name"
[Asserts]
jsonpath "$.permission" == "tags:read"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-tags-lecture-{{newUuid}}", "name": "Preuve tags lecture {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["{{priv}}"], "roles": []}
HTTP 201
[Captures]
role: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Tags", "email": "preuve-tags@example.org", "status": "active", "password": "preuve-preuve-tags", "roles": ["{{role}}"]}
HTTP 201
[Captures]
u: jsonpath "$.userId"

POST {{base}}/api/v1/tags
Content-Type: application/json
[BasicAuth]
{{u}}: preuve-preuve-tags
[Options]
retry: 20
retry-interval: 300
```
{"name": "preuve-interdite-{{t}}"}
```
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

GET {{base}}/api/v1/tags/{{t}}
[BasicAuth]
{{u}}: preuve-preuve-tags
HTTP 200
[Asserts]
jsonpath "$.name" == "{{t}}"

DELETE {{base}}/api/v1/security/users/local/{{u}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{role}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/privileges/{{priv}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/tags/{{t}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
