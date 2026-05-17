# Seguranca E Secrets

## Regras

- Nunca versionar `.env` real.
- Nunca versionar tokens, senhas, chaves privadas ou arquivos restic reais.
- `.env.example` deve conter apenas placeholders.
- Secrets de CI ficam no Gitea Actions.
- Secrets de runtime ficam no host em `/etc/ducks/<app>/`.
- Registro DNS Cloudflare usa `CLOUDFLARE_API_TOKEN` e `CLOUDFLARE_ZONE_ID` no ambiente local/runner; nao versionar esses valores.

## Arquivos permitidos

- `.env.example`
- `restic.env.example`
- `garage.toml.example`
- manifests com dominios e enderecos nao sensiveis

## Validacao local

```bash
find . -name '.env' -o -name '*.pem' -o -name '*secret*'
```

Revise qualquer resultado antes de commitar.
