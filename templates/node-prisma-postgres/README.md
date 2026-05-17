# Node Prisma Postgres Template

Template para apps Node com Prisma, PostgreSQL, Docker Compose, Gitea Actions e contratos Ducks DevOps.

## Desenvolvimento local

```bash
cp .env.example .env
npm install
npm run prisma:generate
npm run dev
```

## Docker Compose

```bash
docker compose up --build
```

## Operacao

```bash
scripts/deploy.sh --sha <commit-sha> --dry-run
scripts/migrate.sh --dry-run
scripts/backup.sh --dry-run
scripts/restore_backup.sh --snapshot latest --confirm --dry-run
scripts/healthcheck.sh --dry-run
```

O manifesto principal e `ducks.yml`.
