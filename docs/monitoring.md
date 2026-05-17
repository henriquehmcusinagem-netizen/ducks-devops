# Monitoramento

A stack de exemplo fica em `infra/monitoring`.

## Componentes

- Prometheus: metricas.
- Alertmanager: alertas.
- Grafana: dashboards.
- Loki: logs.
- Grafana Alloy: coleta de logs e metricas nos hosts.
- Uptime Kuma: checks HTTP.
- node_exporter: host.
- cAdvisor: containers.
- postgres_exporter: PostgreSQL por app quando necessario.
- blackbox_exporter: probes externos.

O exemplo tambem inclui:

- `rules/ducks-alerts.yml`
- `dashboards/ducks-overview.json`
- provisioning basico de datasources e dashboards do Grafana.

## Logs Docker

Alloy descobre containers via Docker socket e envia logs para Loki com labels:

```text
job="docker"
platform="docker"
container="<container>"
compose_project="<compose project>"
compose_service="<compose service>"
service_name="<container>"
container_id="<container id>"
image="<container image>"
```

Exemplos de consulta no Grafana/Loki:

```logql
{job="docker", compose_project="node-prisma-postgres"}
{job="docker", compose_service="app"}
```

As posicoes de leitura do Alloy ficam em volume persistente `alloy_data`.

## Padrao

Cada host envia logs para Loki e expoe metricas para Prometheus. Apps devem expor `/health` e, quando fizer sentido, `/metrics`.

## Validacao

```bash
docker compose -f infra/monitoring/compose.yaml config
docker compose -f infra/monitoring/compose.yaml up -d
```

Use os arquivos como base; ajuste volumes, dominios e secrets no host.
