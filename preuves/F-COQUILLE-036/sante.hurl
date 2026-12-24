# F-COQUILLE-036 : indicateur « contrôles d'état en échec » transmis aux écrans (RG-COQUILLE-061, RG-COQUILLE-062) : vrai dès
# qu'une instance a un contrôle en échec. La preuve met elle-même un contrôle en échec, sans supposer l'état de la pile
# (une pile neuve, X-014, n'a plus le contrôle « Initial administrator password » en échec) : la grappe est gelée, le
# contrôle « Read-only mode » passe en attention (RG-ADMIN-052) au plus tard au rejeu suivant (15 s) ; l'état le dit, la
# santé par instance le confirme ; le gel est levé, le contrôle redevient sain.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/read-only/freeze
X-XSRF-TOKEN: {{xsrf}}
{ "reason": "preuve F-COQUILLE-036" }
HTTP 200
[Asserts]
jsonpath "$.frozen" == true

# Contrôles rejoués toutes les 15 s par chaque instance ; l'alerte lit leurs résultats en base, quelle que soit l'instance.
GET {{base}}/api/v1/ui/state
[Options]
retry: 40
retry-interval: 1000
HTTP 200
[Asserts]
jsonpath "$.values.healthChecksFailed" isBoolean
jsonpath "$.values.healthChecksFailed" == true

# Santé par instance : au moins une instance a un contrôle en attention (résultats publiés au plus toutes les 60 s).
GET {{base}}/api/v1/health
[Options]
retry: 90
retry-interval: 1000
HTTP 200
[Asserts]
jsonpath "$.items[?(@.healthy == false)]" count > 0

POST {{base}}/api/v1/read-only/release
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.frozen" == false

GET {{base}}/api/v1/read-only
HTTP 200
[Asserts]
jsonpath "$.frozen" == false
