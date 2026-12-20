# F-FORMATS-041 à -047, -049, -061 : dépôt apt hosted, comme le client apt et curl :
# envoi de deux versions d'un .deb (POST à la racine, 201, chemin pool/…), reconstruction différée des métadonnées
# (Packages, Packages.gz, Release, InRelease, Release.gpg signés), toutes les versions listées (Q-FORMATS-002),
# clé publique à repository-key.gpg (Q-FORMATS-003, jamais la clé privée), paquet invalide refusé (400), reconstruction
# à la demande (POST rebuild-indexes), instantané (MKCOL, GET, DELETE), méthode refusée (405), tâche « Apt: rebuild
# metadata », et paquet visible dans la recherche de CONTENU (D-023).
# Clé de signature : paire ed25519 générée pour cette seule preuve (identité preuve-apt@example.org), sans valeur.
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
[Asserts]
jsonpath "$.aptSigning.privateKey" == "********"

# Avant tout envoi : métadonnées absentes, 404 (et reconstruction programmée).
GET {{base}}/repository/{{n}}/dists/stable/Release
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
HTTP 404

POST {{base}}/repository/{{n}}/
Content-Type: application/vnd.debian.binary-package
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
file,preuve-outil_1.0_amd64.deb;
HTTP 201

POST {{base}}/repository/{{n}}/
Content-Type: application/vnd.debian.binary-package
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
file,preuve-outil_1.1_amd64.deb;
HTTP 201

POST {{base}}/repository/{{n}}/
Content-Type: application/vnd.debian.binary-package
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
file,pas-un-paquet.deb;
HTTP 400
[Asserts]
body contains "control file"

GET {{base}}/repository/{{n}}/pool/p/preuve-outil/preuve-outil_1.0_amd64.deb
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
bytes count == 780

# Reconstruction différée (environ 2 s) : les deux versions listées.
GET {{base}}/repository/{{n}}/dists/stable/main/binary-amd64/Packages
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 60
retry-interval: 500
HTTP 200
[Asserts]
body contains "Package: preuve-outil"
body contains "Version: 1.0"
body contains "Version: 1.1"
body contains "Filename: pool/p/preuve-outil/preuve-outil_1.1_amd64.deb"

GET {{base}}/repository/{{n}}/dists/stable/main/binary-amd64/Packages.gz
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
bytes startsWith hex,1f8b;

GET {{base}}/repository/{{n}}/dists/stable/Release
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "Suite: stable"
body contains "Architectures: amd64"
body contains "main/binary-amd64/Packages"
body contains "SHA256:"

GET {{base}}/repository/{{n}}/dists/stable/InRelease
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "-----BEGIN PGP SIGNED MESSAGE-----"
body contains "-----BEGIN PGP SIGNATURE-----"

GET {{base}}/repository/{{n}}/dists/stable/Release.gpg
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "-----BEGIN PGP SIGNATURE-----"

# Clé publique (Q-FORMATS-003) ; jamais la clé privée.
GET {{base}}/repository/{{n}}/repository-key.gpg
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
header "Content-Type" contains "application/pgp"
body contains "-----BEGIN PGP PUBLIC KEY BLOCK-----"
body not contains "PRIVATE"

# Reconstruction à la demande ; autre POST et autre méthode refusés.
POST {{base}}/repository/{{n}}/rebuild-indexes
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
status == 200

POST {{base}}/repository/{{n}}/autre-chose
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 405
[Asserts]
header "Allow" contains "POST"

PUT {{base}}/repository/{{n}}/pool/x.deb
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
x
```
HTTP 405
[Asserts]
header "Allow" contains "GET"

# Instantané : MKCOL, lecture figée, suppression.
MKCOL {{base}}/repository/{{n}}/snapshots/s1
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 201

GET {{base}}/repository/{{n}}/snapshots/s1/dists/stable/Release
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "Suite: stable"

GET {{base}}/repository/{{n}}/snapshots/s1/pool/p/preuve-outil/preuve-outil_1.1_amd64.deb
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
bytes count == 780

DELETE {{base}}/repository/{{n}}/snapshots/s1
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 204

GET {{base}}/repository/{{n}}/snapshots/s1/dists/stable/Release
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404

# D-023 : le paquet envoyé par le client est un composant de CONTENU (recherche).
GET {{base}}/api/v1/search/components?repository={{n}}
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "preuve-outil"
jsonpath "$.items" count == 2

# Tâche « Apt: rebuild metadata » (reconstruction complète).
POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{"kind": "apt.rebuild-metadata", "name": "Preuve {{newUuid}}", "enabled": true, "notifyOn": "failure", "properties": {"repositoryName": "{{n}}", "fullRebuild": "true"}, "frequency": {"kind": "on-demand"}}
HTTP 201
[Captures]
t: jsonpath "$.id"

POST {{base}}/api/v1/tasks/{{t}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 200

GET {{base}}/api/v1/tasks/{{t}}
[Options]
retry: 60
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.lastRun.outcome" == "succeeded"

GET {{base}}/repository/{{n}}/dists/stable/main/binary-amd64/Packages
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "Version: 1.0"
body contains "Version: 1.1"

DELETE {{base}}/api/v1/tasks/{{t}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
