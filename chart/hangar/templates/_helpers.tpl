{{/* Names and labels. */}}
{{- define "hangar.fullname" -}}
{{- if contains .Chart.Name .Release.Name -}}
{{- .Release.Name | trunc 50 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name .Chart.Name | trunc 50 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}

{{- define "hangar.labels" -}}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" }}
app.kubernetes.io/name: hangar
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end -}}

{{- define "hangar.selector" -}}
app.kubernetes.io/name: hangar
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "hangar.backend" -}}{{ include "hangar.fullname" . }}-backend{{- end -}}
{{- define "hangar.frontend" -}}{{ include "hangar.fullname" . }}-frontend{{- end -}}
{{- define "hangar.docker" -}}{{ include "hangar.fullname" . }}-docker{{- end -}}

{{- define "hangar.serviceAccount" -}}
{{- if .Values.serviceAccount.create -}}
{{- default (include "hangar.fullname" .) .Values.serviceAccount.name -}}
{{- else -}}
{{- default "default" .Values.serviceAccount.name -}}
{{- end -}}
{{- end -}}

{{- define "hangar.keysSecret" -}}
{{- default (printf "%s-keys" .Release.Name) .Values.secrets.keys.existingSecret -}}
{{- end -}}

{{- define "hangar.storageClaim" -}}
{{- default (printf "%s-files" (include "hangar.fullname" .)) .Values.storage.file.existingClaim -}}
{{- end -}}

{{/*
Image of a role: <registry>/<repository>:<tag>, followed by @<digest> when image.<role>.digest is set. The published
chart sets the digest of the image published with it, and records it in its annotation hangar/<role>-digest: when the
tag is changed to another version, that digest belongs to the published version, not to the tag asked for, and is left
out (the image is pulled by its tag). A digest set by the user is always kept.
*/}}
{{- define "hangar.image" -}}
{{- $img := index .root.Values.image .role -}}
{{- $tag := default .root.Chart.AppVersion $img.tag -}}
{{- $digest := default "" $img.digest -}}
{{- $published := index (default dict .root.Chart.Annotations) (printf "hangar/%s-digest" .role) | default "" -}}
{{- if and $digest (ne $tag .root.Chart.AppVersion) (eq $digest $published) -}}
{{- $digest = "" -}}
{{- end -}}
{{- printf "%s/%s:%s" (trimSuffix "/" .root.Values.image.registry) $img.repository $tag -}}
{{- if $digest -}}@{{ $digest }}{{- end -}}
{{- end -}}

{{/* Docker port range "first-last" -> list [first, last]. */}}
{{- define "hangar.dockerPorts" -}}
{{- $parts := splitList "-" (toString .Values.docker.portRange) -}}
{{- if ne (len $parts) 2 -}}
{{- fail "docker.portRange must be written first-last, for example 18000-18019." -}}
{{- end -}}
{{- $first := atoi (index $parts 0) -}}
{{- $last := atoi (index $parts 1) -}}
{{- if or (lt $first 1024) (gt $last 65535) (lt $last $first) -}}
{{- fail "docker.portRange must be two ports between 1024 and 65535, the first not above the last." -}}
{{- end -}}
{{- if gt (add1 (sub $last $first)) 100 -}}
{{- fail "docker.portRange holds 100 ports at most." -}}
{{- end -}}
{{- printf "%d-%d" $first $last -}}
{{- end -}}

{{/* Is the public address HTTPS? */}}
{{- define "hangar.https" -}}
{{- if or .Values.ingress.tls.secretName .Values.ingress.httpsUpstream -}}true{{- end -}}
{{- end -}}

{{/*
Refusals with the message of the rule, before anything is created.
values.schema.json checks the types; these checks give the reason.
*/}}
{{- define "hangar.validate" -}}
{{- if not .Values.image.registry -}}
{{- fail "Set image.registry: the registry that holds the Hangar images." -}}
{{- end -}}
{{- if hasKey .Values.database "password" -}}
{{- fail "Put the database password in a Secret and set database.existingSecret." -}}
{{- end -}}
{{- if not .Values.database.host -}}
{{- fail "Set database.host: Hangar needs your PostgreSQL 17 database." -}}
{{- end -}}
{{- if not .Values.database.existingSecret -}}
{{- fail "Put the database password in a Secret and set database.existingSecret." -}}
{{- end -}}
{{- if eq .Values.storage.type "s3" -}}
{{- if or (hasKey .Values.storage.s3 "accessKey") (hasKey .Values.storage.s3 "secretKey") -}}
{{- fail "Put the S3 keys in a Secret (keys accessKey and secretKey) and set storage.s3.existingSecret." -}}
{{- end -}}
{{- if not .Values.storage.s3.existingSecret -}}
{{- fail "Put the S3 keys in a Secret (keys accessKey and secretKey) and set storage.s3.existingSecret." -}}
{{- end -}}
{{- if not .Values.storage.s3.bucket -}}
{{- fail "Set storage.s3.bucket." -}}
{{- end -}}
{{- else if eq .Values.storage.type "file" -}}
{{- $several := or (gt (int .Values.backend.replicas) 1) (and .Values.backend.autoscaling.enabled (gt (int .Values.backend.autoscaling.maxReplicas) 1)) -}}
{{- $mode := .Values.storage.file.accessMode -}}
{{- if .Values.storage.file.existingClaim -}}
{{- $pvc := lookup "v1" "PersistentVolumeClaim" .Release.Namespace .Values.storage.file.existingClaim -}}
{{- if $pvc -}}
{{- $mode = ternary "ReadWriteMany" "ReadWriteOnce" (has "ReadWriteMany" $pvc.spec.accessModes) -}}
{{- end -}}
{{- end -}}
{{- if and $several (ne $mode "ReadWriteMany") -}}
{{- fail "A file blob store shared by several replicas needs a ReadWriteMany volume." -}}
{{- end -}}
{{- end -}}
{{- if and .Values.ingress.enabled (not .Values.ingress.host) -}}
{{- fail "Set ingress.host: the public host name of Hangar, for example hangar.example.org." -}}
{{- end -}}
{{- if .Values.docker.enabled -}}
{{- $_ := include "hangar.dockerPorts" . -}}
{{- end -}}
{{- end -}}

{{/* Java proxy options from the proxy addresses (http://host:port). */}}
{{- define "hangar.javaProxy" -}}
{{- $opts := list -}}
{{- range $scheme := list "http" "https" -}}
{{- $url := index $ $scheme -}}
{{- if $url -}}
{{- $u := urlParse $url -}}
{{- $hp := splitList ":" $u.host -}}
{{- $port := "3128" -}}
{{- if gt (len $hp) 1 -}}{{- $port = index $hp 1 -}}{{- end -}}
{{- $opts = append $opts (printf "-D%s.proxyHost=%s -D%s.proxyPort=%s" $scheme (index $hp 0) $scheme $port) -}}
{{- end -}}
{{- end -}}
{{- $hosts := list -}}
{{- range $h := splitList "," .noProxy -}}
{{- $h = trim $h -}}
{{- if hasPrefix "." $h -}}{{- $h = printf "*%s" $h -}}{{- end -}}
{{- if $h -}}{{- $hosts = append $hosts $h -}}{{- end -}}
{{- end -}}
{{- $opts = append $opts (printf "-Dhttp.nonProxyHosts=%s" (join "|" $hosts)) -}}
{{- join " " $opts -}}
{{- end -}}
