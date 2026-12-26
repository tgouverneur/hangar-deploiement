# Hangar Helm chart

Runs Hangar on Kubernetes 1.29 or later: several server replicas and several screen replicas behind your Ingress,
connected to your PostgreSQL database and your S3 bucket (or a shared volume). The chart brings no database, no object
storage and no ingress controller.

## Before you install

- PostgreSQL 17 or later, with an empty database and a user that owns it.
- An S3 bucket (AWS S3 or any S3-compatible service), or a `ReadWriteMany` storage class.
- An ingress controller. HTTPS is handled in front of Hangar, by the Ingress certificate (cert-manager, for example):
  Hangar does not manage certificates on Kubernetes.
- Access from your cluster to the Hangar images, published at `ghcr.io/tgouverneur/hangar` (the default of
  `image.registry`), or a mirror of them. `image.registry` is the part of the image address before the image name: for
  `registry.example.org/hangar/hangar-backend:<version>`, it is `registry.example.org/hangar`. The published chart
  pulls each image by its tag and its sha256 digest (`image.backend.digest`, `image.frontend.digest`, and the nginx
  image of `docker.relay.image`): a mirror keeps the digests. Set a digest to `""` to pull by tag only; a tag other
  than the chart's version is pulled by tag.

Create the Secrets first:

```sh
kubectl create namespace hangar
kubectl -n hangar create secret generic hangar-db --from-literal=password='<database password>'
kubectl -n hangar create secret generic hangar-s3 --from-literal=accessKey='<access key>' --from-literal=secretKey='<secret key>'
```

## Install

```yaml
# values.yaml
database:
  host: postgres.example.org
  existingSecret: hangar-db
storage:
  type: s3
  s3:
    endpoint: https://s3.example.org   # empty for AWS S3
    region: us-east-1
    bucket: hangar
    existingSecret: hangar-s3
ingress:
  className: nginx
  host: hangar.example.org
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt
    nginx.ingress.kubernetes.io/proxy-body-size: "0"
  tls:
    secretName: hangar-tls
```

```sh
helm install hangar oci://ghcr.io/tgouverneur/charts/hangar --version <version> -n hangar -f values.yaml --wait
```

The notes printed at the end give the address and the command that reads the setup token from the server logs. Open
the address, enter the token and finish the setup: until then, Hangar only serves the setup assistant.

Check the installation at any time:

```sh
helm test hangar -n hangar --hide-notes    # ends with "Phase: Succeeded"
```

## Main values

| Value | Default | Meaning |
|---|---|---|
| `image.registry` | `ghcr.io/tgouverneur/hangar` | Registry holding `hangar-backend` and `hangar-frontend` |
| `image.backend.tag`, `image.frontend.tag` | chart `appVersion` | Image versions |
| `database.host`, `port`, `name`, `user` | (required), 5432, `hangar`, `hangar` | PostgreSQL 17+ |
| `database.existingSecret` | (required) | Secret with the key `password`. A password written in the values is refused |
| `storage.type` | `s3` | `s3` or `file` |
| `storage.s3.endpoint`, `region`, `bucket`, `existingSecret` | empty, `us-east-1`, `hangar`, (required) | Secret with `accessKey` and `secretKey` |
| `storage.file.existingClaim` or `storageClass` + `size` | | A volume shared by all server replicas: `ReadWriteMany` as soon as there are 2 replicas |
| `backend.replicas`, `frontend.replicas` | 2, 2 | Replicas; a disruption budget keeps one available |
| `backend.autoscaling`, `frontend.autoscaling` | off; 2 to 6 at 70 % CPU | HorizontalPodAutoscaler |
| `backend.resources`, `backend.java` | 1 CPU, 2 Gi (limit 3 Gi); heap 2g | Server resources and Java memory |
| `ingress.enabled`, `className`, `host`, `annotations`, `tls.secretName` | on, empty, (required), none, empty | Ingress; HTTPS is yours |
| `ingress.httpsUpstream` | false | HTTPS ends before the Ingress: marks the session cookie Secure |
| `docker.enabled`, `portRange`, `service.type`, `tls.secretName` | off, `18000-18019`, `LoadBalancer`, empty | Ports of the docker repositories (one per repository, 100 at most), published by a Service; TLS with your certificate. With `NodePort`, each node port is the port itself, so the node port range of the cluster (`--service-node-port-range`) must hold `portRange` |
| `secrets.keys.existingSecret` | empty | Secret with `keys.json`, the keys that encrypt stored secrets. Empty: created once by the chart, kept on upgrade and uninstall |
| `versionsUrl` | empty | Address of the public versions file (new version warning) |
| `proxy.http`, `proxy.https`, `proxy.noProxy` | empty | Outbound proxy for proxy repositories and the versions file |

Every value is checked by `values.schema.json`; a wrong value stops `helm install` before anything is created, with
the reason.

## Upgrade

A newer Hangar migrates the database, and an older one refuses to start on a migrated database. Back up the database
first, then:

```sh
helm upgrade hangar oci://ghcr.io/tgouverneur/charts/hangar --version <new version> -n hangar -f values.yaml --wait
```

Replicas are replaced one at a time, without losing requests. To go back after a migration, restore the database backup,
then `helm rollback hangar -n hangar`. Renovate or Flux can propose or apply new chart versions automatically.

## Uninstall

```sh
helm uninstall hangar -n hangar
```

The keys Secret (`<release>-keys`) and the shared volume, if the chart created one, are kept: a new installation with
the same database finds its data and can read its stored secrets. Delete them yourself to remove everything.
