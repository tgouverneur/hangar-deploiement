# F-COQUILLE-026 : journal de l'écran : désactivé par défaut côté serveur, le message est ignoré sans erreur (204).
POST {{base}}/api/v1/ui/log-events
{
  "level": "info",
  "logger": "preuve",
  "message": "preuve"
}
HTTP 204
[Asserts]
bytes count == 0
