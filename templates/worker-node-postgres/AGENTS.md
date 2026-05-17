# AGENTS.md

## Projeto

Tipo: worker-node-postgres

## Regras

- Worker nao deve ter rota publica por padrao.
- Healthcheck e interno.
- PostgreSQL por app.
- Producao usa `prisma migrate deploy`.
- Operacao passa por `ducksctl`.
