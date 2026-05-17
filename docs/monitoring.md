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

## Padrao

Cada host envia logs para Loki e expoe metricas para Prometheus. Apps devem expor `/health` e, quando fizer sentido, `/metrics`.

## Validacao

```bash
docker compose -f infra/monitoring/compose.yaml config
docker compose -f infra/monitoring/compose.yaml up -d
```

Use os arquivos como base; ajuste volumes, dominios e secrets no host.
