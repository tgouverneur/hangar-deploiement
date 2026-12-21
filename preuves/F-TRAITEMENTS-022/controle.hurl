# F-TRAITEMENTS-022 : contrôle d'état « Scheduler » (RG-TRAITEMENTS-049), sur chacune des deux instances : présent et
# sain (aucune tâche n'a perdu sa fréquence). Le cas malsain (« {n} task(s) lost their frequency and must be set again: … »)
# demande une tâche sans fréquence en base : essayé à la main à la vérification (livraison.md) et par le serveur.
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
jsonpath "$.checks[?(@.name == 'Scheduler')].healthy" contains true
jsonpath "$.checks[?(@.name == 'Scheduler')]" count == 1

GET {{base}}/api/v1/health/{{i2}}
HTTP 200
[Asserts]
jsonpath "$.checks[?(@.name == 'Scheduler')].healthy" contains true
jsonpath "$.checks[?(@.name == 'Scheduler')]" count == 1
