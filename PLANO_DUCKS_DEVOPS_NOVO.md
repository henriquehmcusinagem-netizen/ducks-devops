# Plano Ducks DevOps Novo

Data: 2026-05-17

## Objetivo

Construir um novo padrao operacional para projetos Ducks, substituindo a ideia de uma plataforma propria complexa por um conjunto simples, robusto e replicavel de ferramentas open source maduras.

O novo sistema deve ser:

- Simples de operar no terminal.
- Facil de entender por agentes de IA.
- Baseado em Git como fonte da verdade.
- Sem estado escondido em API propria de deploy.
- Sem painel proprio controlando Docker, secrets, portas, monitoramento e backup.
- Com deploy, backup, restore, monitoramento e roteamento padronizados.
- Replicavel em uma VPS nova sem depender do Ducks Ecosystem antigo.

O sistema nao e um MVP. Este documento descreve a arquitetura completa desejada, com todos os componentes decididos na conversa.

## Filosofia

O Ducks DevOps Novo nao deve ser um PaaS proprio. Ele deve ser um kit operacional:

```text
Git e a fonte da verdade.
Gitea hospeda codigo, Actions e registry.
Docker Compose roda os apps.
Caddy publica dominios.
PostgreSQL e o banco padrao de todo projeto.
Prisma e o ORM padrao para projetos Node.
Restic cuida dos backups.
Garage fornece S3 compativel.
Grafana/Prometheus/Loki cuidam de observabilidade.
Scripts locais fazem deploy, backup, restore e healthcheck.
Gitea Actions apenas orquestra e registra auditoria.
AGENTS.md ensina agentes de IA a operar cada projeto.
Tailscale/headscale conecta hosts privados.
```

Regra pratica: se algo quebra, deve ser possivel diagnosticar com ferramentas comuns:

```bash
docker compose ps
docker compose logs
docker compose exec
caddy validate
caddy reload
psql
pg_dump
pg_restore
restic snapshots
restic restore
journalctl
ssh
```

## Decisoes Fechadas

| Tema | Decisao |
|---|---|
| Forge Git | Gitea |
| CI/CD | Gitea Actions com act_runner |
| Registry | Registry OCI integrado do Gitea |
| Runtime | Docker Compose |
| Ambientes | Sem modelo formal por enquanto; se necessario, controlar manualmente por branch/repo no Gitea |
| Reverse proxy publico | Caddy central na VPS |
| Reverse proxy por host | Caddy local por host quando necessario |
| Rede privada | Tailscale/headscale |
| Banco padrao | PostgreSQL por app |
| ORM padrao Node | Prisma |
| ORM alternativo | Drizzle apenas quando fizer sentido tecnico |
| Migrations | Versionadas no repo; `prisma migrate deploy` em producao para Node |
| Backup banco | `pg_dump -Fc` por app |
| Restore banco | `pg_restore` por app |
| Backup arquivos/volumes | restic |
| Storage S3 self-hosted | Garage |
| Monitoramento | Stack completa na VPS |
| Logs | Loki + Grafana Alloy |
| Metricas | Prometheus + exporters |
| Uptime | Uptime Kuma e/ou blackbox_exporter |
| Contexto para IA | `AGENTS.md` |
| Automacao central | `ducksctl` em repo central |
| Config declarativa por app | `ducks.yml` |
| Registro de dominio/rota | Manifest YAML + Action + `ducksctl` |
| DNS preferido | Wildcard apontando para VPS |

## O Que Nao Fazer

Evitar neste novo desenho:

- Kubernetes.
- Nomad.
- Docker Swarm overlay.
- Service mesh.
- Dashboard proprio de containers.
- API propria de deploy.
- Banco central do Ducks controlando deploy.
- Vault por app.
- Secret manager proprio dentro do Ducks.
- Monitoramento proprio tipo Nemesis.
- Backup scheduler proprio tipo Cronus.
- Port allocator proprio tipo Janus.
- Gerenciador proprio de secrets tipo Argos.
- GitOps complexo com ArgoCD/Flux.
- Tracing distribuido como requisito inicial.

Essas ferramentas podem ter valor em outros contextos, mas aqui aumentariam a manutencao e iriam contra o objetivo de "simples bem feito".

## Arquitetura Geral

```text
Internet
  |
  v
DNS wildcard (*.duckstech.online)
  |
  v
VPS Ducks
  - Caddy edge publico
  - Gitea
  - Gitea Actions runners
  - Gitea registry OCI
  - Garage S3 compativel
  - Grafana
  - Prometheus
  - Alertmanager
  - Loki
  - Uptime Kuma
  - restic
  - headscale ou tailscale client
  |
  | rede privada Tailscale/headscale
  |
  +--> Host VPS local
  |     - Docker Compose apps
  |     - Caddy local opcional
  |     - node_exporter
  |     - cAdvisor
  |     - postgres_exporter
  |     - Grafana Alloy
  |
  +--> Titan
  |     - Docker Compose apps
  |     - Caddy local escutando apenas na tailnet
  |     - node_exporter
  |     - cAdvisor
  |     - postgres_exporter
  |     - Grafana Alloy
  |
  +--> Outros hosts
        - Mesmo padrao do Titan
```

