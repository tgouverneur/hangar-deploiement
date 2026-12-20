# F-SECURITE-024 : charger le certificat d'un serveur (RG-SECURITE-100), refus seulement : hôte invalide, hôte inconnu, serveur
# sans TLS (« No certificate received from <h>:<p> »). Le chargement réussi n'est pas jouable : la pile n'a aucun serveur TLS
# joignable par Hangar (fonction gardée « construite »). Sans le droit ssl-truststore:read : 403.
POST {{base}}/api/v1/security/certificates/preview-server
[BasicAuth]
alice: demo-alice-2026
{ "host": "postgres" }
HTTP 403
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
status == 403

POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/security/certificates/preview-server
X-XSRF-TOKEN: {{xsrf}}
{ "host": "pas un hôte!" }
HTTP 400
[Asserts]
jsonpath "$.errors[0].code" == "securite.certificate.host.invalid"

POST {{base}}/api/v1/security/certificates/preview-server
X-XSRF-TOKEN: {{xsrf}}
{ "host": "nexiste.example.org" }
HTTP 400
[Asserts]
jsonpath "$.errors[0].code" == "securite.certificate.host.unknown"
jsonpath "$.errors[0].message" == "Host nexiste.example.org not found"

POST {{base}}/api/v1/security/certificates/preview-server
X-XSRF-TOKEN: {{xsrf}}
{ "host": "https://postgres:5432/base" }
HTTP 400
[Asserts]
jsonpath "$.errors[0].code" == "securite.certificate.host.no-certificate"
jsonpath "$.errors[0].message" contains "postgres:5432"
