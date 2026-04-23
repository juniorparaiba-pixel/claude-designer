# 13. Estratégia de Hospedagem

## Visão Geral

- **VPS Linux (HostGator)** — distribuição Ubuntu 22.04 LTS ou Debian 12.
- **Nginx** como proxy reverso e servidor de arquivos estáticos (frontend).
- **Backend** Spring Boot executado como **serviço systemd** em usuário
  não-privilegiado.
- **SQL Server** em servidor dedicado (o mesmo que hospeda o ERP, em
  instância separada ou no mesmo SQL Server com autenticação segregada).
- **Observabilidade** em container Docker Compose isolado (Prometheus,
  Loki, Grafana).

```
Internet ── 443/80 ──► [VPS Nginx] ──► 127.0.0.1:8080  (Spring Boot / systemd)
                          │
                          └── /var/www/agenda-frontend  (estático)

                        (saída) ──► SQL Server (TLS, porta 1433)
                        (saída) ──► api.anthropic.com
```

---

## Topologia Recomendada

| Papel | Máquina | Specs mínimas (v1) |
|-------|---------|--------------------|
| App (Nginx + Spring Boot) | VPS-APP | 4 vCPU · 8 GB RAM · 60 GB SSD |
| Banco (SQL Server) | VPS-DB (ou servidor do ERP) | 8 vCPU · 16 GB RAM · 200 GB SSD |
| Observabilidade | VPS-OBS | 2 vCPU · 4 GB RAM · 80 GB SSD |

Na v2, separar dois VPS-APP atrás de balanceador (ou manter Nginx
balanceando) para HA.

---

## Provisionamento do VPS-APP

### 1. Hardening inicial

```bash
# Usuário não-root
adduser deploy
usermod -aG sudo deploy

# SSH
# /etc/ssh/sshd_config
#   PermitRootLogin no
#   PasswordAuthentication no
#   AllowUsers deploy
systemctl restart ssh

# Firewall
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp
ufw allow 80/tcp
ufw allow 443/tcp
ufw enable

# Fail2ban
apt install fail2ban -y
```

### 2. Dependências base

```bash
apt update && apt upgrade -y
apt install -y nginx certbot python3-certbot-nginx curl unzip \
               build-essential software-properties-common

# Java 21
apt install -y openjdk-21-jre-headless
```

### 3. Diretórios padrão

```
/opt/agenda/
├── backend/
│   ├── current/                    # symlink para release ativa
│   ├── releases/
│   │   └── 2026.04.23-1812/        # cada release é uma pasta
│   │       └── agenda-backend.jar
│   └── logs/
├── frontend/
│   ├── current -> /var/www/agenda-frontend
├── env/
│   └── prd.env                     # chmod 600, owner root
└── scripts/
    ├── deploy-backend.sh
    ├── deploy-frontend.sh
    └── rollback.sh
```

---

## Nginx

### `/etc/nginx/sites-available/agenda.conf`

