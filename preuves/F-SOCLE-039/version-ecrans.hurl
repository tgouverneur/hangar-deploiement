# F-SOCLE-039 : les écrans reçoivent la version, la révision et l'horodatage de construction de Hangar, sans édition
# (RG-SOCLE-025, RG-SOCLE-026 ; transport : About de COQUILLE).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/ui/about
HTTP 200
[Asserts]
jsonpath "$.version" matches /^\d+\.\d+\.\d+/
jsonpath "$.revision" matches /^[0-9a-f]{7,}$/
jsonpath "$.builtOn" matches /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}/
jsonpath "$.edition" not exists

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
