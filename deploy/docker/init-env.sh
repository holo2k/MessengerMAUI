#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
umask 077

if [[ -e .env.server ]]; then
    printf '%s\n' 'Keeping existing .env.server.'
    exit 0
fi

postgres_password=$(openssl rand -hex 24)
minio_user=messenger-store
minio_password=$(openssl rand -hex 24)
cat > .env.server <<ENV
POSTGRES_PASSWORD=$postgres_password
MINIO_ROOT_USER=$minio_user
MINIO_ROOT_PASSWORD=$minio_password
ASPNETCORE_ENVIRONMENT=Development
ConnectionStrings__Messenger='Host=postgres;Port=5432;Database=messenger;Username=messenger;Password=$postgres_password;Timeout=5;Command Timeout=30'
Encryption__ActiveKeyVersion=1
Encryption__Keys__1=$(openssl rand -base64 32)
BlindIndex__Key=$(openssl rand -base64 32)
ChallengeHash__Key=$(openssl rand -base64 32)
Jwt__Issuer=messenger-teaching
Jwt__Audience=messenger-clients
Jwt__SigningKey=$(openssl rand -base64 32)
Sms__Provider=Development
Minio__Endpoint=https://api.projectdomain.ru
Minio__AccessKey=$minio_user
Minio__SecretKey=$minio_password
Minio__Bucket=messenger-private
Cors__AllowedOrigins__0=https://api.projectdomain.ru
Cors__AllowedOrigins__1=https://projectdomain.ru
ReverseProxy__KnownProxies__0=172.30.24.1
ENV
