# F-SECURITE-026 : détail d'un certificat (RG-SECURITE-098) : sujet, émetteur, numéro de série, dates de validité, empreinte
# SHA-1 et texte PEM ; un identifiant inconnu : 404.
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

GET {{base}}/api/v1/security/certificates/c420363a97f93d0a7922522a784c65dbdec032a9
HTTP 200
[Asserts]
jsonpath "$.subject.commonName" == "preuve-securite.example.org"
jsonpath "$.subject.organization" == "Example"
jsonpath "$.subject.organizationalUnit" == "Preuves"
jsonpath "$.issuer.commonName" == "preuve-securite.example.org"
jsonpath "$.serialNumber" isString
jsonpath "$.issuedOn" startsWith "2026-12-20"
jsonpath "$.expiresOn" startsWith "2036-12-17"
jsonpath "$.fingerprint" == "C4:20:36:3A:97:F9:3D:0A:79:22:52:2A:78:4C:65:DB:DE:C0:32:A9"
jsonpath "$.pem" contains "BEGIN CERTIFICATE"

GET {{base}}/api/v1/security/certificates/0000000000000000000000000000000000000000
HTTP 404
[Asserts]
jsonpath "$.status" == 404

DELETE {{base}}/api/v1/security/certificates/c420363a97f93d0a7922522a784c65dbdec032a9
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

