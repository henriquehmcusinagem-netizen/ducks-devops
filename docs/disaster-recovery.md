# Disaster Recovery

O objetivo e reconstruir a operacao a partir de Git, backups restic e manifests.

## Ordem de recuperacao

1. Subir host base com Docker, Caddy, restic e Tailscale/headscale.
2. Clonar este repositorio.
3. Restaurar Gitea ou apontar para remoto GitHub temporario.
4. Restaurar Garage/restic se necessario.
5. Renderizar Caddy:

```bash
bin/ducksctl caddy render --output build/Caddyfile
bin/ducksctl caddy validate --config build/Caddyfile
```

6. Para cada app, restaurar banco e subir Compose:

```bash
bin/ducksctl app restore --file ducks.yml --snapshot latest --confirm
bin/ducksctl app deploy --file ducks.yml --sha <sha>
```

## Evidencias a registrar

- SHA restaurado de cada app.
- Snapshot restic usado.
- Dump PostgreSQL usado.
- Data e hora de troca de DNS ou reload Caddy.
- Resultado de healthcheck.
