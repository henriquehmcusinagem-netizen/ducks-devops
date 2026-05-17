# Backup E Restore

Backups de banco usam `pg_dump -Fc`. Arquivos de dump podem ser enviados para repositorios restic, preferencialmente armazenados em Garage S3.

## Backup

```bash
bin/ducksctl app backup --file ducks.yml --dry-run
bin/ducksctl app backup --file ducks.yml
```

O backup local fica no diretorio definido em `backup.local_dir`.
Quando `backup.restic_env` existir, o script envia o dump com tag do app e aplica retencao com `restic forget --prune`.

## Listar backups

```bash
bin/ducksctl app list-backups --file ducks.yml
```

## Restore

Restore e destrutivo e exige confirmacao explicita:

```bash
bin/ducksctl app restore --file ducks.yml --snapshot latest --confirm --dry-run
bin/ducksctl app restore --file ducks.yml --snapshot latest --confirm
```

Tambem e possivel informar o nome de um arquivo de dump existente no diretorio de backup.

## Restic

Cada app pode informar `backup.restic_env` no `ducks.yml`. Esse arquivo deve existir no host e exportar variaveis como:

```bash
RESTIC_REPOSITORY=s3:https://garage.example.invalid/ducks-restic/app
RESTIC_PASSWORD=change-me
AWS_ACCESS_KEY_ID=change-me
AWS_SECRET_ACCESS_KEY=change-me
```

Nao versionar esse arquivo.