## Caddy E Roteamento Multi-Host

Nao usar Docker network multi-host. Docker network e local a um host; atravessar hosts exigiria Swarm overlay ou outra camada de orquestracao, o que queremos evitar.

O padrao e:

```text
VPS Caddy edge publico
  recebe todos os dominios publicos

Caddy local por host
  recebe trafego apenas via tailnet/headscale
  roteia para containers locais
```

Exemplo:

```text
app1.duckstech.online
  -> DNS wildcard para VPS
  -> Caddy edge na VPS
  -> http://100.98.22.83:8080
  -> Caddy local no Titan
  -> http://app1:3000 dentro da rede Docker local do Titan
```

Para apps que rodam na propria VPS:

```text
app2.duckstech.online
  -> Caddy edge na VPS
  -> container app2 na rede Docker local da VPS
```

### Caddy Edge

Responsabilidades:

- Terminar TLS publico.
- Renovar certificados automaticamente.
- Receber wildcard DNS.
- Encaminhar para o host correto.
- Expor apenas os dominios desejados.
- Validar config antes de reload.

Exemplo conceitual:

```caddyfile
app1.duckstech.online {
  reverse_proxy http://100.98.22.83:8080
}

app2.duckstech.online {
  reverse_proxy app2:3000
}
```

### Caddy Local Por Host

Responsabilidades:

- Rodar somente em interface privada ou porta acessivel pela tailnet.
- Roteiar Host header para containers locais.
- Evitar expor portas de apps diretamente na internet.

Exemplo conceitual no Titan:

```caddyfile
app1.duckstech.online {
  reverse_proxy app1-app-1:3000
}
```

## DNS

Padrao preferido:

```text
*.duckstech.online -> IP publico da VPS
```

Com wildcard, a maioria dos apps nao precisa criar record DNS individual. O registro de app vira apenas configuracao Caddy.

Para dominios fora do wildcard:

- `ducksctl register-domain` pode chamar API da Cloudflare.
- Criar/atualizar record A/CNAME.
- Gerar config Caddy.
- Validar e recarregar.

## Rede Privada

Padrao:

```text
VPS edge publica
  acessivel pela internet nas portas necessarias

Hosts internos
  acessiveis pela rede Tailscale/headscale
  sem expor apps diretamente na internet
```

Se a decisao for rede propria, a VPS tambem pode hospedar o headscale. Nesse caso:

- Headscale fica atras do Caddy.
- Hosts entram na rede privada via headscale.
- Caddy edge usa IPs privados dos hosts para proxy.
- SSH de deploy usa IP privado da tailnet.
- Monitoramento coleta exporters via IP privado.

Se for usar Tailscale oficial, a arquitetura operacional permanece igual. A diferenca e apenas o control plane da rede.

## Repositorios Do Novo Sistema

### `ducks-ops`

Repo central de automacao operacional.

```text
ducks-ops/
  AGENTS.md
  README.md
  bin/
    ducksctl
  scripts/
    deploy.sh
    backup.sh
    restore_backup.sh
    list_backups.sh
    migrate.sh
    healthcheck.sh
    register_caddy.sh
    register_domain.sh
    caddy_reload.sh
    garage_bucket.sh
  actions/
    deploy/
      action.yml
    backup/
      action.yml
    restore/
      action.yml
  templates/
    node-prisma-postgres/
    static-site/
    worker-node-postgres/
    python-postgres/
  systemd/
    ducks-backup@.service
    ducks-backup@.timer
  monitoring/
    dashboards/
    alerts/
  docs/
```

Responsabilidades:

- Fornecer o CLI `ducksctl`.
- Manter scripts padronizados.
- Manter templates de projetos.
- Manter actions reutilizaveis.
- Manter exemplos de systemd timers.
- Manter dashboards e regras de alerta padrao.

### `ducks-infra`

Repo declarativo da infraestrutura.

```text
ducks-infra/
  AGENTS.md
  README.md
  hosts.yml
  apps/
    app1.yml
    app2.yml
  caddy/
    edge/
      Caddyfile.generated
    local/
      titan.generated
      vps.generated
  compose/
    gitea/
    garage/
    monitoring/
    caddy/
  scripts/
    apply-routes.sh
    validate-routes.sh
```

Responsabilidades:

- Declarar hosts.
- Declarar apps e dominios.
- Gerar configuracoes Caddy.
- Declarar stack base da VPS.
- Registrar rotas.

### Repos De Apps

