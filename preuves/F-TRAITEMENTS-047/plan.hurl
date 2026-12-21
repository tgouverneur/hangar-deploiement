# F-TRAITEMENTS-047 : les deux tâches du plan de réparation, servies par le serveur de Hangar (RG-TRAITEMENTS-077 à
# RG-TRAITEMENTS-079, D-020 ; cas T58, T59). Les deux types sont déclarés (le travail est celui de STOCKAGE, F-STOCKAGE-070) :
# « Prepare repair plan » (unique, toujours « On demand », avertissement, champ « Period » qui part de « recent ») et
# « Apply repair plans » (bloc « Repair plan », non modifiable). La démonstration ([demo], qui précède le rejeu) a déjà une
# tâche de préparation : le type n'est plus proposé, une seconde est refusée (409), même avec une autre fréquence ; la
# fréquence de celle qui existe est « On demand ». Le résumé des plans (bloc « Repair plan » de l'écran) répond au contrat.
# Le contenu des plans et leur application sont prouvés par F-STOCKAGE-070. Rien n'est créé ni changé.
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

GET {{base}}/api/v1/task-kinds?size=100
HTTP 200
[Asserts]
jsonpath "$.items[?(@.id == 'repair-plan.prepare')]" count == 1
jsonpath "$.items[?(@.id == 'repair-plan.prepare')].label" nth 0 == "Prepare repair plan"
jsonpath "$.items[?(@.id == 'repair-plan.prepare')].singleton" nth 0 == true
jsonpath "$.items[?(@.id == 'repair-plan.prepare')].creatable" nth 0 == false
jsonpath "$.items[?(@.id == 'repair-plan.prepare')].topBanner" nth 0 == "Use this task to list the differences between the stored files and the database."
jsonpath "$.items[?(@.id == 'repair-plan.prepare')].fields[?(@.id == 'period')].label" nth 0 == "Period"
jsonpath "$.items[?(@.id == 'repair-plan.prepare')].fields[?(@.id == 'period')].initialValue" nth 0 == "recent"
jsonpath "$.items[?(@.id == 'repair-plan.prepare')].fields[?(@.id == 'period')].helpText" nth 0 == "Only check files added during this period."
jsonpath "$.items[?(@.id == 'repair-plan.apply')]" count == 1
jsonpath "$.items[?(@.id == 'repair-plan.apply')].label" nth 0 == "Apply repair plans"
jsonpath "$.items[?(@.id == 'repair-plan.apply')].topBanner" nth 0 == "Use this task to list the differences between the stored files and the database."
jsonpath "$.items[?(@.id == 'repair-plan.apply')].fields[?(@.id == 'plan')].label" nth 0 == "Repair plan"
jsonpath "$.items[?(@.id == 'repair-plan.apply')].fields[?(@.id == 'plan')].readOnly" nth 0 == true

# La tâche de préparation de la démonstration : toujours « On demand ».
GET {{base}}/api/v1/tasks?kind=repair-plan.prepare
HTTP 200
[Captures]
prep: jsonpath "$.items[0].id"
[Asserts]
jsonpath "$.items" count == 1

GET {{base}}/api/v1/tasks/{{prep}}
HTTP 200
[Asserts]
jsonpath "$.kind" == "repair-plan.prepare"
jsonpath "$.frequency.kind" == "on-demand"

# Une seconde tâche de préparation (même demandée chaque jour) : refusée.
POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "repair-plan.prepare", "name": "Second repair plan", "enabled": true, "notifyOn": "failure",
  "properties": { "period": "recent", "periodDays": "0", "periodHours": "0", "periodMinutes": "30" },
  "frequency": { "kind": "daily", "startAt": "2030-01-01T02:00:00Z" } }
HTTP 409
[Asserts]
jsonpath "$.code" == "traitements.repair-plan.exists"
jsonpath "$.detail" == "A repair plan task already exists."

GET {{base}}/api/v1/tasks?kind=repair-plan.prepare
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

# Bloc « Repair plan » : résumé des plans préparés (nombres, dates ou null).
GET {{base}}/api/v1/repair-plans/summary
HTTP 200
[Asserts]
jsonpath "$.plans" isInteger
jsonpath "$.stores" isInteger
jsonpath "$.repositories" isInteger
jsonpath "$.plans" >= 0
