# Arquitetura

Este documento resume a arquitetura operacional. O plano completo fica em [PLANO_DUCKS_DEVOPS_NOVO.md](../PLANO_DUCKS_DEVOPS_NOVO.md).

## Principio central

Git e a fonte da verdade. Cada aplicacao declara o necessario em `ducks.yml`, roda com Docker Compose e usa scripts locais para deploy, backup, restore e healthcheck.

## Componentes

- Gitea: codigo, Actions e registry OCI.
- Docker Compose: runtime dos apps em cada host.
- Caddy edge: TLS publico e roteamento de dominios na VPS.
- Caddy local: roteamento interno por host quando necessario.
- PostgreSQL: banco padrao por app.
- Prisma: ORM padrao para apps Node.
- restic: backup de dumps e arquivos.
- Garage: S3 compativel para repositorios restic e objetos.
- Prometheus, Alertmanager, Loki, Alloy, Grafana e Uptime Kuma: observabilidade.
- Tailscale/headscale: conectividade privada entre hosts.

## Roteamento

Nao existe Docker network multi-host. O padrao e:

```text
Internet -> Caddy edge na VPS -> tailnet -> Caddy local no host -> container local
```

Apps na propria VPS podem ser roteados diretamente pelo Caddy edge para containers locais.

## Contratos

- `ducks.yml`: contrato de app.
- `infra/hosts.yml`: inventario de hosts.
- `infra/apps.yml`: manifest de rotas para Caddy.
- `AGENTS.md`: instrucoes de operacao por repo para agentes de IA.

## Decisoes fora de escopo

Nao usar Kubernetes, Swarm, Nomad, service mesh, API propria de deploy, painel proprio de containers, banco central de deploy ou secret manager proprio dentro do Ducks.
