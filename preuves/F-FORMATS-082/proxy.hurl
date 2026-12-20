# F-FORMATS-082 : proxy PyPI (pypi.org et files.pythonhosted.org, D-003, Q-FORMATS-006) comme pip : index simple du
# projet « six » servi avec des liens vers le proxy, nom normalisé (301), fichier récupéré et mis en cache (composant
# de CONTENU, D-023), envoi refusé (405).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "pypi", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "proxy": {"remoteUrl": "https://pypi.org/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": true}}
HTTP 201
[Captures]
n: jsonpath "$.name"

GET {{base}}/repository/{{n}}/simple/six/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 300
HTTP 200
[Captures]
lien: xpath "string(//a[contains(@href,'six-1.16.0-py2.py3-none-any.whl')]/@href)"
[Asserts]
body contains "six-1.16.0-py2.py3-none-any.whl"
body not contains "files.pythonhosted.org"
xpath "string(//a[contains(@href,'six-1.16.0-py2.py3-none-any.whl')]/@href)" contains "/repository/{{n}}/"

GET {{base}}/repository/{{n}}/simple/Six
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 301
[Asserts]
header "Location" contains "/simple/six/"

GET {{base}}/repository/{{n}}/packages/six/six-1.16.0-py2.py3-none-any.whl
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
sha256 == hex,8abb2f1d86890a2dfb989f9a77cfcfd3e47c2a354b01111771326f8aa26e0254;

GET {{base}}/api/v1/search/components?repository={{n}}
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "six"

PUT {{base}}/repository/{{n}}/packages/six/x.whl
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
x
```
HTTP 405
[Asserts]
header "Allow" contains "GET"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
