# F-SOCLE-025 : les fichiers des écrans sont compressés en gzip pour un client qui l'accepte, au-delà de 512 octets
# (RG-SOCLE-052, RG-SOCLE-053) ; sans Accept-Encoding, aucun encodage.
GET {{base}}/
HTTP 200
[Captures]
script: xpath "string(//script[contains(@src,'main-')]/@src)"

GET {{base}}/{{script}}
Accept-Encoding: gzip
HTTP 200
[Asserts]
header "Content-Encoding" == "gzip"
header "Vary" contains "Accept-Encoding"

GET {{base}}/{{script}}
HTTP 200
[Asserts]
header "Content-Encoding" not exists
bytes count > 512
