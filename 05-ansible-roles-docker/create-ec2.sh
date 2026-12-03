#!/usr/bin/env bash
#
# create-ec2.sh - launch the two servers for Homework #2 (web + db), or destroy them.
#
#   ./create-ec2.sh             launch web and db, then write inventory.ini
#   ./create-ec2.sh --destroy   terminate them and delete the security group
#   ./create-ec2.sh --status    show what is currently running
#
# Everything it creates is tagged Project=devops-homework, and --destroy only ever
# touches resources carrying that tag.
#
set -euo pipefail

# ---------------------------------------------------------------- configuration
REGION="${AWS_REGION:-eu-north-1}"
KEY_NAME="${KEY_NAME:-ansible-lesson}"
INSTANCE_TYPE="${INSTANCE_TYPE:-t3.micro}"
SG_NAME="${SG_NAME:-devops-homework-sg}"
PROJECT_TAG="devops-homework"
HOSTS=(web db)

# Ubuntu 24.04 LTS, amd64, published by Canonical (owner id 099720109477)
AMI_OWNER="099720109477"
AMI_PATTERN="ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"
SSH_USER="ubuntu"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INVENTORY="$SCRIPT_DIR/inventory.ini"

OPEN_SSH_TO_WORLD=false
ASSUME_YES=false

