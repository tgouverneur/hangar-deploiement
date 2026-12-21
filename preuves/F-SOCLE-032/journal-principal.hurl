# F-SOCLE-032 : journal principal de chaque instance (RG-SOCLE-065, RG-SOCLE-074) : « <date> <niveau> [<fil>] <nœud>
# <utilisateur> <classe> - <message> », dans le dossier de l'instance ; ses lignes portent son nom de nœud, jamais celui de
# l'autre.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/logs/instances
HTTP 200
[Captures]
i1: jsonpath "$.items[0].id"
n1: jsonpath "$.items[0].name"
n2: jsonpath "$.items[1].name"

GET {{base}}/api/v1/logs/instances/{{i1}}/files/content?name=hangar.log&last=102400
HTTP 200
[Asserts]
body matches "\\d{4}-\\d{2}-\\d{2} \\d{2}:\\d{2}:\\d{2},\\d{3}[+-]\\d{4} (INFO |WARN |ERROR|DEBUG|TRACE) \\[[^\\]]+\\] {{n1}} \\S+ \\S+ - "
body not contains "] {{n2}} "

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
