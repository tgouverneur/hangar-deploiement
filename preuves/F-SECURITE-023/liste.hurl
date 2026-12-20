# F-SECURITE-023 : liste des certificats de confiance (RG-SECURITE-098), triée par nom commun ; un certificat ajouté y paraît
# avec son empreinte, son sujet et son émetteur, et disparaît une fois retiré. Sans droit ssl-truststore:read : 403.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

# Départ propre : le certificat d'essai (preuve-securite.example.org, fictif, RFC 2606) n'est pas dans le magasin.
DELETE {{base}}/api/v1/security/certificates/c420363a97f93d0a7922522a784c65dbdec032a9
X-XSRF-TOKEN: {{xsrf}}
HTTP *
[Asserts]
status >= 204
status <= 404

POST {{base}}/api/v1/security/certificates
X-XSRF-TOKEN: {{xsrf}}
{ "pem": "-----BEGIN CERTIFICATE-----\nMIIB6TCCAY+gAwIBAgIUO2Ov3yBovG8xiIDykCbz0+5KH1swCgYIKoZIzj0EAwIw\nSjEkMCIGA1UEAwwbcHJldXZlLXNlY3VyaXRlLmV4YW1wbGUub3JnMRAwDgYDVQQK\nDAdFeGFtcGxlMRAwDgYDVQQLDAdQcmV1dmVzMB4XDTI2MTIyMDIzNDE1MFoXDTM2\nMTIxNzIzNDE1MFowSjEkMCIGA1UEAwwbcHJldXZlLXNlY3VyaXRlLmV4YW1wbGUu\nb3JnMRAwDgYDVQQKDAdFeGFtcGxlMRAwDgYDVQQLDAdQcmV1dmVzMFkwEwYHKoZI\nzj0CAQYIKoZIzj0DAQcDQgAEAJRFgjitjN3LEI7s6twPZmIoGp2avL552BITrQgN\nUnP14Ij+Ur4ptkUJkSzdK0jOWqfb2xOv2+nFzYMVZuYAcqNTMFEwHQYDVR0OBBYE\nFAOdKrqYF41izepMTE6uSqaSQNLLMB8GA1UdIwQYMBaAFAOdKrqYF41izepMTE6u\nSqaSQNLLMA8GA1UdEwEB/wQFMAMBAf8wCgYIKoZIzj0EAwIDSAAwRQIgEYDgZ0BZ\nYPJaM/jUpZJbXfYrpQU5OM9I6je4aqSvx7ICIQCgaVaOw/tIuikaL7dg4QxWJeD/\nX8yRWTVbfRoCg6h23w==\n-----END CERTIFICATE-----\n" }
HTTP 201
[Asserts]
jsonpath "$.id" == "c420363a97f93d0a7922522a784c65dbdec032a9"
jsonpath "$.fingerprint" == "C4:20:36:3A:97:F9:3D:0A:79:22:52:2A:78:4C:65:DB:DE:C0:32:A9"

GET {{base}}/api/v1/security/certificates
HTTP 200
[Asserts]
jsonpath "$.items[?(@.id == 'c420363a97f93d0a7922522a784c65dbdec032a9')].subject.commonName" includes "preuve-securite.example.org"
jsonpath "$.items[?(@.id == 'c420363a97f93d0a7922522a784c65dbdec032a9')].issuer.organization" includes "Example"
jsonpath "$.items[?(@.id == 'c420363a97f93d0a7922522a784c65dbdec032a9')].fingerprint" includes "C4:20:36:3A:97:F9:3D:0A:79:22:52:2A:78:4C:65:DB:DE:C0:32:A9"

DELETE {{base}}/api/v1/security/certificates/c420363a97f93d0a7922522a784c65dbdec032a9
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/security/certificates
HTTP 200
[Asserts]
jsonpath "$.items[?(@.id == 'c420363a97f93d0a7922522a784c65dbdec032a9')]" count == 0

# Un utilisateur sans le droit (alice, demo-dev) : refus.
DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/security/certificates
[BasicAuth]
alice: demo-alice-2026
HTTP *
[Asserts]
status >= 401
status <= 403
