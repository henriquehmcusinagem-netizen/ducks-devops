# Ducks DevOps Novo

Repositorio operacional para padronizar deploy, backup, restore, roteamento e observabilidade dos projetos Ducks.

Este repo nao e um PaaS e nao possui API propria de deploy. A fonte da verdade e Git, cada app declara seu estado em `ducks.yml`, e a operacao fica em scripts auditaveis chamados pelo `bin/ducksctl`.

## Fluxo padrao

1. Crie um app a partir de `templates/node-prisma-postgres`.
2. Ajuste `ducks.yml`, `.env.example`, `compose.yaml` e o `AGENTS.md` do app.
3. Configure secrets no Gitea Actions e `.env` no host de destino.
4. Rode validacao local:

```bash
bin/ducksctl app validate --file templates/node-prisma-postgres/ducks.yml
bin/ducksctl caddy render --dry-run
```

5. Faca deploy por workflow Gitea ou manualmente:

```bash
bin/ducksctl app deploy --file ducks.yml --sha <commit-sha> --dry-run
```

Remova `--dry-run` somente no host certo, com Docker, secrets e registry configurados.

## Interfaces estaveis

```bash
bin/ducksctl app validate --file ducks.yml
bin/ducksctl app register --file ducks.yml
bin/ducksctl app publish --file ducks.yml --sha <sha>
bin/ducksctl app deploy --file ducks.yml --sha <sha>
bin/ducksctl app migrate --file ducks.yml
bin/ducksctl app backup --file ducks.yml
bin/ducksctl app restore --file ducks.yml --snapshot <id|latest> --confirm
bin/ducksctl app logs --file ducks.yml --follow
bin/ducksctl caddy render --dry-run
bin/ducksctl caddy validate --config build/Caddyfile
bin/ducksctl caddy reload --config build/Caddyfile
bin/ducksctl garage ensure-bucket --bucket ducks-backups
bin/ducksctl host bootstrap --host <name> --dry-run
```

## Estrutura

```text
bin/                    CLI principal
scripts/                Scripts chamados pelo ducksctl
templates/              Templates de novos projetos
actions/                Actions reutilizaveis para Gitea
systemd/                Timers de backup por app
infra/                  Exemplos de Gitea, Caddy, Garage, monitoring e manifests
docs/                   Guias operacionais
.gitea/workflows/       Workflows do proprio repo
PLANO_DUCKS_DEVOPS_NOVO.md
```

## Limites desta etapa

Este repositorio prepara a base replicavel. Ele nao instala Gitea, Caddy, Garage, monitoramento ou runners em servidor nesta etapa. Scripts remotos/destrutivos possuem `--dry-run` e restauracao exige `--confirm`.

## Documentacao

- [Arquitetura](docs/architecture.md)
- [Bootstrap](docs/bootstrap.md)
- [Deploy](docs/deploy.md)
- [Backup e restore](docs/backup-restore.md)
- [Monitoramento](docs/monitoring.md)
- [Disaster recovery](docs/disaster-recovery.md)
- [Manifests](docs/manifests.md)
- [Seguranca e secrets](docs/security-secrets.md)
