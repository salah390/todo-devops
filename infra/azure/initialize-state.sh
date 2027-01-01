#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  bash infra/azure/initialize-state.sh \
    --subscription-id <id> \
    --location <verified-region> \
    --name-prefix <short-lowercase-prefix> \
    --storage-account-name <unique-lowercase-name> \
    --confirm-cloud-resources

This creates a resource group and low-cost LRS storage account for Terraform
state. Review the plan and Azure for Students balance before confirming.
The script does not create the Kubernetes VM.
EOF
}

subscription_id=""
location=""
name_prefix=""
storage_account_name=""
confirmed=false

while (($#)); do
  case "$1" in
    --subscription-id) subscription_id="${2:?Missing subscription ID}"; shift 2 ;;
    --location) location="${2:?Missing region}"; shift 2 ;;
    --name-prefix) name_prefix="${2:?Missing name prefix}"; shift 2 ;;
    --storage-account-name) storage_account_name="${2:?Missing storage account name}"; shift 2 ;;
    --confirm-cloud-resources) confirmed=true; shift ;;
    --help|-h) usage; exit 0 ;;
    *) usage >&2; echo "Unknown argument: $1" >&2; exit 2 ;;
  esac
done

if [[ "$confirmed" != true ]]; then
  usage >&2
  echo "Refusing to create billable Azure resources without --confirm-cloud-resources." >&2
  exit 2
fi
if [[ -z "$subscription_id" || -z "$location" || -z "$name_prefix" || -z "$storage_account_name" ]]; then
  usage >&2
  exit 2
fi
if [[ ! "$subscription_id" =~ ^[[:xdigit:]-]{36}$ ]]; then
  echo "subscription-id must be a GUID." >&2
  exit 2
fi

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
bootstrap_dir="$root/terraform/bootstrap"
dev_dir="$root/terraform/dev"
remote_state_configured=false
if [[ -f "$bootstrap_dir/backend.hcl" ]]; then
  remote_state_configured=true
fi

for command in az terraform; do
  if ! command -v "$command" >/dev/null 2>&1; then
    echo "Required command not found: $command" >&2
    exit 127
  fi
done

current_subscription="$(az account show --query id -o tsv)"
if [[ "$current_subscription" != "$subscription_id" ]]; then
  az account set --subscription "$subscription_id"
fi

az account show --query '{name:name,id:id,state:state}' -o table
read -r -p "Confirm this is your active Azure for Students subscription and credits cover the state storage. Type CREATE to continue: " answer
if [[ "$answer" != "CREATE" ]]; then
  echo "Cancelled before planning or creating resources."
  exit 1
fi

pushd "$bootstrap_dir" >/dev/null
if [[ -f backend.hcl ]]; then
  terraform init -backend-config=backend.hcl
else
  terraform init -backend=false
fi
terraform plan \
  -var="location=$location" \
  -var="name_prefix=$name_prefix" \
  -var="storage_account_name=$storage_account_name" \
  -out=bootstrap.tfplan
terraform show bootstrap.tfplan
read -r -p "Review the plan above. Type CREATE to create the state resource group/storage only: " answer
if [[ "$answer" != "CREATE" ]]; then
  rm -f bootstrap.tfplan
  popd >/dev/null
  echo "Cancelled without creating Azure resources."
  exit 1
fi
terraform apply -auto-approve bootstrap.tfplan
rm -f bootstrap.tfplan
cat >backend.hcl <<EOF
resource_group_name  = "${name_prefix}-tfstate-rg"
storage_account_name = "${storage_account_name}"
container_name       = "tfstate"
key                  = "todo-devops/bootstrap.terraform.tfstate"
use_azuread_auth     = true
EOF
if [[ "$remote_state_configured" == true ]]; then
  terraform init -backend-config=backend.hcl
else
  terraform init -migrate-state -backend-config=backend.hcl
fi
popd >/dev/null

cat >"$dev_dir/backend.hcl" <<EOF
resource_group_name  = "${name_prefix}-tfstate-rg"
storage_account_name = "${storage_account_name}"
container_name       = "tfstate"
key                  = "todo-devops/dev.terraform.tfstate"
use_azuread_auth     = true
EOF

echo "Remote state backends configured. Azure Blob leases provide Terraform state locking."
echo "Next: create dev.tfvars from dev.tfvars.example, review costs and quota, then request approval before provisioning the VM."