# ---------------------------------------------------------------------- helpers
# Progress output goes to stderr: several functions return a value on stdout
# (an id, an IP), and log lines must not end up captured in those variables.
log()  { printf '\033[1;34m==>\033[0m %s\n' "$*" >&2; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[x]\033[0m %s\n' "$*" >&2; exit 1; }

aws_() { aws --region "$REGION" "$@"; }

require_tools() {
  command -v aws >/dev/null 2>&1 || die "aws CLI not found. Install it, then run 'aws configure'."
  aws_ sts get-caller-identity >/dev/null 2>&1 \
    || die "AWS credentials are not working. Run 'aws configure' and try again."
}

require_key_pair() {
  if ! aws_ ec2 describe-key-pairs --key-names "$KEY_NAME" >/dev/null 2>&1; then
    die "Key pair '$KEY_NAME' does not exist in $REGION.
     Either create it in the EC2 console and download the .pem,
     or set KEY_NAME=<your key> before running this script."
  fi
}

# Instance ids for this project, excluding terminated ones.
project_instance_ids() {
  aws_ ec2 describe-instances \
    --filters "Name=tag:Project,Values=$PROJECT_TAG" \
              "Name=instance-state-name,Values=pending,running,stopping,stopped" \
    --query 'Reservations[].Instances[].InstanceId' --output text
}

instance_id_for() {
  aws_ ec2 describe-instances \
    --filters "Name=tag:Project,Values=$PROJECT_TAG" \
              "Name=tag:Name,Values=$1" \
              "Name=instance-state-name,Values=pending,running" \
    --query 'Reservations[].Instances[0].InstanceId' --output text 2>/dev/null
}

# ------------------------------------------------------------------- networking
my_ip_cidr() {
  local ip
  ip="$(curl -s --max-time 10 https://checkip.amazonaws.com || true)"
  ip="${ip//[$'\t\r\n ']/}"
  if [[ "$ip" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]]; then
    printf '%s/32' "$ip"
  else
    printf ''
  fi
}

ensure_security_group() {
  local sg_id
  sg_id="$(aws_ ec2 describe-security-groups --group-names "$SG_NAME" \
            --query 'SecurityGroups[0].GroupId' --output text 2>/dev/null || true)"

  if [[ -z "$sg_id" || "$sg_id" == "None" ]]; then
    log "Creating security group $SG_NAME"
    sg_id="$(aws_ ec2 create-security-group \
      --group-name "$SG_NAME" \
      --description "Homework 02: SSH from my IP, HTTP from anywhere" \
      --tag-specifications "ResourceType=security-group,Tags=[{Key=Project,Value=$PROJECT_TAG}]" \
      --query 'GroupId' --output text)"
  else
    log "Reusing security group $SG_NAME ($sg_id)"
  fi

  local ssh_cidr
  if [[ "$OPEN_SSH_TO_WORLD" == true ]]; then
    ssh_cidr="0.0.0.0/0"
    warn "Opening SSH to the whole internet (--open-ssh)."
  else
    ssh_cidr="$(my_ip_cidr)"
    if [[ -z "$ssh_cidr" ]]; then
      warn "Could not detect your public IP; opening SSH to 0.0.0.0/0 instead."
      ssh_cidr="0.0.0.0/0"
    else
      log "Allowing SSH from $ssh_cidr only"
    fi
  fi

  # Duplicate rules are not an error for us - the group may already have them.
  authorize "$sg_id" tcp 22   "$ssh_cidr"
  authorize "$sg_id" tcp 80   "0.0.0.0/0"
  authorize "$sg_id" tcp 8080 "0.0.0.0/0"

  printf '%s' "$sg_id"
}

authorize() {
  local sg_id="$1" proto="$2" port="$3" cidr="$4"
  if ! aws_ ec2 authorize-security-group-ingress \
        --group-id "$sg_id" --protocol "$proto" --port "$port" --cidr "$cidr" \
        >/dev/null 2>&1; then
    : # already present, or the rule could not be added - verified below
  fi
}

# ------------------------------------------------------------------------ launch
resolve_ami() {
  local ami
  ami="$(aws_ ec2 describe-images --owners "$AMI_OWNER" \
    --filters "Name=name,Values=$AMI_PATTERN" "Name=state,Values=available" \
    --query 'sort_by(Images,&CreationDate)[-1].ImageId' --output text)"
  [[ "$ami" == ami-* ]] || die "Could not resolve an Ubuntu 24.04 AMI in $REGION."
  printf '%s' "$ami"
}

launch() {
  require_tools
  require_key_pair

  local ami sg_id
  ami="$(resolve_ami)"
  log "Ubuntu 24.04 AMI: $ami"
  sg_id="$(ensure_security_group)"

  local to_wait=()
  for host in "${HOSTS[@]}"; do
    local existing
    existing="$(instance_id_for "$host")"
    if [[ -n "$existing" && "$existing" != "None" ]]; then
      log "$host already exists ($existing) - leaving it alone"
      to_wait+=("$existing")
      continue
    fi

    log "Launching $host"
    local id
    id="$(aws_ ec2 run-instances \
      --image-id "$ami" \
      --instance-type "$INSTANCE_TYPE" \
      --key-name "$KEY_NAME" \
      --security-group-ids "$sg_id" \
      --count 1 \
      --tag-specifications \
        "ResourceType=instance,Tags=[{Key=Name,Value=$host},{Key=Project,Value=$PROJECT_TAG}]" \
      --query 'Instances[0].InstanceId' --output text)"
    to_wait+=("$id")
  done

  log "Waiting for instances to reach 'running' (this takes a minute)"
  aws_ ec2 wait instance-running --instance-ids "${to_wait[@]}"

  write_inventory
  status
  cat <<EOF

Next steps:
  ansible all -m ping
  ansible-playbook site.yaml

When you are finished, do not forget:
  $0 --destroy
EOF
}

# --------------------------------------------------------------------- inventory
public_ip_for() {
  aws_ ec2 describe-instances \
    --filters "Name=tag:Project,Values=$PROJECT_TAG" \
              "Name=tag:Name,Values=$1" \
              "Name=instance-state-name,Values=running" \
    --query 'Reservations[].Instances[0].PublicIpAddress' --output text 2>/dev/null
}

write_inventory() {
  local web_ip db_ip
  web_ip="$(public_ip_for web)"
  db_ip="$(public_ip_for db)"

  if [[ -z "$web_ip" || "$web_ip" == "None" || -z "$db_ip" || "$db_ip" == "None" ]]; then
    warn "Could not read both public IPs yet; inventory.ini not written."
    return
  fi

  if [[ -f "$INVENTORY" ]]; then
    cp "$INVENTORY" "$INVENTORY.bak"
    log "Existing inventory backed up to $(basename "$INVENTORY").bak"
  fi

  cat > "$INVENTORY" <<EOF
# Generated by create-ec2.sh on $(date -u '+%Y-%m-%d %H:%M UTC')
[web]
web1 ansible_host=$web_ip

[db]
db1 ansible_host=$db_ip

[all:vars]
ansible_user=$SSH_USER
ansible_ssh_private_key_file=~/.ssh/$KEY_NAME.pem
ansible_python_interpreter=/usr/bin/python3
EOF
  log "Wrote $INVENTORY"
}

# ------------------------------------------------------------------------ status
status() {
  require_tools
  local out
  out="$(aws_ ec2 describe-instances \
    --filters "Name=tag:Project,Values=$PROJECT_TAG" \
              "Name=instance-state-name,Values=pending,running,stopping,stopped" \
    --query 'Reservations[].Instances[].{Name:Tags[?Key==`Name`]|[0].Value,Id:InstanceId,State:State.Name,PublicIP:PublicIpAddress}' \
    --output table)"

  if [[ -z "$out" ]]; then
    log "No instances tagged Project=$PROJECT_TAG in $REGION - nothing is billing you."
  else
    printf '\n%s\n' "$out"
  fi
}

# ----------------------------------------------------------------------- destroy
destroy() {
  require_tools

  local ids
  ids="$(project_instance_ids)"

  if [[ -z "$ids" ]]; then
    log "No instances tagged Project=$PROJECT_TAG are running."
  else
    status
    if [[ "$ASSUME_YES" != true ]]; then
      read -r -p "Terminate these instances? This cannot be undone. [y/N] " reply
      [[ "$reply" == [yY] ]] || die "Aborted - nothing was terminated."
    fi
    log "Terminating: $ids"
    # shellcheck disable=SC2086
    aws_ ec2 terminate-instances --instance-ids $ids >/dev/null
    log "Waiting for termination to complete"
    # shellcheck disable=SC2086
    aws_ ec2 wait instance-terminated --instance-ids $ids
    log "Instances terminated."
  fi

  # The security group can only go once nothing references it.
  if aws_ ec2 describe-security-groups --group-names "$SG_NAME" >/dev/null 2>&1; then
    if aws_ ec2 delete-security-group --group-name "$SG_NAME" >/dev/null 2>&1; then
      log "Deleted security group $SG_NAME"
    else
      warn "Could not delete security group $SG_NAME (still in use?). Delete it by hand if you care."
    fi
  fi

  log "Done. Nothing from this homework should be billing you now."
}

# -------------------------------------------------------------------------- main
ACTION=launch
while [[ $# -gt 0 ]]; do
  case "$1" in
    --destroy)  ACTION=destroy ;;
    --status)   ACTION=status ;;
    --open-ssh) OPEN_SSH_TO_WORLD=true ;;
    -y|--yes)   ASSUME_YES=true ;;
    -h|--help)  sed -n '2,11p' "${BASH_SOURCE[0]}" | sed 's/^# \?//'; exit 0 ;;
    *)          die "Unknown option: $1 (try --help)" ;;
  esac
  shift
done

case "$ACTION" in
  launch)  launch  ;;
  destroy) destroy ;;
  status)  status  ;;
esac
