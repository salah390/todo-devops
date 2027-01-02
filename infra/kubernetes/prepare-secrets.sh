#!/usr/bin/env bash
set -euo pipefail
umask 077

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
terraform_dir="$root/infra/terraform/dev"
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"; unset ghcr_token slack_url' EXIT

for command in kubectl openssl python3 terraform; do
  if ! command -v "$command" >/dev/null 2>&1; then
    echo "Required command not found: $command" >&2
    exit 127
  fi
done

pushd "$terraform_dir" >/dev/null
public_ip="$(terraform output -raw public_ip)"
popd >/dev/null
if [[ -z "$public_ip" ]]; then
  echo "Terraform did not return a public IP; provision the VM first." >&2
  exit 1
fi

domain_suffix="${public_ip}.sslip.io"
echo "The demo hosts will use self-signed TLS on ${domain_suffix}."
echo "Browsers will warn until a trusted certificate is configured."
read -r -p "Type PREPARE to create namespaces and Kubernetes Secrets: " answer
if [[ "$answer" != "PREPARE" ]]; then
  echo "Cancelled without changing Kubernetes resources."
  exit 1
fi

read -r -p "GitHub username for GHCR: " ghcr_username
read -r -s -p "GHCR classic PAT with read:packages scope (not echoed): " ghcr_token
printf '\n'
if [[ -z "$ghcr_username" || -z "$ghcr_token" ]]; then
  echo "A GHCR username and read:packages PAT are required for a private package." >&2
  exit 2
fi

export GHCR_USERNAME="$ghcr_username"
export GHCR_TOKEN="$ghcr_token"
python3 - "$scratch/config.json" <<'PY'
import base64
import json
import os
import pathlib
import sys

auth = base64.b64encode(
    f"{os.environ['GHCR_USERNAME']}:{os.environ['GHCR_TOKEN']}".encode()
).decode()
pathlib.Path(sys.argv[1]).write_text(
    json.dumps({"auths": {"ghcr.io": {"auth": auth}}}),
    encoding="utf-8",
)
PY
unset GHCR_USERNAME GHCR_TOKEN

for environment in dev recette prod; do
  namespace="todo-${environment}"
  host="todo-${environment}.${domain_suffix}"
  password="$(openssl rand -hex 32)"

  kubectl create namespace "$namespace" --dry-run=client -o yaml | kubectl apply -f -

  printf 'POSTGRES_PASSWORD=%s\n' "$password" >"$scratch/postgres.env"
  kubectl -n "$namespace" create secret generic todo-api-postgresql \
    --from-env-file="$scratch/postgres.env" \
    --dry-run=client -o yaml | kubectl apply -f -

  printf 'DATABASE_URL=postgresql+psycopg://todo:%s@todo-api-todo-api-postgresql:5432/todo\n' \
    "$password" >"$scratch/database.env"
  kubectl -n "$namespace" create secret generic todo-api-database \
    --from-env-file="$scratch/database.env" \
    --dry-run=client -o yaml | kubectl apply -f -

  kubectl -n "$namespace" create secret generic ghcr-pull-secret \
    --type=kubernetes.io/dockerconfigjson \
    --from-file=.dockerconfigjson="$scratch/config.json" \
    --dry-run=client -o yaml | kubectl apply -f -

  openssl req -x509 -nodes -days 90 -newkey rsa:2048 \
    -keyout "$scratch/tls.key" \
    -out "$scratch/tls.crt" \
    -subj "/CN=${host}" \
    -addext "subjectAltName=DNS:${host}" >/dev/null 2>&1
  kubectl -n "$namespace" create secret tls todo-api-tls \
    --cert="$scratch/tls.crt" \
    --key="$scratch/tls.key" \
    --dry-run=client -o yaml | kubectl apply -f -
done

kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -

grafana_password="$(openssl rand -hex 32)"
printf 'admin-user=admin\nadmin-password=%s\n' "$grafana_password" >"$scratch/grafana.env"
kubectl -n monitoring create secret generic grafana-admin \
  --from-env-file="$scratch/grafana.env" \
  --dry-run=client -o yaml | kubectl apply -f -
unset grafana_password

read -r -s -p "Slack incoming-webhook URL for Alertmanager (not echoed): " slack_url
printf '\n'
if [[ -z "$slack_url" ]]; then
  echo "A Slack incoming webhook is required for Alertmanager delivery." >&2
  exit 2
fi
printf '%s' "$slack_url" >"$scratch/api_url"
kubectl -n monitoring create secret generic alertmanager-slack \
  --from-file=api_url="$scratch/api_url" \
  --dry-run=client -o yaml | kubectl apply -f -
unset slack_url

echo "Namespace Secrets prepared. No credentials were printed or written to the repository."
echo "Use hostnames todo-dev.${domain_suffix}, todo-recette.${domain_suffix}, and todo-prod.${domain_suffix}."
