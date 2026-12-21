# F-ADMIN-081, sans session (vérification ADMIN, rattrapage E, 2026-12-21) : support ZIP avec journaux des jours précédents refusé (401).
POST {{base}}/api/v1/support-zips/now
Content-Type: application/json
{"archivedLogsDays": 1}
HTTP 401
[Asserts]
header "Content-Type" not contains "zip"
