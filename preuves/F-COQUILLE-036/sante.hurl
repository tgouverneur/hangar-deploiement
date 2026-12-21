# F-COQUILLE-036 : indicateur « contrôles d'état en échec » transmis aux écrans (RG-COQUILLE-062) : vrai dès qu'une instance a
# un contrôle en échec. Sur la pile d'essai, le contrôle « Initial administrator password » échoue (mot de passe initial
# gardé) : l'état le dit, et la santé par instance le confirme.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200

GET {{base}}/api/v1/health
HTTP 200
[Captures]
attention: jsonpath "$.items[?(@.healthy == false)]" count

GET {{base}}/api/v1/ui/state
HTTP 200
[Asserts]
jsonpath "$.values.healthChecksFailed" isBoolean
jsonpath "$.values.healthChecksFailed" == true
variable "attention" > 0
