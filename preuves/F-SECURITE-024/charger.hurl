# F-SECURITE-024 : charger le certificat d'un serveur puis l'approuver (RG-SECURITE-100, RG-SECURITE-101, RG-SECURITE-104),
# chargement réussi contre le serveur TLS d'essai de la pile (service serveur-tls, Q-COQUILLE-009 : certificats autosignés
# tirés à chaque démarrage, OU HTTPS sur 443, OU LDAPS sur 636). Adresse complète ou hôte seul : 443 ; ldaps sans port : 636.
# Le certificat lu est ajouté au magasin de confiance (201), listé, refusé une seconde fois (409), dit « déjà approuvé » à la
# lecture suivante, puis retiré (204) : état de la pile remis.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/security/certificates/preview-server
X-XSRF-TOKEN: {{xsrf}}
{"host": "ldaps://serveur-tls"}
HTTP 200
[Asserts]
jsonpath "$.subject.commonName" == "serveur-tls"
jsonpath "$.subject.organizationalUnit" == "LDAPS"

POST {{base}}/api/v1/security/certificates/preview-server
X-XSRF-TOKEN: {{xsrf}}
{"host": "https://serveur-tls/un/chemin"}
HTTP 200
[Captures]
id: jsonpath "$.id"
pem: jsonpath "$.pem"
[Asserts]
jsonpath "$.id" matches /^[0-9a-f]{40}$/
jsonpath "$.subject.commonName" == "serveur-tls"
jsonpath "$.subject.organization" == "Hangar essai"
jsonpath "$.subject.organizationalUnit" == "HTTPS"
jsonpath "$.pem" startsWith "-----BEGIN CERTIFICATE-----"

# Reste d'une passe interrompue : retiré s'il est là (204), sinon 404.
DELETE {{base}}/api/v1/security/certificates/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP *
[Asserts]
status >= 204
status <= 404

POST {{base}}/api/v1/security/certificates/preview-server
X-XSRF-TOKEN: {{xsrf}}
{"host": "serveur-tls"}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{id}}"
jsonpath "$.alreadyTrusted" == false

POST {{base}}/api/v1/security/certificates
X-XSRF-TOKEN: {{xsrf}}
{"pem": "{{pem}}"}
HTTP 201
[Asserts]
jsonpath "$.id" == "{{id}}"
jsonpath "$.subject.commonName" == "serveur-tls"

GET {{base}}/api/v1/security/certificates
HTTP 200
[Asserts]
jsonpath "$.items[?(@.id == '{{id}}')].subject.organizationalUnit" includes "HTTPS"

POST {{base}}/api/v1/security/certificates
X-XSRF-TOKEN: {{xsrf}}
{"pem": "{{pem}}"}
HTTP 409
[Asserts]
jsonpath "$.code" == "securite.certificate.duplicate"

POST {{base}}/api/v1/security/certificates/preview-server
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 10
retry-interval: 1000
{"host": "serveur-tls", "port": 443}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{id}}"
jsonpath "$.alreadyTrusted" == true

DELETE {{base}}/api/v1/security/certificates/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/security/certificates/{{id}}
[Options]
retry: 10
retry-interval: 1000
HTTP 404
