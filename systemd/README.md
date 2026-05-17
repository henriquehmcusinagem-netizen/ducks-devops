# Systemd Backup Timers

Install on each host after placing `ducksctl` at `/opt/ducks/bin/ducksctl`.

```bash
sudo cp systemd/ducks-backup@.service /etc/systemd/system/
sudo cp systemd/ducks-backup@.timer /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now ducks-backup@meu-app.timer
```

Expected app manifest path:

```text
/srv/apps/<app>/current/ducks.yml
```

Optional environment file:

```text
/etc/ducks/<app>/backup.env
```
