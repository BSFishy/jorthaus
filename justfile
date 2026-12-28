set dotenv-load
set default-list := true

import 'kubernetes/justfile'
import 'terraform/justfile'

# initialize the Terraform providers used for application configuration
[group('terraform')]
[working-directory: 'terraform/apps']
init-apps:
  tofu init

# plan application configuration with the Authentik token read directly from OpenBao
[group('terraform')]
[working-directory: 'terraform/apps']
plan-apps:
  AUTHENTIK_URL=https://auth.jort.haus AUTHENTIK_TOKEN="$(vault kv get -mount=authentik -field=token terraform)" tofu plan

# apply application configuration with the Authentik token read directly from OpenBao
[group('terraform')]
[working-directory: 'terraform/apps']
apply-apps:
  AUTHENTIK_URL=https://auth.jort.haus AUTHENTIK_TOKEN="$(vault kv get -mount=authentik -field=token terraform)" tofu apply

# synchronize the version-controlled AppDaemon apps into its persistent volume
[script]
[group('kubernetes')]
appdaemon-deploy:
  set -euo pipefail
  test -f appdaemon-apps/apps.yaml
  pod=$(kubectl -n home-assistant get pod -l app.kubernetes.io/name=appdaemon -o jsonpath='{.items[0].metadata.name}')
  tar --exclude='apps.yaml' --exclude='__pycache__' --exclude='*.pyc' -C appdaemon-apps -cf - . \
    | kubectl -n home-assistant exec -i "$pod" -c appdaemon -- tar -C /conf/apps -xf -
  cat appdaemon-apps/apps.yaml \
    | kubectl -n home-assistant exec -i "$pod" -c appdaemon -- sh -ec 'cat > /conf/apps/.apps.yaml.next && mv /conf/apps/.apps.yaml.next /conf/apps/apps.yaml'
  kubectl -n home-assistant logs deployment/appdaemon -c appdaemon --tail=20

# verify nix diagnostics pass
[group('nix')]
nix-check:
  find . -name '*.nix' | xargs nil diagnostics --deny-warnings
  nix --option abort-on-warn true --option warn-dirty false flake check --all-systems

# run the Forgejo Runner rootless BuildKit and resource-limit NixOS VM test
[group('nix')]
nix-test-forgejo-runner:
  nix build --no-link -L .#forgejo-runner-vm-test

# validate static and generated Prometheus alert rules
[group('nix')]
prometheus-rules-test:
  nix-shell -p prometheus.cli python3 --run 'promtool check rules nix/modules/sliver/prometheus/rules.yml && promtool test rules nix/modules/sliver/prometheus/rules.test.yml && promtool test rules nix/modules/sliver/prometheus/openbao-backup-rules.test.yml && promtool test rules nix/modules/sliver/prometheus/victorialogs-backup-rules.test.yml && promtool test rules nix/modules/sliver/prometheus/kubernetes-rules.test.yml && promtool test rules nix/modules/sliver/prometheus/kubernetes-resource-rules.test.yml && promtool test rules nix/modules/sliver/prometheus/xfs-quota-rules.test.yml && scripts/test-xfs-project-quota-metrics && scripts/test-prometheus-systemd-rules'

# ssh into a nixos node
[group('nix')]
ssh host:
  ssh matt@{{host}}.node.jort.haus

# reboot a nixos node
[group('nix')]
reboot host:
  ssh matt@{{host}}.node.jort.haus sudo reboot

# build and switch a nixos node
[group('nix')]
switch host:
  # TODO: Orchestrate K3s-restarting switches: detect K3s, cordon and drain
  # before activation, then uncordon after recovery only if this switch did.
  nh os switch --elevation-strategy passwordless --show-activation-logs --target-host {{host}}.node.jort.haus .#{{host}}

# Restart K3s on one healthy node using the documented cordon/drain procedure.
[group('kubernetes')]
restart-k8s host:
  scripts/restart-k8s-node '{{host}}'

# Recover a node that is already NotReady and cordoned.
[group('kubernetes')]
recover-k8s host:
  scripts/recover-k8s-node '{{host}}'

# install a nixos node from a live environment over ssh
[group('nix')]
install-node target host:
  nix run nixpkgs#nixos-anywhere -- --flake .#{{host}} {{target}}

# create or edit an agenix-managed secret file
[group('secret')]
secret-edit name:
  agenix -e secrets/{{name}} -i "$HOME/.ssh/id_ed25519"

# re-encrypts all secrets with specified recipients
[group('secret')]
secret-rekey:
  agenix -r -i "$HOME/.ssh/id_ed25519"