```nginx
# --- Redireciona HTTP → HTTPS ---
server {
    listen 80;
    server_name app.dominio.com.br;
    return 301 https://$host$request_uri;
}

# --- Zona de rate limit ---
limit_req_zone $binary_remote_addr zone=auth_zone:10m  rate=10r/m;
limit_req_zone $binary_remote_addr zone=api_zone:10m   rate=120r/m;

# --- App ---
server {
    listen 443 ssl http2;
    server_name app.dominio.com.br;

    ssl_certificate     /etc/letsencrypt/live/app.dominio.com.br/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/app.dominio.com.br/privkey.pem;
    ssl_protocols       TLSv1.2 TLSv1.3;
    ssl_ciphers         HIGH:!aNULL:!MD5;
    ssl_prefer_server_ciphers on;

    # Headers de segurança
    add_header Strict-Transport-Security "max-age=31536000; includeSubDomains; preload" always;
    add_header X-Content-Type-Options nosniff always;
    add_header X-Frame-Options DENY always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;
    add_header Permissions-Policy "geolocation=(), microphone=(), camera=(self)" always;

    # CSP (ajustar conforme assets)
    add_header Content-Security-Policy "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: https:; connect-src 'self' https://api.anthropic.com" always;

    client_max_body_size 25m;                 # uploads (cartão, documentos)
    gzip on;
    gzip_types application/json text/css application/javascript image/svg+xml;

    # Frontend (SPA)
    root /var/www/agenda-frontend;
    index index.html;

    # Cache agressivo de assets com hash; index.html sempre fresco
    location ~* \.(?:js|css|woff2?|png|jpg|jpeg|svg|webp|avif)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
        try_files $uri =404;
    }

    location / {
        add_header Cache-Control "no-store";
        try_files $uri /index.html;
    }

    # API
    location /api/v1/auth {
        limit_req zone=auth_zone burst=20 nodelay;
        proxy_pass http://127.0.0.1:8080;
        include proxy_params;
    }
    location /api/ {
        limit_req zone=api_zone burst=60 nodelay;
        proxy_pass http://127.0.0.1:8080;
        include proxy_params;
    }

    # Actuator restrito à rede interna
    location /actuator/ {
        allow 10.0.0.0/8;
        deny all;
        proxy_pass http://127.0.0.1:8080;
        include proxy_params;
    }
}
```

`/etc/nginx/proxy_params`:

```
proxy_http_version 1.1;
proxy_set_header Host              $host;
proxy_set_header X-Real-IP         $remote_addr;
proxy_set_header X-Forwarded-For   $proxy_add_x_forwarded_for;
proxy_set_header X-Forwarded-Proto https;
proxy_set_header Upgrade           $http_upgrade;
proxy_set_header Connection        "upgrade";
proxy_read_timeout 120s;
proxy_send_timeout 120s;
proxy_buffering off;                       # para SSE da IA
```

### Certificados

```bash
certbot --nginx -d app.dominio.com.br -d hml.dominio.com.br
# Renovação automática via timer do systemd (vem por padrão)
```

---

## systemd — Backend

`/etc/systemd/system/agenda-backend.service`:

```ini
[Unit]
Description=Agenda Backend (Spring Boot)
After=network.target

[Service]
Type=simple
User=agenda
Group=agenda
WorkingDirectory=/opt/agenda/backend/current
EnvironmentFile=/opt/agenda/env/prd.env
ExecStart=/usr/bin/java \
  -XX:+UseG1GC \
  -XX:MaxRAMPercentage=75.0 \
  -XX:+ExitOnOutOfMemoryError \
  -Dfile.encoding=UTF-8 \
  -Djava.security.egd=file:/dev/./urandom \
  -jar /opt/agenda/backend/current/agenda-backend.jar \
  --spring.profiles.active=prd
SuccessExitStatus=143
Restart=on-failure
RestartSec=5
LimitNOFILE=65536

# Hardening
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=strict
ReadWritePaths=/opt/agenda/backend/logs
ProtectHome=true

[Install]
WantedBy=multi-user.target
```

Comandos:

```bash
systemctl daemon-reload
systemctl enable --now agenda-backend
journalctl -u agenda-backend -f
```

---

## Variáveis de Ambiente (`prd.env`)

```
# Banco principal
DB_URL=jdbc:sqlserver://db.interno:1433;databaseName=agenda;encrypt=true;trustServerCertificate=false
DB_USER=svc_agenda_app
DB_PASS=...

# Banco ERP (read-only)
ERP_DB_URL=jdbc:sqlserver://db.interno:1433;databaseName=ERP;encrypt=true;trustServerCertificate=false;applicationIntent=ReadOnly
ERP_DB_USER=svc_agenda_erp_ro
ERP_DB_PASS=...

# JWT
JWT_SECRET=...                       # 64 bytes base64
JWT_ACCESS_TTL=PT15M
JWT_REFRESH_TTL=P30D

# IA
ANTHROPIC_API_KEY=sk-ant-...
IA_ENABLED=true

# CORS
CORS_ALLOWED_ORIGINS=https://app.dominio.com.br

# Feature flags
FEATURE_MFA=true
FEATURE_WHATSAPP=false

# Observabilidade
MANAGEMENT_ENDPOINTS_WEB_BASE_PATH=/actuator
MANAGEMENT_METRICS_EXPORT_PROMETHEUS_ENABLED=true
OTEL_EXPORTER_OTLP_ENDPOINT=http://obs.interno:4318
```

