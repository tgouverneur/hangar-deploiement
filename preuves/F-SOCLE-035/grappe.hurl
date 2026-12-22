# F-SOCLE-035 (RG-SOCLE-070, RG-SOCLE-071, RG-SOCLE-074) : chaque instance a son journal de grappe (cluster.log) ; il reçoit
# l'arrivée de l'instance dans la grappe, avec son nom de nœud, et l'application par chaque instance d'une modification de
# la configuration partagée (ici l'ajout d'un hôte distant permis, F-SOCLE-075) ; ces messages ne vont pas dans le journal
# principal.
# Vérification SOCLE (rattrapage F, 2026-12-22).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/logs/instances
HTTP 200
[Captures]
i1: jsonpath "$.items[0].id"
i2: jsonpath "$.items[1].id"
n1: jsonpath "$.items[0].name"
n2: jsonpath "$.items[1].name"

GET {{base}}/api/v1/logs/instances/{{i1}}/files/content?name=cluster.log&from=0
HTTP 200
[Asserts]
body contains "Instance {{n1}} joined the cluster (phase "
body not contains "Instance {{n2}} joined"
body matches "\\d{4}-\\d{2}-\\d{2} \\d{2}:\\d{2}:\\d{2},\\d{3}[+-]\\d{4} INFO  \\[[^\\]]+\\] {{n1}} \\S+ \\S+ - Instance {{n1}} joined the cluster"

GET {{base}}/api/v1/logs/instances/{{i2}}/files/content?name=cluster.log&from=0
HTTP 200
[Asserts]
body contains "Instance {{n2}} joined the cluster (phase "
body not contains "Instance {{n1}} joined"

# Modification de la configuration partagée : chaque instance l'applique (D-009 : en 5 s au plus) et l'écrit à son journal
# de grappe.
POST {{base}}/api/v1/remote-hosts
X-XSRF-TOKEN: {{xsrf}}
{"host": "grappe-{{newUuid}}.verif-socle.example.org"}
HTTP 201
[Captures]
hote: jsonpath "$.host"

GET {{base}}/api/v1/logs/instances/{{i1}}/files/content?name=cluster.log&last=102400
[Options]
retry: 10
retry-interval: 1000
HTTP 200
[Asserts]
body contains "Shared setting socle.remote-host.{{hote}} applied"

GET {{base}}/api/v1/logs/instances/{{i2}}/files/content?name=cluster.log&last=102400
[Options]
retry: 10
retry-interval: 1000
HTTP 200
[Asserts]
body contains "Shared setting socle.remote-host.{{hote}} applied"

GET {{base}}/api/v1/logs/instances/{{i1}}/files/content?name=hangar.log&last=102400
HTTP 200
[Asserts]
body not contains "joined the cluster"
body not contains "Shared setting socle.remote-host.{{hote}}"

GET {{base}}/api/v1/logs/instances/{{i2}}/files/content?name=hangar.log&last=102400
HTTP 200
[Asserts]
body not contains "joined the cluster"
body not contains "Shared setting socle.remote-host.{{hote}}"

DELETE {{base}}/api/v1/remote-hosts/{{hote}}
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 5
retry-interval: 1000
HTTP 204

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
