#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  bash infra/azure/recreate.sh --private-key <path> --confirm-destroy

Requires Azure CLI authenticated to the intended subscription, Terraform,
Ansible, backend.hcl and dev.tfvars. It prints a destroy plan and requires
typing DESTROY before removing the current VM/network.
EOF
}

private_key=""
confirmed=false
while (($#)); do
  case "$1" in
    --private-key) private_key="${2:?Missing private-key path}"; shift 2 ;;
    --confirm-destroy) confirmed=true; shift ;;
    --help|-h) usage; exit 0 ;;
    *) usage >&2; echo "Unknown argument: $1" >&2; exit 2 ;;
  esac
done

if [[ "$confirmed" != true ]]; then
  usage >&2
  echo "Refusing to destroy infrastructure without --confirm-destroy." >&2
  exit 2
fi
if [[ -z "$private_key" || ! -f "$private_key" ]]; then
  echo "Provide an existing SSH private key outside the repository." >&2
  exit 2
fi

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
terraform_dir="$root/infra/terraform/dev"
playbook="$root/infra/ansible/site.yml"
variables_file="$terraform_dir/dev.tfvars"
backend_file="$terraform_dir/backend.hcl"

for command in az terraform ansible-playbook; do
  if ! command -v "$command" >/dev/null 2>&1; then
    echo "Required command not found: $command" >&2
    exit 127
  fi
done
for file in "$variables_file" "$backend_file"; do
  if [[ ! -f "$file" ]]; then
    echo "Required local config missing: $file" >&2
    exit 2
  fi
done
az account show --query '{name:name,id:id,state:state}' -o table

inventory="$(mktemp)"
destroy_plan="$terraform_dir/destroy.tfplan"
cleanup() {
  rm -f "$inventory" "$destroy_plan"
}
trap cleanup EXIT

pushd "$terraform_dir" >/dev/null
terraform init -backend-config=backend.hcl
terraform plan -destroy -var-file=dev.tfvars -out="$destroy_plan"
terraform show "$destroy_plan"
read -r -p "Review the destroy plan above. Type DESTROY to continue: " answer
if [[ "$answer" != "DESTROY" ]]; then
  echo "Cancelled; no resources were destroyed."
  exit 1
fi
terraform apply -auto-approve "$destroy_plan"
terraform apply -var-file=dev.tfvars -auto-approve
public_ip="$(terraform output -raw public_ip)"
admin_username="$(terraform output -raw admin_username)"
popd >/dev/null

printf '[k3s]\n%s ansible_user=%s\n' "$public_ip" "$admin_username" >"$inventory"
ansible-playbook \
  -i "$inventory" \
  --private-key "$private_key" \
  -e "k3s_tls_san=$public_ip" \
  -e 'ansible_ssh_common_args=-o StrictHostKeyChecking=accept-new' \
  "$playbook"
