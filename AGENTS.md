# AGENTS.md

Regras para agentes de IA trabalhando neste repositorio.

## Objetivo do repo

Este repo e o kit operacional do Ducks DevOps Novo. Ele deve continuar simples, auditavel e baseado em ferramentas maduras: Git, Gitea Actions, Docker Compose, Caddy, PostgreSQL, Prisma, restic, Garage, Prometheus, Loki e Grafana.

## Regras de edicao

- Nao adicionar credenciais reais, `.env` reais, tokens, chaves SSH, senhas ou endpoints privados sensiveis.
- Preferir scripts shell pequenos e idempotentes a servicos proprios.
- Manter `ducks.yml` como contrato declarativo de app.
- Manter comandos perigosos com `--dry-run` ou `--confirm`.
- Evitar Kubernetes, Swarm, Nomad, service mesh, dashboard proprio e API propria de deploy.
- Atualizar docs quando alterar interface de `ducksctl`, estrutura de manifesto ou fluxo operacional.
- Usar ASCII em novos arquivos, salvo quando houver motivo claro.

## Validacao minima antes de finalizar

```bash
bash -n bin/ducksctl scripts/*.sh templates/node-prisma-postgres/scripts/*.sh
bin/ducksctl --help
bin/ducksctl app validate --file templates/node-prisma-postgres/ducks.yml
bin/ducksctl app validate --file templates/static-site/ducks.yml
bin/ducksctl app validate --file templates/worker-node-postgres/ducks.yml
bin/ducksctl app validate --file templates/python-postgres/ducks.yml
bin/ducksctl caddy render --dry-run
```

Se Docker, Caddy ou restic nao estiverem disponiveis localmente, registre isso no resultado e valide estaticamente.
