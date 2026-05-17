# Bootstrap De Host

O bootstrap real de servidor e protegido por `--confirm`. O comando abaixo mostra o plano seguro:

```bash
bin/ducksctl host bootstrap --host vps --dry-run
bin/ducksctl host bootstrap --host titan --dry-run
```

Execucao remota via SSH:

```bash
bin/ducksctl host bootstrap --host titan --confirm
```

## Checklist manual

1. Criar usuario operacional com SSH.
2. Instalar Docker Engine e plugin Compose.
3. Criar diretorios:

```bash
sudo mkdir -p /opt/ducks /srv/apps /etc/ducks /var/backups/ducks /var/lib/ducks
docker network create caddy || true
docker network create monitoring || true
```

4. Instalar Caddy quando o host publicar rotas locais.
5. Instalar restic e configurar env por app em `/etc/ducks/<app>/restic.env`.
6. Configurar Tailscale/headscale.
7. Instalar exporters e Alloy para observabilidade.
8. Validar:

```bash
docker compose version
caddy version
restic version
tailscale status
```

## Gitea runner

Runners devem ser instalados apenas em hosts confiaveis. Secrets ficam no Gitea Actions e arquivos `.env` ficam no host, nunca no Git.