Cada app deve ser autocontido:

```text
meu-app/
  AGENTS.md
  README.md
  ducks.yml
  Dockerfile
  compose.yaml
  .env.example
  package.json
  prisma/
    schema.prisma
    migrations/
  scripts/
    deploy.sh
    migrate.sh
    backup.sh
    restore_backup.sh
    list_backups.sh
    healthcheck.sh
  .gitea/
    workflows/
      ci.yml
      deploy.yml
      backup.yml
      restore.yml
```

## Manifesto `ducks.yml`

Cada projeto deve declarar sua operacao em `ducks.yml`.

Exemplo:

```yaml
name: meu-app
type: node-prisma-postgres
host: titan
domain: meu-app.duckstech.online

runtime:
  engine: docker-compose
  compose_file: compose.yaml
  project_dir: /srv/apps/meu-app
  app_service: app
  app_port: 3000

database:
  type: postgres
  service: postgres
  database: meu_app
  user_env: POSTGRES_USER
  password_env: POSTGRES_PASSWORD

migrations:
  tool: prisma
  command: npx prisma migrate deploy

healthcheck:
  path: /health
  timeout_seconds: 20

backup:
  enabled: true
  restic_repo: s3:s3.duckstech.online/ducks-backups/meu-app
  retention:
    daily: 7
    weekly: 4
    monthly: 6

routing:
  edge: vps
  local_caddy: true
  upstream: http://meu-app-app-1:3000

observability:
  logs: stdout
  metrics: optional
  postgres_exporter: true
```

## Inventario De Hosts

Arquivo `ducks-infra/hosts.yml`:

```yaml
hosts:
  vps:
    role: edge
    public_ip: "IP_PUBLICO_DA_VPS"
    tailnet_ip: "100.125.181.21"
    ssh_user: deploy
    caddy:
      edge: true
      local_port: 8080

  titan:
    role: app-host
    tailnet_ip: "100.98.22.83"
    ssh_user: deploy
    caddy:
      edge: false
      local_port: 8080

  hmc:
    role: app-host
    tailnet_ip: "100.94.72.96"
    ssh_user: deploy
    caddy:
      edge: false
      local_port: 8080
```

## `ducksctl`

`ducksctl` e o ponto central de automacao. Ele deve ser simples, CLI-first e testavel manualmente.

Comandos desejados:

```bash
ducksctl app validate --file ducks.yml
ducksctl app register --file ducks.yml
ducksctl app render-caddy --app meu-app
ducksctl app deploy --app meu-app --sha <commit>
ducksctl app migrate --app meu-app
ducksctl app backup --app meu-app
ducksctl app restore --app meu-app --snapshot latest
ducksctl app healthcheck --app meu-app
ducksctl app logs --app meu-app
ducksctl caddy validate --host vps
ducksctl caddy reload --host vps
ducksctl garage ensure-bucket --bucket ducks-backups
ducksctl host bootstrap --host titan
```

Principios:

- Actions chamam `ducksctl`.
- Operador humano pode chamar `ducksctl` via SSH.
- O CLI le `ducks.yml`, `hosts.yml` e variaveis locais.
- O CLI nao deve esconder comandos importantes; deve imprimir o que esta executando.
- Nenhum deploy deve depender de painel web proprio.

## Gitea

Responsabilidades:

- Repositorios Git.
- Pull requests.
- Issues simples.
- Gitea Actions.
- Registry OCI.
- Auditoria visual de deploys/backups/restores.

### Runners

Usar act_runner.

Ter pelo menos dois perfis:

```text
runner-build
  build, test, lint, push de imagem

runner-deploy
  SSH para hosts
  deploy
  backup manual
  restore manual com trava
  reload Caddy
```

Evitar que PRs nao confiaveis tenham acesso ao runner de deploy.

Preferir runner em nivel de organizacao ou instancia para reduzir repeticao.

### Registry Do Gitea

Usar registry OCI integrado.

Convencao de imagem:

```text
gitea.duckstech.online/ducks/<app>:<branch>-<sha>
gitea.duckstech.online/ducks/<app>:main-<sha>
gitea.duckstech.online/ducks/<app>:latest
```

Tag imutavel por deploy:

```text
main-a1b2c3d
2026-05-17-a1b2c3d
```

Rollback deve usar tag anterior, nao rebuild.

## Workflows Gitea Actions

Manter YAML pequeno. A logica real fica em `ducksctl`.

### CI

`.gitea/workflows/ci.yml`:

```yaml
name: ci

on:
  push:
  pull_request:
  workflow_dispatch:

jobs:
  ci:
    runs-on: runner-build
    steps:
      - uses: actions/checkout@v4
      - name: Install
        run: npm ci
      - name: Lint
        run: npm run lint --if-present
      - name: Typecheck
        run: npm run typecheck --if-present
      - name: Test
        run: npm test --if-present
```

