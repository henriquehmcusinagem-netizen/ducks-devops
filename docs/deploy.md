# Deploy

O deploy padrao e Docker Compose com imagem tagueada pelo commit.

## Validar app

```bash
bin/ducksctl app validate --file ducks.yml
```

## Dry-run

```bash
bin/ducksctl app deploy --file ducks.yml --sha <commit-sha> --dry-run
```

## Execucao real

Execute apenas no host certo, com registry autenticado, `.env` configurado e Docker disponivel:

```bash
bin/ducksctl app deploy --file ducks.yml --sha <commit-sha>
```

O script executa `docker compose pull`, `docker compose up -d --remove-orphans` e healthcheck.

## Migrations

Para apps Node com Prisma, rode `prisma migrate deploy` no container da aplicacao antes de liberar trafego quando a migracao for compativel. O template inclui `scripts/migrate.sh`.

## Rollback

O rollback operacional e trocar a tag de imagem para um SHA anterior e rodar o deploy novamente. Mudancas destrutivas de banco devem ter plano de rollback proprio.
