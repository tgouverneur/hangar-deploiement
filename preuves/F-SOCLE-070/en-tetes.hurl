# F-SOCLE-070 : en-têtes de sécurité sur toutes les réponses de l'API (nosniff, cadre interdit, pas de cache).
GET {{base}}/api/v1/session
HTTP 200
[Asserts]
header "X-Content-Type-Options" == "nosniff"
header "X-Frame-Options" == "DENY"
header "Cache-Control" contains "no-store"
header "Content-Security-Policy" exists
header "Strict-Transport-Security" not exists
