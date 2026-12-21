# F-COQUILLE-007, cas C68 (RG-COQUILLE-014, RG-COQUILLE-015, Q-STOCKAGE-009, RG-STOCKAGE-112, E-STOCKAGE-017) : pendant
# le gel de la grappe, la confirmation du bon mot de passe est refusée, 503 server.read-only avec le message que la fenêtre
# affiche, sans ticket, sur les deux instances (deux appels de suite, répartiteur sans affinité) ; la session reste ouverte ;
# après la levée du gel, le ticket est rendu. La fenêtre elle-même est prouvée par la preuve d'écran.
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

POST {{base}}/api/v1/read-only/freeze
X-XSRF-TOKEN: {{xsrf}}
{ "reason": "preuve F-COQUILLE-007 (C68)" }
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
jsonpath "$.detail" == "The server is in read-only mode; changes are refused for now."
jsonpath "$.ticket" not exists

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{ "username": "{{utilisateur}}", "password": "{{mot_de_passe}}" }
HTTP 503
[Asserts]
jsonpath "$.code" == "server.read-only"
jsonpath "$.ticket" not exists

GET {{base}}/api/v1/session
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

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
jsonpath "$.ticket" startsWith "tk-"

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{ "username": "{{utilisateur}}", "password": "{{mot_de_passe}}" }
HTTP 201
[Asserts]
jsonpath "$.ticket" startsWith "tk-"