# generate and encrypt a new random hex secret
[script]
[group('secret')]
secret-random name bytes='32':
  tmp=$(printf %s "$(nix-shell -p openssl --run 'openssl rand -hex {{bytes}}')")
  printf %s "$tmp" | agenix -e secrets/{{name}}

# Create the encrypted static K3s datastore password without printing plaintext.
[group('secret')]
create-k3s-datastore-secret:
  scripts/create-k3s-datastore-secret

# Create the encrypted static SeaweedFS PostgreSQL password.
[group('secret')]
create-seaweedfs-postgres-secret:
  scripts/create-seaweedfs-postgres-secret

# Apply the declarative PostgreSQL roles and grants through the host oneshot.
[group('postgres')]
postgres-ensure:
  ssh matt@gaia-01.node.jort.haus sudo systemctl start jorthaus-postgres-ensure.service

# Show databases with default or individual collation version mismatches.
[group('postgres')]
postgres-collation-plan:
  ssh matt@gaia-01.node.jort.haus sudo jorthaus-postgres-collation-maintenance plan

# Reindex one selected database and refresh its outdated collation versions.
[script]
[group('postgres')]
postgres-collation-refresh database backup_ref confirmation:
  set -euo pipefail
  [[ '{{confirmation}}' == 'REINDEX-AND-REFRESH-POSTGRES-COLLATIONS' ]] || { echo 'Supply the exact collation maintenance confirmation phrase.' >&2; exit 2; }
  [[ '{{backup_ref}}' =~ ^[A-Za-z0-9][A-Za-z0-9_.-]*$ ]] || { echo 'Supply the verified WAL-G backup reference.' >&2; exit 2; }
  ssh matt@gaia-01.node.jort.haus sudo jorthaus-postgres-collation-maintenance execute \
    --database '{{database}}' \
    --backup-ref '{{backup_ref}}' \
    --writers-quiesced \
    --confirm '{{confirmation}}'

[script]
[group('valkey')]
oneuptime-valkey-user-bootstrap host confirmation='':
  scripts/bootstrap-oneuptime-valkey-user '{{host}}' '{{confirmation}}'

# Stage, roll back, or retire a SeaweedFS S3 grant key without printing it.
[script]
[group('seaweedfs')]
seaweedfs-s3-rotate phase grant confirmation='':
  scripts/run-seaweedfs-s3-operation rotate '{{phase}}' '{{grant}}' '{{confirmation}}'

# Exercise PUT/HEAD/GET/DELETE through a selected Gaia SeaweedFS filer.
[group('seaweedfs')]
seaweedfs-s3-canary host='gaia-03':
  scripts/run-seaweedfs-s3-operation canary '{{host}}'

# Encrypt the public K3s server CA for the host-native Prometheus pair.
[group('secret')]
create-prometheus-kubelet-ca:
  scripts/create-prometheus-kubelet-ca

# Issue a one-year TokenRequest token for host-native kubelet scraping.
[group('secret')]
create-prometheus-kubelet-token mode='create':
  scripts/create-prometheus-kubelet-token '{{mode}}'

# Issue one-year TokenRequest tokens for Kubernetes metrics scraping.
[group('secret')]
create-prometheus-control-plane-token mode='create':
  scripts/create-prometheus-control-plane-token '{{mode}}'

[group('secret')]
create-prometheus-app-metrics-token mode='create':
  scripts/create-prometheus-app-metrics-token '{{mode}}'

# generate & encrypt new openbao unsealing key
[group('secret')]
openbao-key name:
  just secret-random {{name}} 32

[script]
[group('secret')]
create-openbao-backup-approle-secrets:
  set -euo pipefail
  role_id_file=secrets/openbao-backup-approle-role-id.age
  secret_id_file=secrets/openbao-backup-approle-secret-id.age
  test ! -e "$role_id_file" && test ! -e "$secret_id_file"
  bao read -field=role_id auth/approle/role/openbao-raft-backup/role-id \
    | agenix -e "$role_id_file"
  bao write -f -field=secret_id auth/approle/role/openbao-raft-backup/secret-id \
    | agenix -e "$secret_id_file"

[script]
[group('secret')]
create-victorialogs-backup-approle-secrets:
  set -euo pipefail
  role_id_file=secrets/victorialogs-backup-approle-role-id.age
  secret_id_file=secrets/victorialogs-backup-approle-secret-id.age
  test ! -e "$role_id_file" && test ! -e "$secret_id_file"
  bao read -field=role_id auth/approle/role/victorialogs-backup/role-id \
    | agenix -e "$role_id_file"
  bao write -f -field=secret_id auth/approle/role/victorialogs-backup/secret-id \
    | agenix -e "$secret_id_file"

