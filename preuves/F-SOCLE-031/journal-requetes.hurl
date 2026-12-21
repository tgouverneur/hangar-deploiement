# F-SOCLE-031 : journal des requêtes HTTP de chaque instance (RG-SOCLE-067), dans son dossier sur le volume partagé et
# lu par l'écran des journaux (ADMIN) ; chaque ligne finit par le nom du nœud qui a servi la requête (RG-SOCLE-074,
# Q-SOCLE-006) : celui de l'instance lue, jamais celui de l'autre.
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
[Asserts]
jsonpath "$.items" count == 2

GET {{base}}/api/v1/logs/instances/{{i1}}/files/content?name=request.log&last=102400
HTTP 200
[Asserts]
body matches "\"(GET|POST|PUT|DELETE|HEAD) /[^\\n]*HTTP/1\\.1\" \\d{3} [^\\n]*\\] {{n1}}\\n"
body not contains "] {{n2}}\n"

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
