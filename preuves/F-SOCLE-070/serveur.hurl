# F-SOCLE-070, RG-SOCLE-081, Q-COQUILLE-008 (cas R56) : accès anonyme désactivé, aucune réponse à un visiteur non connecté
# (refusée ou non, identifiants faux compris) ne porte l'en-tête Server ; un utilisateur connecté le reçoit ; accès
# anonyme activé, tout le monde le reçoit. Le jeton anti-CSRF du premier cookie sert jusqu'au bout (une nouvelle
# connexion ne le remplace pas). L'état de l'accès anonyme de la pile est remis à la fin.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/security/anonymous
HTTP 200
[Captures]
avant: jsonpath "$.enabled"
anonyme: jsonpath "$.userId"
royaume: jsonpath "$.realm"

PUT {{base}}/api/v1/security/anonymous
X-XSRF-TOKEN: {{xsrf}}
{
  "enabled": false,
  "userId": "{{anonyme}}",
  "realm": "{{royaume}}"
}
HTTP 200
[Asserts]
jsonpath "$.enabled" == false

# Connecté : l'en-tête Server est là, même sur un refus (404).
GET {{base}}/api/v1/ui/about
HTTP 200
[Asserts]
header "Server" matches /^Hangar\/.+/

GET {{base}}/api/v1/inconnu-preuve-r56
HTTP 404
[Asserts]
header "Server" matches /^Hangar\/.+/

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

# Non connecté, accès anonyme désactivé (vu par toutes les instances en 5 s au plus) : refus sans Server. Chaque requête
# non connectée est réessayée : le répartiteur peut l'envoyer à l'autre instance, qui a jusqu'à 5 s pour relire le réglage.
GET {{base}}/api/v1/ui/about
[Options]
retry: 40
retry-interval: 250
HTTP 401
[Asserts]
header "Server" not exists

GET {{base}}/api/v1/session
[Options]
retry: 40
retry-interval: 250
HTTP 200
[Asserts]
jsonpath "$.authenticated" == false
header "Server" not exists

POST {{base}}/api/v1/session
[Options]
retry: 40
retry-interval: 250
{
  "username": "{{utilisateur}}",
  "password": "pas-le-bon-mot-de-passe"
}
HTTP 401
[Asserts]
header "Server" not exists

GET {{base}}/repository/inconnu-preuve-r56/
[Options]
retry: 40
retry-interval: 250
HTTP *
[Asserts]
status >= 400
header "Server" not exists

# Accès anonyme activé : tout visiteur reçoit l'en-tête Server.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200

PUT {{base}}/api/v1/security/anonymous
X-XSRF-TOKEN: {{xsrf}}
{
  "enabled": true,
  "userId": "{{anonyme}}",
  "realm": "{{royaume}}"
}
HTTP 200
[Asserts]
jsonpath "$.enabled" == true

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/session
[Options]
retry: 40
retry-interval: 250
HTTP 200
[Asserts]
header "Server" matches /^Hangar\/.+/

# Remise de l'état d'avant.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200

PUT {{base}}/api/v1/security/anonymous
X-XSRF-TOKEN: {{xsrf}}
{
  "enabled": {{avant}},
  "userId": "{{anonyme}}",
  "realm": "{{royaume}}"
}
HTTP 200

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