### Deploy

`.gitea/workflows/deploy.yml`:

```yaml
name: deploy

on:
  push:
    branches: [main]
  workflow_dispatch:

jobs:
  deploy:
    runs-on: runner-deploy
    steps:
      - uses: actions/checkout@v4
      - name: Build and publish image
        run: ducksctl app publish --file ducks.yml --sha "${{ gitea.sha }}"
      - name: Deploy
        run: ducksctl app deploy --file ducks.yml --sha "${{ gitea.sha }}"
```

### Backup Manual

```yaml
name: backup

on:
  workflow_dispatch:
  schedule:
    - cron: "0 3 * * *"

jobs:
  backup:
    runs-on: runner-deploy
    steps:
      - uses: actions/checkout@v4
      - name: Backup
        run: ducksctl app backup --file ducks.yml
```

Observacao: o backup principal tambem deve rodar via systemd timer no host. O schedule do Gitea e conveniente, mas nao deve ser a unica garantia.

### Restore Manual

```yaml
name: restore

on:
  workflow_dispatch:
    inputs:
      snapshot:
        required: true
        description: "restic snapshot id ou latest"
      confirm:
        required: true
        description: "Digite RESTORE para confirmar"

jobs:
  restore:
    runs-on: runner-deploy
    if: ${{ inputs.confirm == 'RESTORE' }}
    steps:
      - uses: actions/checkout@v4
      - name: Restore
        run: ducksctl app restore --file ducks.yml --snapshot "${{ inputs.snapshot }}" --confirm
```

## Estrutura No Host

Padrao em cada host:

```text
/opt/ducks/
  bin/
    ducksctl
  config/
    hosts.yml
  scripts/

/srv/apps/
  meu-app/
    compose.yaml
    .env
    current/
    releases/
    backups/
    scripts/

/etc/caddy/
  Caddyfile
  apps/
    meu-app.caddy

/var/backups/ducks/
  meu-app/

/var/lib/ducks/
  state/
  logs/
```

## Docker Compose Por App

Todo app deve ter seu proprio PostgreSQL.

Exemplo:

```yaml
services:
  app:
    image: gitea.duckstech.online/ducks/meu-app:${APP_IMAGE_TAG}
    env_file:
      - .env
    depends_on:
      postgres:
        condition: service_healthy
    restart: unless-stopped
    healthcheck:
      test: ["CMD-SHELL", "wget -q -O- http://localhost:3000/health || exit 1"]
      interval: 30s
      timeout: 5s
      retries: 5
      start_period: 20s
    networks:
      - internal
      - caddy

  postgres:
    image: postgres:17-alpine
    env_file:
      - .env
    volumes:
      - postgres_data:/var/lib/postgresql/data
    restart: unless-stopped
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U $$POSTGRES_USER -d $$POSTGRES_DB"]
      interval: 10s
      timeout: 5s
      retries: 5
    networks:
      - internal

  postgres_exporter:
    image: quay.io/prometheuscommunity/postgres-exporter:latest
    env_file:
      - .env
    environment:
      DATA_SOURCE_NAME: "postgresql://${POSTGRES_USER}:${POSTGRES_PASSWORD}@postgres:5432/${POSTGRES_DB}?sslmode=disable"
    restart: unless-stopped
    networks:
      - internal
      - monitoring

networks:
  internal:
  caddy:
    external: true
  monitoring:
    external: true

volumes:
  postgres_data:
```

Observacao: a rede `caddy` e local ao host. Nao tentar usar a mesma rede Docker entre hosts diferentes.

## PostgreSQL

Decisao: PostgreSQL e padrao para todos os projetos Ducks.

Padrao:

- Um PostgreSQL por app no Compose.
- Banco com volume proprio.
- `pg_dump -Fc` em backup.
- `pg_restore` em restore.
- `postgres_exporter` para metricas.

Motivos:

- Isolamento entre projetos.
- Backup/restore previsivel por app.
- Menor blast radius.
- Simples para agentes de IA.
- Evita dependencia de um Postgres central compartilhado.

## Prisma Como Padrao Node

Decisao: Prisma e o ORM padrao para a maioria dos projetos Node.

Motivos:

- Schema central claro.
- Client tipado.
- Migrations maduras.
- `prisma migrate deploy` apropriado para producao.
- Melhor previsibilidade para agentes de IA.
- Menos decisoes por projeto.

Drizzle fica como excecao:

- Projetos muito SQL-heavy.
- Necessidade de controle SQL mais direto.
- Casos de performance/abstracao onde Prisma atrapalhe.

Padrao Node:

```text
prisma/
  schema.prisma
  migrations/
```

Script:

```bash
npx prisma migrate deploy
```

## Pipeline De Deploy

Fluxo padrao com registry:

