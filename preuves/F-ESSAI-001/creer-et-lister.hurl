# F-ESSAI-001 (fonction factice du socle) : créer une note, puis la retrouver dans la liste (RG-ESSAI-001, RG-ESSAI-004).
POST {{base}}/api/v1/essai/notes
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
{
  "title": "Proof {{newUuid}}",
  "content": "Created by the replayable proof."
}
HTTP 201
[Captures]
titre: jsonpath "$.title"
id: jsonpath "$.id"
[Asserts]
header "Location" == "/api/v1/essai/notes/{{id}}"
jsonpath "$.title" startsWith "Proof "
jsonpath "$.content" == "Created by the replayable proof."

GET {{base}}/api/v1/essai/notes
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Query]
q: {{titre}}
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{id}}"
jsonpath "$.page.totalElements" == 1

# Règle RG-ESSAI-003 : même titre, casse ignorée, refusé.
POST {{base}}/api/v1/essai/notes
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
{
  "title": "{{titre}}"
}
HTTP 409
[Asserts]
jsonpath "$.code" == "essai.note.duplicate-title"
