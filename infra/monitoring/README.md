# Monitoring Stack

Exemplo de stack central para VPS. Ajuste dominios, volumes e secrets antes de usar.

```bash
cp .env.example .env
docker compose config
docker compose up -d
```

Logs de containers Docker sao coletados pelo Alloy via `/var/run/docker.sock` e enviados para Loki com labels de Compose quando disponiveis.
