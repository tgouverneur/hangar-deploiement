# F-SOCLE-038 : version et révision de l'application, lues par About et l'en-tête Server de l'API.
GET {{base}}/api/v1/ui/about
HTTP 200
[Captures]
v: jsonpath "$.version"
[Asserts]
jsonpath "$.revision" matches /^[0-9a-f]{7,}$/

GET {{base}}/api/v1/session
HTTP 200
[Asserts]
header "Server" == "Hangar/{{v}}"
