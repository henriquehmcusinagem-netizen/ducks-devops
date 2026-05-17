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
  engine: docker-compose
  compose_file: compose.yaml
  project_dir: /srv/apps/example
  service: app
  image: registry.duckstech.online/ducks/example
  port: 3000
postgres:
  enabled: true
  service: db
  database: app
  user: app
backup:
  local_dir: .ducks/backups
  restic_env: /etc/ducks/example/restic.env
  retention:
    daily: 7
    weekly: 4
    monthly: 6
healthcheck:
  url: http://localhost:3000/health
  timeout_seconds: 10
routing:
  edge: vps
  local_caddy: false
  upstream: http://example-app-1:3000
observability:
  logs: stdout
  metrics: optional
  postgres_exporter: true
scripts:
  deploy: scripts/deploy.sh
  migrate: scripts/migrate.sh
  backup: scripts/backup.sh
  restore: scripts/restore_backup.sh
  list_backups: scripts/list_backups.sh
  healthcheck: scripts/healthcheck.sh
```

## `infra/hosts.yml`

Inventario de hosts. Formato padrao:

```yaml
hosts:
  vps:
    role: edge
    public_ip: IP_PUBLICO_DA_VPS
    tailnet_ip: 100.125.181.21
    ssh_user: deploy
    apps_root: /srv/apps
    caddy:
      edge: true
      local_port: 8080

  titan:
    role: app-host
    tailnet_ip: 100.98.22.83
    ssh_user: deploy
    apps_root: /srv/apps
    caddy:
      edge: false
      local_port: 8080
```

## `infra/apps.yml`

Manifest de rotas para Caddy edge. Cada app deve conter `name`, `domain`, `host` e `upstream`.

`ducksctl caddy render` usa `domain` e `upstream` para gerar o Caddyfile.
