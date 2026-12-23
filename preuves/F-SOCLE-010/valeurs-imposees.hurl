# F-SOCLE-010 (RG-SOCLE-010, RG-SOCLE-130, RG-SOCLE-140) : sans réglage, la création de scripts est interdite et
# l'encadrement des pages refusé (X-Frame-Options: DENY, RG-SOCLE-084) ; le réglage de l'assistant de premier démarrage
# n'existe plus (X-014, D-032 : le setup ne se passe pas) et n'est plus montré ; valeurs lues dans les informations
# système de chaque instance (section hangar-properties).
# Vérification SOCLE (rattrapage F, 2026-12-22) ; mise à jour à la vérification SOCLE X-012 à X-017 (2026-12-22).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/system-information/instances
HTTP 200
[Captures]
i1: jsonpath "$.items[0].id"
i2: jsonpath "$.items[1].id"
[Asserts]
jsonpath "$.items" count == 2

GET {{base}}/api/v1/system-information/instances/{{i1}}
HTTP 200
[Asserts]
jsonpath "$['hangar-properties']['hangar.onboarding.enabled']" not exists
jsonpath "$['hangar-properties']['hangar.scripts.allow-creation']" == "false"
jsonpath "$['hangar-properties']['hangar.http.deny-frame']" == "true"

GET {{base}}/api/v1/system-information/instances/{{i2}}
HTTP 200
[Asserts]
jsonpath "$['hangar-properties']['hangar.onboarding.enabled']" not exists
jsonpath "$['hangar-properties']['hangar.scripts.allow-creation']" == "false"
jsonpath "$['hangar-properties']['hangar.http.deny-frame']" == "true"

GET {{base}}/api/v1/session
HTTP 200
[Asserts]
header "X-Frame-Options" == "DENY"

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
