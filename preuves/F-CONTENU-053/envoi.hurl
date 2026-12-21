# F-CONTENU-053 : envoi apt par l'API d'envoi de CONTENU (celle de l'écran Upload) d'un paquet construit par dpkg-deb avec
# la compression par défaut de dpkg récent (control.tar.zst, data.tar.zst) : lu (Package, Version, Architecture), rangé à
# pool/p/preuve-zst/preuve-zst_1.0_amd64.deb (RG-CONTENU-080), servi par le dépôt, trouvé par la recherche et listé dans
# les métadonnées apt (D-023). Paquet sans champ Architecture refusé (400 contenu.upload.apt-field).
# Clé de signature : la paire ed25519 de la preuve F-FORMATS-043 (identité preuve-apt@example.org), sans valeur.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "apt", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "apt": {"distribution": "stable"}, "aptSigning": {"privateKey": "-----BEGIN PGP PRIVATE KEY BLOCK-----\n\nlFgEayf81RYJKwYBBAHaRw8BAQdAL6ozXrJVDjXPmSNEKwbOYDO1x5PUbPhWXQZX\nPlt2ZzIAAPoD3AAg9r7976fZ47Tips9+YDcrRD/3hCMU3zuEhA3o3hJxtDJQcmV1\ndmUgYXB0IEhhbmdhciAoZXNzYWkpIDxwcmV1dmUtYXB0QGV4YW1wbGUub3JnPoiQ\nBBMWCgA4FiEEQumfHOYPHT8oGDKoa9mYgZ6DU8sFAmsn/NUCGwMFCwkIBwIGFQoJ\nCAsCBBYCAwECHgECF4AACgkQa9mYgZ6DU8v+hQEAusIxgSOlLBdA3ku8dP68LUUl\neyPfXQkGruJSPvFs24oBAMrIkry7oArKQA65HuxZBIFFbw5fHVg5wyVfLFp64B4D\n=9CmL\n-----END PGP PRIVATE KEY BLOCK-----\n", "passphrase": null}}
HTTP 201
[Captures]
n: jsonpath "$.name"

POST {{base}}/api/v1/components?repository={{n}}
X-XSRF-TOKEN: {{xsrf}}
[MultipartFormData]
apt.asset1: file,preuve-zst_1.0_amd64.deb; application/vnd.debian.binary-package
HTTP 201
[Asserts]
jsonpath "$.paths[0]" == "/pool/p/preuve-zst/preuve-zst_1.0_amd64.deb"

GET {{base}}/repository/{{n}}/pool/p/preuve-zst/preuve-zst_1.0_amd64.deb
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
bytes count == 602

GET {{base}}/api/v1/search/components?repository={{n}}&name=preuve-zst
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].format" == "apt"
jsonpath "$.items[0].version" == "1.0"

GET {{base}}/repository/{{n}}/dists/stable/main/binary-amd64/Packages
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 300
HTTP 200
[Asserts]
body contains "Package: preuve-zst"
body contains "Filename: pool/p/preuve-zst/preuve-zst_1.0_amd64.deb"

POST {{base}}/api/v1/components?repository={{n}}
X-XSRF-TOKEN: {{xsrf}}
[MultipartFormData]
apt.asset1: file,sans-architecture.deb; application/vnd.debian.binary-package
HTTP 400
[Asserts]
jsonpath "$.code" == "contenu.upload.apt-field"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