```text
push main
  -> CI
  -> build imagem
  -> push Gitea registry com tag imutavel
  -> backup pre-deploy se houver migration
  -> SSH/ducksctl no host alvo
  -> atualiza APP_IMAGE_TAG no .env ou compose override
  -> docker compose pull
  -> prisma migrate deploy
  -> docker compose up -d
  -> healthcheck
  -> registra resultado
```

Rollback:

```text
ducksctl app deploy --app meu-app --tag main-a1b2c3d
```

Rollback de app nao deve automaticamente fazer rollback de banco. Migrations devem ser planejadas para compatibilidade sempre que possivel.

## Migrations

Regra de producao:

- Nunca usar `prisma migrate dev` em producao.
- Usar `prisma migrate deploy`.
- Backup antes de migration relevante.
- Migration deve ser versionada no repo.
- Migration deve ser revisada em PR quando possivel.

Fluxo:

```text
1. CI valida schema.
2. Deploy faz backup.
3. Deploy roda migrations pendentes.
4. Deploy sobe nova versao.
5. Healthcheck valida app.
```

## Backups

Backups devem ser simples, testaveis e restauraveis.

### Tipos De Backup

```text
Banco:
  pg_dump -Fc por app

Arquivos/configs/volumes:
  restic

Storage S3:
  Garage como destino local compativel S3

Copia externa:
  obrigatoria para disaster recovery real
```

Importante: Garage na mesma VPS nao protege contra perda total da VPS. Ele e util como S3 self-hosted e destino local organizado, mas deve existir copia fora da VPS.

### Retencao Padrao

```text
7 backups diarios
4 backups semanais
6 backups mensais
```

### `backup.sh`

Responsabilidades:

- Carregar `.env`.
- Criar dump PostgreSQL custom format.
- Rodar `restic backup`.
- Aplicar retencao com `restic forget --prune`.
- Registrar logs.
- Falhar com exit code diferente de zero se qualquer etapa falhar.

Exemplo conceitual:

```bash
#!/usr/bin/env bash
set -euo pipefail

APP="${APP:-meu-app}"
BASE="/var/backups/ducks/$APP"
TS="$(date +%Y%m%d-%H%M%S)"

cd "/srv/apps/$APP"
set -a
. ./.env
set +a

mkdir -p "$BASE"

docker compose exec -T postgres pg_dump \
  -U "$POSTGRES_USER" \
  -d "$POSTGRES_DB" \
  -Fc \
  > "$BASE/postgres-$TS.dump"

restic backup \
  "/srv/apps/$APP" \
  "$BASE" \
  --tag "$APP"

restic forget \
  --tag "$APP" \
  --keep-daily 7 \
  --keep-weekly 4 \
  --keep-monthly 6 \
  --prune
```

### Agendamento De Backup

Principal:

```text
systemd timer no host
```

Secundario/conveniente:

```text
Gitea Actions schedule
Gitea Actions workflow_dispatch
backup pre-deploy
```

O backup nao deve depender exclusivamente do Gitea Actions, porque se Gitea/runner cair, o backup pararia junto.

## Restore

Restore deve ser padronizado e protegido por confirmacao explicita.

Comandos:

```bash
ducksctl app list-backups --app meu-app
ducksctl app restore --app meu-app --snapshot latest --confirm
```

Script conceitual:

```bash
#!/usr/bin/env bash
set -euo pipefail

APP="${APP:-meu-app}"
SNAPSHOT="${1:-latest}"

if [ "${CONFIRM_RESTORE:-}" != "yes" ]; then
  echo "Restore bloqueado. Rode com CONFIRM_RESTORE=yes"
  exit 1
fi

cd "/srv/apps/$APP"
set -a
. ./.env
set +a

docker compose down

RESTORE_DIR="/tmp/ducks-restore-$APP"
rm -rf "$RESTORE_DIR"
mkdir -p "$RESTORE_DIR"

restic restore "$SNAPSHOT" --target "$RESTORE_DIR" --tag "$APP"

docker compose up -d postgres

docker compose exec -T postgres dropdb -U "$POSTGRES_USER" "$POSTGRES_DB" --if-exists
docker compose exec -T postgres createdb -U "$POSTGRES_USER" "$POSTGRES_DB"

LATEST_DUMP="$(find "$RESTORE_DIR/var/backups/ducks/$APP" -name 'postgres-*.dump' | sort | tail -1)"

cat "$LATEST_DUMP" | docker compose exec -T postgres pg_restore \
  -U "$POSTGRES_USER" \
  -d "$POSTGRES_DB" \
  --clean \
  --if-exists

docker compose up -d
./scripts/healthcheck.sh
```

## Garage

Garage sera usado como storage S3 compativel self-hosted.

Usos:

- Buckets para uploads de apps.
- Bucket para backups restic.
- Artefatos internos.
- Compatibilidade S3 para apps.

