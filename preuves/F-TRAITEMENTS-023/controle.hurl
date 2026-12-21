# F-TRAITEMENTS-023 : contrôle d'état « Pending upgrade tasks » (RG-TRAITEMENTS-051), sur chacune des deux instances :
# présent, sain, « No upgrade task pending for more than 1 day. » (âge par défaut, F-TRAITEMENTS-035). Le cas malsain
# demande une tâche de mise à niveau vieille d'un jour en base : essayé à la main à la vérification (livraison.md).
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200

GET {{base}}/api/v1/logs/instances
HTTP 200
[Captures]
i1: jsonpath "$.items[0].id"
i2: jsonpath "$.items[1].id"
[Asserts]
jsonpath "$.items" count == 2

GET {{base}}/api/v1/health/{{i1}}
HTTP 200
[Asserts]
jsonpath "$.checks[?(@.name == 'Pending upgrade tasks')].message" contains "No upgrade task pending for more than 1 day."
jsonpath "$.checks[?(@.name == 'Pending upgrade tasks')].healthy" contains true

GET {{base}}/api/v1/health/{{i2}}
HTTP 200
[Asserts]
jsonpath "$.checks[?(@.name == 'Pending upgrade tasks')].message" contains "No upgrade task pending for more than 1 day."
jsonpath "$.checks[?(@.name == 'Pending upgrade tasks')].healthy" contains true
