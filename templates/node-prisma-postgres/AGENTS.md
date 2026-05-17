# AGENTS.md

Instrucoes para agentes neste app.

## Stack

- Node.js
- TypeScript
- Prisma
- PostgreSQL
- Docker Compose
- Gitea Actions

## Regras

- Nao commitar `.env`.
- Atualizar `ducks.yml` quando mudar porta, servico, banco, dominio ou scripts.
- Usar `prisma migrate dev` em desenvolvimento e `prisma migrate deploy` em producao.
- Antes de deploy, validar:

```bash
npm test
npm run build
npm run prisma:generate
```

- Para restore de banco, exigir `--confirm`.
