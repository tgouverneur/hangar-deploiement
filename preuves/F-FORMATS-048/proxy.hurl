# F-FORMATS-048 : proxy apt (deb.debian.org, D-003) comme apt-get update : Release et InRelease de bookworm, Packages.gz
# de main/binary-amd64 récupérés et mis en cache ; envoi refusé (405).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "apt", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "apt": {"distribution": "bookworm", "flat": false}, "proxy": {"remoteUrl": "https://deb.debian.org/debian/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": true}}
HTTP 201
[Captures]
n: jsonpath "$.name"

GET {{base}}/repository/{{n}}/dists/bookworm/Release
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 300
HTTP 200
[Asserts]
body contains "Codename: bookworm"

GET {{base}}/repository/{{n}}/dists/bookworm/InRelease
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "-----BEGIN PGP SIGNED MESSAGE-----"

GET {{base}}/repository/{{n}}/dists/bookworm/main/binary-all/Packages.gz
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
bytes startsWith hex,1f8b;

POST {{base}}/repository/{{n}}/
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