Arquivo com `chmod 600`, owner `root:root`. Acesso de leitura para
`agenda` via `EnvironmentFile` do systemd.

---

## Deploy

### Pipeline (GitHub Actions → SSH)

```yaml
# .github/workflows/deploy-backend.yml (resumo)
on:
  push:
    branches: [main]
    paths: ["backend/**"]
jobs:
  build-deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with: { distribution: temurin, java-version: '21' }
      - run: mvn -B -f backend/pom.xml -pl app -am package -DskipTests=false
      - uses: appleboy/scp-action@v0.1.7
        with:
          host: ${{ secrets.DEPLOY_HOST }}
          username: deploy
          key: ${{ secrets.DEPLOY_SSH_KEY }}
          source: backend/app/target/agenda-backend.jar
          target: /opt/agenda/backend/releases/${{ github.sha }}/
      - uses: appleboy/ssh-action@v1
        with:
          host: ${{ secrets.DEPLOY_HOST }}
          username: deploy
          key: ${{ secrets.DEPLOY_SSH_KEY }}
          script: /opt/agenda/scripts/deploy-backend.sh ${{ github.sha }}
```

`deploy-backend.sh` (idempotente):

```bash
#!/usr/bin/env bash
set -euo pipefail
REL=$1
cd /opt/agenda/backend
ln -sfn "releases/$REL" current
sudo systemctl restart agenda-backend
# Smoke test
for i in {1..30}; do
  if curl -fsS http://127.0.0.1:8080/actuator/health/readiness > /dev/null; then
    echo "OK"; exit 0
  fi
  sleep 2
done
echo "Readiness failed — rolling back"
/opt/agenda/scripts/rollback.sh
exit 1
```

### Frontend

```bash
npm ci
npm run build        # dist/
rsync -az --delete dist/ deploy@host:/var/www/agenda-frontend/
```

### Migrações de Banco (Flyway)

- Executadas pelo próprio Spring Boot ao subir (profile `prd`).
- Em alternativa: `flyway migrate` num job isolado antes do restart.
- **Sempre** rodar `flyway info` em PR para validar versão.

---

## Backup

### SQL Server

- **Full** diário 02:00 (HH:MM UTC-3).
- **Differential** a cada 6 h.
- **Transaction log** a cada 15 min → **RPO 15 min**.
- Armazenado em storage offsite (criptografado).
- Teste de restore mensal.

### Aplicação

- `/opt/agenda/env/*.env` + `nginx/sites-*` incluídos em backup de
  configuração (restic ou rsnapshot para bucket).

---

## Escalabilidade Futura

Quando métricas exigirem:

1. Separar dois VPS-APP atrás de Nginx externo ou HAProxy.
2. Backend já é **stateless** — basta ativar sessões JWT compartilhadas
   (sem Spring Session) e sincronizar `refresh_token` (já no banco).
3. Adicionar Redis para cache distribuído (produtos ERP, prompts IA).
4. Mover observabilidade para SaaS (Grafana Cloud) se necessário.
5. Migrar para orquestração (Docker Compose → Swarm ou K8s) apenas se a
   operação justificar; até lá, systemd + Nginx é suficiente e mais
   simples de operar.

---

## Disaster Recovery

| Cenário | Procedimento | RTO |
|---------|--------------|-----|
| Crash backend | systemd reinicia automaticamente | segundos |
| Falha VPS-APP | Restaurar snapshot + re-apontar DNS | 1 h |
| Corrupção banco | Restore do backup | 1-2 h |
| Comprometimento credencial | Rotação automatizada via script | minutos |
| Incidente ERP | Sistema continua, IA e leituras degradam | n/a |
