# F-SECURITE-027 : retirer un certificat (RG-SECURITE-102) ; refusé pendant le gel en lecture seule (F-ADMIN-102), permis une
# fois le gel levé ; retirer un certificat absent : 404.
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

POST {{base}}/api/v1/read-only/freeze
X-XSRF-TOKEN: {{xsrf}}
{ "reason": "preuve F-SECURITE-027" }
HTTP 200
[Asserts]
jsonpath "$.frozen" == true

DELETE {{base}}/api/v1/security/certificates/c420363a97f93d0a7922522a784c65dbdec032a9
X-XSRF-TOKEN: {{xsrf}}
[Options]
delay: 5500
HTTP *
[Asserts]
status >= 409
status <= 503
body contains "read-only"

POST {{base}}/api/v1/read-only/release
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.frozen" == false

GET {{base}}/api/v1/security/certificates/c420363a97f93d0a7922522a784c65dbdec032a9
HTTP 200
[Asserts]
jsonpath "$.id" == "c420363a97f93d0a7922522a784c65dbdec032a9"

DELETE {{base}}/api/v1/security/certificates/c420363a97f93d0a7922522a784c65dbdec032a9
X-XSRF-TOKEN: {{xsrf}}
[Options]
delay: 5500
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/security/certificates/c420363a97f93d0a7922522a784c65dbdec032a9
HTTP 404
[Asserts]
jsonpath "$.status" == 404

DELETE {{base}}/api/v1/security/certificates/c420363a97f93d0a7922522a784c65dbdec032a9
X-XSRF-TOKEN: {{xsrf}}
HTTP 404
[Asserts]
jsonpath "$.status" == 404
