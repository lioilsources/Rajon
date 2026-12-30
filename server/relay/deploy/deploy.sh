#!/usr/bin/env bash
# Deploy the relay from the Mac to the NAS. The tunnel and DNS record are created once.
set -euo pipefail
cd "$(dirname "$0")"
NAS=${NAS:-joda}
RELAY_HOST=${RELAY_HOST:-rajon-relay.ol1n.com}

(cd .. && GOOS=linux GOARCH=amd64 CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o deploy/relay .)
ssh "$NAS" 'mkdir -p ~/deploy/Rajon'
rsync -a --exclude 'cloudflared/*.json' --exclude cloudflared/config.yml --exclude .env ./ "$NAS":deploy/Rajon/

ssh "$NAS" RELAY_HOST="$RELAY_HOST" WHO="$USER@$(hostname -s)" bash -s <<'REMOTE'
set -euo pipefail
cd ~/deploy/Rajon
if [ ! -f cloudflared/config.yml ]; then
  # --config /dev/null: never fall back to another tunnel's config in the home directory.
  cf() { cloudflared tunnel --config /dev/null --origincert ~/.cloudflared/cert.pem "$@" 2>/dev/null; }
  tunnel_id() { cf list -o json | python3 -c \
    'import sys,json;print(next((t["id"] for t in json.load(sys.stdin) if t["name"]=="rajon"),""))'; }
  ID=$(tunnel_id)
  [ -n "$ID" ] || { cf create rajon >/dev/null; ID=$(tunnel_id); }
  [ -n "$ID" ] || { echo "tunnel rajon not created" >&2; exit 1; }
  install -m 644 ~/.cloudflared/"$ID".json cloudflared/"$ID".json # nonroot in the container
  cf route dns "$ID" "$RELAY_HOST"
  sed "s/<TUNNEL-ID>/$ID/g; s/<HOSTNAME>/$RELAY_HOST/" cloudflared/config.yml.example > cloudflared/config.yml
fi
[ -f .env ] || { echo "~/deploy/Rajon/.env is missing, see .env.example" >&2; exit 1; }
docker compose up -d --build
docker compose ps
echo "{\"action\":\"deploy\",\"repo\":\"Rajon\",\"ts\":\"$(date -u +%FT%TZ)\",\"who\":\"$WHO\",\"note\":\"relay\"}" >> ~/deploy/events.jsonl
REMOTE

curl -sS -m 10 --retry 5 --retry-delay 3 --retry-all-errors "https://$RELAY_HOST/healthz"