Buckets sugeridos:

```text
ducks-backups
ducks-uploads
ducks-artifacts
```

Observacao importante:

- Garage na VPS nao substitui backup externo.
- Restic deve ter pelo menos um destino fora da VPS no futuro.
- Se possivel, replicar Garage ou restic para Titan/outro storage.

## Monitoramento Completo

Decisao: rodar a stack central na VPS para evitar expor Titan publicamente.

### Componentes Centrais Na VPS

```text
Grafana
Prometheus
Alertmanager
Loki
Uptime Kuma
```

### Componentes Em Cada Host

```text
Grafana Alloy
node_exporter
cAdvisor
postgres_exporter por app
```

### Exporters

| Componente | Funcao |
|---|---|
| node_exporter | CPU, RAM, disco, rede do host |
| cAdvisor | Metricas de containers |
| postgres_exporter | Metricas PostgreSQL |
| blackbox_exporter | HTTP/TCP probing |
| Alloy | Coleta logs e telemetria |

### Alertas Minimos

Host:

- Host offline.
- Disco acima de 85%.
- RAM acima de 90% por tempo sustentado.
- CPU muito alta por tempo sustentado.
- Load average anormal.

Containers:

- Container reiniciando em loop.
- Container unhealthy.
- Uso de memoria proximo do limite.

PostgreSQL:

- Postgres indisponivel.
- Muitas conexoes.
- Disco/volume crescendo rapido.
- Backup nao executado em 24h.

Apps:

- `/health` falhando.
- Latencia alta.
- Erro 5xx elevado, quando metricas existirem.

Backup:

- Restic falhou.
- Ultimo snapshot antigo.
- `restic check` falhou.

### Logs

Regra:

- Apps escrevem logs em stdout/stderr.
- Docker coleta logs.
- Alloy envia para Loki.
- Grafana consulta logs por app/host/container.

## Uptime

Usar:

- Uptime Kuma para checks humanos/visuais.
- blackbox_exporter para checks integrados ao Prometheus.

Checks por app:

```text
https://app.duckstech.online/health
```

Checks internos quando necessario:

```text
http://100.x.x.x:8080/health
```

## Seguranca E Permissoes

### Usuarios

Criar usuario `deploy` em cada host.

Permissoes:

- Acesso a `/srv/apps`.
- Permissao Docker controlada.
- SSH via chave.
- Sem senha.
- Evitar root remoto como padrao.

### SSH

Usar Tailscale/headscale para SSH entre runner e hosts.

Chaves:

- Uma chave por runner/deploy role.
- Rotacionavel.
- Guardada como secret do Gitea ou no host do runner.

### Secrets

Padrao simples:

```text
Runtime secrets:
  .env no host, fora do Git

CI secrets:
  Gitea Actions secrets

Secrets sensiveis globais:
  Vault/OpenBao existente se necessario
```

Nao criar secret manager proprio no Ducks.

### `.env`

Nunca versionar `.env`.

Versionar apenas:

```text
.env.example
```

## `AGENTS.md`

Todo projeto deve conter `AGENTS.md`.

Objetivo:

- Dar contexto operacional para IA.
- Evitar que agentes inventem deploy.
- Documentar comandos corretos.
- Documentar proibicoes.

Template:

````markdown
# AGENTS.md

## Projeto

Nome:
Tipo:
Host:
Dominio:

## Stack

- Node.js
- PostgreSQL
- Prisma
- Docker Compose
- Caddy

## Comandos Locais

```bash
npm ci
npm run dev
npm test
npm run lint
npx prisma migrate dev
```

## Deploy

Deploy e feito por Gitea Actions chamando:

```bash
ducksctl app deploy --file ducks.yml --sha <commit>
```

Nao fazer deploy manual fora do `ducksctl`, exceto em emergencia documentada.

## Banco

PostgreSQL por app.
Migrations em `prisma/migrations`.
Producao usa:

```bash
npx prisma migrate deploy
```

Nao usar `prisma migrate dev` em producao.

## Backup

```bash
ducksctl app backup --file ducks.yml
```

## Restore

Restore e destrutivo:

```bash
ducksctl app restore --file ducks.yml --snapshot latest --confirm
```

## Healthcheck

```bash
curl -f https://DOMINIO/health
```

## Regras Para Agentes

- Nao editar `.env`.
- Nao commitar secrets.
- Nao rodar comandos destrutivos sem confirmacao.
- Nao alterar Caddy manualmente; usar `ducksctl`.
- Nao alterar migrations ja aplicadas sem plano.
- Sempre rodar testes antes de finalizar mudancas.
````

## Templates De Projeto

### `node-prisma-postgres`

Padrao principal.

Inclui:

