# F-FORMATS-004 : requêtes conditionnelles : If-None-Match avec l'ETag rendu → 304 ; If-Modified-Since postérieur → 304 ;
# ETag différent → 200.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/repository/demo-raw/docs/guide.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Captures]
etag: header "ETag"
lm: header "Last-Modified"

GET {{base}}/repository/demo-raw/docs/guide.txt
If-None-Match: {{etag}}
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 304
[Asserts]
bytes count == 0
header "ETag" == "{{etag}}"

GET {{base}}/repository/demo-raw/docs/guide.txt
If-Modified-Since: {{lm}}
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 304
[Asserts]
bytes count == 0
header "ETag" == "{{etag}}"

GET {{base}}/repository/demo-raw/docs/guide.txt
If-None-Match: "autre"
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
bytes count > 0