# Create and encrypt the shared OpenBao metal AppRole credentials.
[script]
[group('secret')]
create-openbao-metal-approle-secrets:
  set -euo pipefail
  role_id_file=secrets/openbao-metal-role-id.age
  secret_id_file=secrets/openbao-metal-secret-id.age
  if [ ! -e "$role_id_file" ]; then
    bao read -field=role_id auth/approle/role/metal-agent/role-id \
      | agenix -e "$role_id_file"
  fi
  test ! -e "$secret_id_file"
  bao write -f -field=secret_id auth/approle/role/metal-agent/secret-id \
    | agenix -e "$secret_id_file"

# Create and encrypt one host's NATS PKI signer AppRole credentials.
[script]
[group('secret')]
create-nats-pki-approle-secrets host:
  set -euo pipefail
  host='{{host}}'
  case "$host" in gaia-01|gaia-02|gaia-03) ;; *) echo 'Host must be gaia-01, gaia-02, or gaia-03.' >&2; exit 1 ;; esac
  role_id_file="secrets/nats-pki-$host-role-id.age"
  secret_id_file="secrets/nats-pki-$host-secret-id.age"
  test ! -e "$role_id_file" && test ! -e "$secret_id_file"
  bao read -field=role_id "auth/approle/role/nats-route-$host/role-id" \
    | agenix -e "$role_id_file"
  bao write -f -field=secret_id "auth/approle/role/nats-route-$host/secret-id" \
    | agenix -e "$secret_id_file"

# Check whether the OpenBao metal mount and AppRole are readable without printing identifiers.
[group('openbao')]
openbao-metal-status:
  if bao read sys/mounts/metal >/dev/null 2>&1; then echo 'metal mount: present'; else echo 'metal mount: absent'; fi
  if bao read -field=role_id auth/approle/role/metal-agent/role-id >/dev/null 2>&1; then echo 'metal AppRole: present'; else echo 'metal AppRole: absent'; fi

# Store a repository-scoped Forgejo Actions runner registration token in OpenBao without echoing it.
[script]
[group('openbao')]
forgejo-runner-token-set:
  set -euo pipefail
  test -t 0 || { echo 'Run this recipe from an interactive terminal.' >&2; exit 1; }
  printf 'Forgejo repository runner registration token: '
  stty -echo
  trap 'stty echo; unset token' EXIT HUP INT TERM
  IFS= read -r token
  stty echo
  printf '\n'
  test -n "$token"
  printf '%s' "$token" | bao kv put -mount=metal forgejo/runner-registration token=-

# Store the Forgejo API token used to provision global runners without echoing it.
[script]
[group('openbao')]
forgejo-runner-api-token-set:
  set -euo pipefail
  test -t 0 || { echo 'Run this recipe from an interactive terminal.' >&2; exit 1; }
  printf 'Forgejo global-runner API token: '
  stty -echo
  trap 'stty echo; unset token' EXIT HUP INT TERM
  IFS= read -r token
  stty echo
  printf '\n'
  test -n "$token"
  printf '%s' "$token" | bao kv put -mount=metal forgejo/runner-provisioner token=- >/dev/null

# Create a global runner and store its UUID and token in OpenBao.
[group('openbao')]
forgejo-runner-create host:
  scripts/create-forgejo-runner '{{host}}'

# Initialize the OpenBao Restic repository once on a deployed host.
[group('openbao')]
openbao-backup-init host:
  ssh matt@{{host}}.node.jort.haus sudo systemctl start openbao-raft-backup-init.service

# Run the host-native OpenBao backup once on the selected node.
[group('openbao')]
openbao-backup-run host:
  ssh matt@{{host}}.node.jort.haus sudo systemctl start openbao-raft-backup.service

# Check the Restic repository and preview the configured retention policy.
[group('openbao')]
openbao-backup-verify host:
  ssh matt@{{host}}.node.jort.haus sudo systemctl start openbao-raft-backup-verify.service
  ssh matt@{{host}}.node.jort.haus sudo systemctl start openbao-raft-backup-metrics.service

# Initialize the VictoriaLogs Restic repository once on the selected backup host.
[group('victorialogs')]
victorialogs-backup-init:
  ssh matt@gaia-01.node.jort.haus sudo systemctl start victorialogs-backup-init.service

# Run a VictoriaLogs partition snapshot backup on the selected backup host.
[group('victorialogs')]
victorialogs-backup-run:
  ssh matt@gaia-01.node.jort.haus sudo systemctl start victorialogs-backup.service

# Check the VictoriaLogs Restic repository and preview its retention policy.
[group('victorialogs')]
victorialogs-backup-verify:
  ssh matt@gaia-01.node.jort.haus sudo systemctl start victorialogs-backup-verify.service
  ssh matt@gaia-01.node.jort.haus sudo systemctl start victorialogs-backup-metrics.service