- Node.js.
- Prisma.
- PostgreSQL.
- Dockerfile.
- Compose.
- Healthcheck `/health`.
- Prisma migrations.
- Scripts de deploy/backup/restore.
- `ducks.yml`.
- `AGENTS.md`.
- Workflows Gitea.

### `static-site`

Para sites estaticos.

Mesmo sem banco em alguns casos, a decisao geral e PostgreSQL padrao para projetos Ducks. Excecao deve estar explicita no `ducks.yml`.

### `worker-node-postgres`

Para jobs/filas.

Inclui:

- Worker sem HTTP publico.
- Healthcheck interno.
- PostgreSQL.
- Logs stdout.

### `python-postgres`

Para minorias fora de Node.

Inclui:

- FastAPI ou script Python.
- PostgreSQL.
- Migrations via Alembic.
- Mesmo padrao de Compose/backups.

## Registro De Novo App

Fluxo:

```text
1. Criar repo a partir de template.
2. Preencher `ducks.yml`.
3. Preencher `AGENTS.md`.
4. Criar secrets no Gitea/host.
5. Criar `.env` no host alvo.
6. Rodar `ducksctl app validate`.
7. Rodar `ducksctl app register`.
8. Gerar Caddy edge/local.
9. Validar Caddy.
10. Reload Caddy.
11. Primeiro deploy.
12. Validar `/health`.
13. Confirmar monitoramento.
14. Confirmar backup.
15. Fazer teste de restore em ambiente temporario quando possivel.
```

## Registro De Dominio/Rota

O app declara:

```yaml
domain: app.duckstech.online
host: titan
```

`ducksctl` faz:

```text
1. Verifica host em `hosts.yml`.
2. Verifica se dominio esta no wildcard.
3. Se nao estiver, cria DNS via provider.
4. Gera config Caddy edge na VPS.
5. Se app nao estiver na VPS, gera config Caddy local no host.
6. Roda `caddy validate`.
7. Recarrega Caddy.
8. Testa rota.
```

## Bootstrap De VPS

Passos conceituais:

```text
1. Instalar Docker e Docker Compose.
2. Criar usuario deploy.
3. Configurar firewall.
4. Instalar Tailscale/headscale client.
5. Criar estrutura /opt/ducks e /srv/apps.
6. Subir Gitea.
7. Configurar Gitea Actions.
8. Configurar registry.
9. Subir Caddy edge.
10. Subir Garage.
11. Subir monitoring stack.
12. Instalar restic.
13. Configurar backups da propria infra.
14. Configurar runners.
15. Criar repos `ducks-ops` e `ducks-infra`.
```

## Bootstrap De Host De Apps

Para Titan/outros hosts:

```text
1. Instalar Docker e Compose.
2. Criar usuario deploy.
3. Entrar na tailnet/headscale.
4. Criar /opt/ducks.
5. Instalar ducksctl.
6. Criar /srv/apps.
7. Criar redes Docker locais:
   - caddy
   - monitoring
8. Subir Caddy local.
9. Subir node_exporter.
10. Subir cAdvisor.
11. Subir Alloy.
12. Registrar host em hosts.yml.
13. Testar SSH da VPS/runner para o host.
```

## Backups Da Propria Infra

Tambem precisa backup de:

- Gitea repositories.
- Gitea database.
- Gitea packages/registry.
- Garage metadata/data.
- Caddy configs.
- `ducks-infra`.
- `/opt/ducks`.
- `/srv/apps`.
- Grafana dashboards.
- Prometheus/Loki configs.

Fluxo:

```text
systemd timer na VPS
  -> dump Gitea DB
  -> backup volumes Gitea/Garage/Caddy/monitoring
  -> restic
  -> restic forget/prune
  -> alerta se falhar
```

## Disaster Recovery

Um restore completo da VPS deve seguir:

```text
1. Provisionar VPS nova.
2. Instalar Docker/Compose/Tailscale.
3. Restaurar /opt/ducks.
4. Restaurar Gitea.
5. Restaurar Garage.
6. Restaurar Caddy.
7. Restaurar monitoring configs.
8. Apontar DNS para nova VPS.
9. Validar Gitea.
10. Validar registry.
11. Validar Caddy.
12. Validar apps na VPS.
13. Validar rotas para hosts privados.
14. Validar backups.
```

Para app especifico:

```text
1. `ducksctl app restore --app X --snapshot Y --confirm`
2. Validar Postgres.
3. Subir app.
4. Healthcheck.
5. Validar logs.
6. Registrar incidente/restore.
```

## Observabilidade Do Proprio CI/CD

Monitorar:

- Gitea up.
- Runner online.
- Jobs falhando repetidamente.
- Registry acessivel.
- Caddy edge respondendo.
- Garage respondendo.
- Prometheus scraping exporters.
- Ultimo backup por app.
- Ultimo deploy por app.

## Convencoes De Nome

Apps:

```text
kebab-case
```

Containers:

