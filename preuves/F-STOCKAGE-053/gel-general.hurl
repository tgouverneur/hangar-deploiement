# F-STOCKAGE-053 : blocage général des écritures en base pendant le gel (RG-STOCKAGE-111, RG-STOCKAGE-112, E-STOCKAGE-015,
# Q-STOCKAGE-008, cas S55). La confirmation du mot de passe (COQUILLE) n'a pas de refus propre au gel : elle écrit un ticket
# en base ; pendant le gel, cette écriture est arrêtée par le blocage général, 503 server.read-only, sur les deux instances
# (deux appels de suite, répartiteur sans affinité). Une lecture reste servie. Après la levée, la même écriture réussit (201).
# Le cas S56 (grappe gelée vivante : signal de vie, mesures, verrous ; aucune autre table) est rejoué par
# exigences/X-002/stockage-re.py (D-028).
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

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{ "username": "{{utilisateur}}", "password": "{{mot_de_passe}}" }
HTTP 201
[Asserts]
bytes count >= 0

POST {{base}}/api/v1/read-only/freeze
X-XSRF-TOKEN: {{xsrf}}
{ "reason": "preuve F-STOCKAGE-053" }
HTTP 200
[Asserts]
jsonpath "$.frozen" == true

# Le gel est vu par toutes les instances en 5 s au plus (D-009).
POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
[Options]
delay: 5500
{ "username": "{{utilisateur}}", "password": "{{mot_de_passe}}" }
HTTP 503
[Asserts]
jsonpath "$.code" == "server.read-only"

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{ "username": "{{utilisateur}}", "password": "{{mot_de_passe}}" }
HTTP 503
[Asserts]
jsonpath "$.code" == "server.read-only"

# Lectures servies pendant le gel, par les deux instances.
GET {{base}}/api/v1/storages
HTTP 200
[Asserts]
jsonpath "$.items[?(@.name == 'default')]" count == 1

GET {{base}}/api/v1/storages
HTTP 200
[Asserts]
jsonpath "$.items[?(@.name == 'default')]" count == 1

POST {{base}}/api/v1/read-only/release
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.frozen" == false

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
[Options]
delay: 5500
{ "username": "{{utilisateur}}", "password": "{{mot_de_passe}}" }
HTTP 201
[Asserts]
bytes count >= 0

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{ "username": "{{utilisateur}}", "password": "{{mot_de_passe}}" }
HTTP 201
[Asserts]
bytes count >= 0
