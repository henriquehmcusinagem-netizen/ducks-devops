# Manifests

## `ducks.yml`

Contrato minimo por app:

```yaml
version: 1
app:
  name: Example
  slug: example
  domain: example.duckstech.online
deploy:
  host: vps
runtime:
  compose_file: compose.yaml
  service: app
  port: 3000
postgres:
  service: db
  database: app
  user: app
backup:
  local_dir: .ducks/backups
  restic_env: /etc/ducks/example/restic.env
healthcheck:
  url: http://localhost:3000/health
  timeout_seconds: 10
scripts:
  deploy: scripts/deploy.sh
  migrate: scripts/migrate.sh
  backup: scripts/backup.sh
  restore: scripts/restore_backup.sh
  list_backups: scripts/list_backups.sh
  healthcheck: scripts/healthcheck.sh
```

## `infra/hosts.yml`

Inventario de hosts. Deve conter pelo menos `name`, `role`, `address` e `public`.

## `infra/apps.yml`

Manifest de rotas para Caddy edge. Cada app deve conter `name`, `domain`, `host` e `upstream`.

`ducksctl caddy render` usa `domain` e `upstream` para gerar o Caddyfile.