```text
<app>-app-1
<app>-postgres-1
```

Imagens:

```text
gitea.duckstech.online/ducks/<app>:main-<sha>
```

Diretorios:

```text
/srv/apps/<app>
/var/backups/ducks/<app>
/etc/caddy/apps/<app>.caddy
```

Dominios:

```text
<app>.duckstech.online
```

## Criterios De Aceite

O novo sistema esta pronto quando:

- Uma VPS nova consegue ser bootstrapada seguindo docs/scripts.
- Um host novo consegue ser registrado.
- Um app novo nasce a partir de template.
- O app faz CI.
- O app publica imagem no registry Gitea.
- O app faz deploy em host escolhido.
- O dominio e registrado automaticamente no Caddy.
- O healthcheck passa.
- Logs aparecem no Grafana/Loki.
- Metricas aparecem no Prometheus/Grafana.
- Uptime Kuma ou blackbox verifica `/health`.
- Backup roda por systemd timer.
- Backup pode ser disparado por Gitea Actions.
- Restore funciona via `ducksctl`.
- Rollback de imagem funciona.
- `AGENTS.md` permite que uma IA opere o projeto sem adivinhar.

## Ordem De Implementacao Recomendada

### Fase 1: Base Da VPS

- Docker/Compose.
- Tailscale/headscale.
- Caddy edge.
- Gitea.
- Gitea Actions runner.
- Gitea registry.
- Repos `ducks-ops` e `ducks-infra`.

### Fase 2: `ducksctl`

- `app validate`.
- `app deploy`.
- `app healthcheck`.
- `caddy render/validate/reload`.
- `app register`.

### Fase 3: Template Node

- `node-prisma-postgres`.
- `AGENTS.md`.
- `ducks.yml`.
- Workflows Gitea.
- Compose com Postgres e healthcheck.

### Fase 4: Backups E Restore

- `backup.sh`.
- `restore_backup.sh`.
- restic.
- Garage.
- systemd timers.
- restore testado.

### Fase 5: Monitoramento Completo

- Prometheus.
- Grafana.
- Loki.
- Alloy.
- Alertmanager.
- node_exporter.
- cAdvisor.
- postgres_exporter.
- Uptime Kuma/blackbox.
- Dashboards.
- Alertas.

### Fase 6: Multi-Host

- Bootstrap Titan.
- Caddy local no Titan.
- Registro de app no Titan.
- Caddy edge roteando para Caddy local.
- Monitoramento remoto pela tailnet.

### Fase 7: Hardening

- Permissoes do usuario deploy.
- Secrets.
- Backups da propria infra.
- Copia externa dos backups.
- Teste de disaster recovery.
- Documentacao final.

## Referencias Oficiais Consultadas

- Gitea Actions / act_runner: https://docs.gitea.com/usage/actions/act-runner
- Gitea package registry: https://docs.gitea.com/usage/packages
- Gitea container registry: https://docs.gitea.com/1.22/usage/packages/container
- Docker Compose: https://docs.docker.com/compose
- Caddy reverse proxy: https://caddyserver.com/docs/caddyfile/directives/reverse_proxy
- Caddy Automatic HTTPS: https://caddyserver.com/docs/automatic-https
- Prisma Migrate: https://www.prisma.io/docs/orm/prisma-migrate/getting-started
- Prisma migrate CLI: https://docs.prisma.io/docs/cli/migrate
- PostgreSQL `pg_dump`: https://www.postgresql.org/docs/17/app-pgdump.html
- restic: https://restic.readthedocs.io/
- Grafana Alloy: https://grafana.com/docs/alloy/latest/introduction/
- Grafana Loki: https://grafana.com/docs/loki/latest/get-started/
- Prometheus node_exporter: https://github.com/prometheus/node_exporter
- Prometheus blackbox_exporter: https://github.com/prometheus/blackbox_exporter
- postgres_exporter: https://github.com/prometheus-community/postgres_exporter
- Garage: https://garagehq.deuxfleurs.fr/documentation/

## Resumo Final

O novo Ducks DevOps e um padrao operacional, nao uma plataforma propria.

Ele combina:

```text
Gitea + Actions + registry
Docker Compose
Caddy edge/local
PostgreSQL por app
Prisma para Node
Restic + Garage
Grafana + Prometheus + Loki + Alloy
Tailscale/headscale
ducksctl
ducks.yml
AGENTS.md
```

Com isso, cada app tem:

```text
1 repo
1 compose
1 Postgres
1 ducks.yml
1 AGENTS.md
1 deploy previsivel
1 backup previsivel
1 restore previsivel
1 dominio roteado
1 healthcheck
1 trilha de auditoria no Gitea
logs e metricas centralizados
```

Esse desenho preserva liberdade, reduz manutencao e evita bugs esquisitos causados por uma plataforma propria grande demais.
