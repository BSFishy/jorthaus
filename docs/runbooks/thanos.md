# Thanos runbook

This runbook covers the host-native Prometheus Sidecars and the Kubernetes
Thanos Query, Store Gateway, and Compactor. The B2 backup design is deployed;
see [Thanos B2 block backup plan](../plans/thanos-b2-backup.md) for its
configuration and validation record.

## Data path and retention

- Gaia-01 and Gaia-02 keep independent Prometheus TSDBs with their existing
  `30d` time and `15GB` size retention limits.
- Prometheus emits fixed two-hour blocks (`min-block-duration=max-block-duration=2h`)
  so the Sidecar can ship blocks without Prometheus merging them first. The
  Sidecar uploads each closed block to the `thanos` SeaweedFS bucket; the WAL
  and currently open block are not yet in object storage.
- The Compactor is a single replica with persistent working storage. It
  compacts/downsamples blocks and retains raw, 5-minute, and 1-hour data for
  90 days. The two Store Gateway replicas serve the bucket to Query.
- Thanos Query is available through the internal ClusterIP service and at
  `https://metrics.jort.haus` through Traefik. The public route applies
  Authentik forward authentication and grants access only to the
  `jorthaus-admins` group; the Authentik outpost callback path routes directly
  to Authentik. The query service itself remains ClusterIP-only. Query
  availability depends on Kubernetes; this does not affect Prometheus
  scraping, local TSDB writes, or local alert evaluation.

The Thanos grant is bucket-scoped and includes delete permission for Compactor
retention. Its credentials are provisioned through the SeaweedFS S3 registry
and stored in OpenBao at `seaweedfs/data/s3/bindings/thanos`. Host Sidecars
read the binding through OpenBao Agent. Kubernetes Store Gateway and Compactor
read it through the `thanos-objstore` SecretProviderClass and the
`thanos-objstore` Kubernetes auth role. Do not copy these credentials into
manifests or command output. Follow the [SeaweedFS grant rotation procedure](seaweedfs.md#grant-credential-rotation-and-recovery)
when replacing the credential; CSI Secret updates do not refresh the Thanos
processes' environment variables.

## B2 block backup and isolated restore

The `thanos-block-backup` CronJob runs every six hours at minute 17 UTC. Its
init container replicates eligible blocks from SeaweedFS to B2; only after that
succeeds does its container run a one-shot Compactor against B2. The B2
Compactor applies 90-day retention at all resolutions and uses a dedicated
50Gi working PVC for local block downloads and compaction. Keep the replication
and B2 compaction steps serialized.

The backup Job uses its own SeaweedFS list/read-only grant and B2 read/write
key. Restore drills use the separate `thanos-block-restore-readonly`
ServiceAccount and `thanos-block-restore-readonly-openbao` SecretProviderClass,
which expose only the read-only B2 key. The corresponding OpenBao policy is
limited to the restore secret path.

For a restore drill, replicate B2 into a new disposable PVC using a local
`FILESYSTEM` object-store destination. Run `thanos tools bucket verify` and
`thanos tools bucket inspect` against that restored filesystem bucket, then
query it with an isolated Thanos Store and Query using a timestamp inside the
restored range. Never target the production SeaweedFS bucket or use the backup
Job's read/write B2 key. Remove the scratch PVC, temporary Job/Pod, ConfigMap,
and any CSI-synced restore Secret after the drill; retain the dedicated
read-only ServiceAccount, role, and SecretProviderClass for future drills.

## Health and upload checks

Check host services and Sidecar readiness without displaying credentials:

```bash
for h in gaia-01 gaia-02; do
  ssh matt@$h.node.jort.haus \
    'systemctl is-active prometheus thanos-sidecar vault-agent-thanos-sidecar; curl -fsS http://127.0.0.1:10902/-/ready'
done

ssh matt@gaia-01.node.jort.haus \
  'curl -fsS http://127.0.0.1:10902/metrics | grep -E "thanos_shipper_(uploads|upload_failures)_total"'
```

`thanos_shipper_uploads_total` counts completed Sidecar block uploads, and
`thanos_shipper_upload_failures_total` should remain zero. Check each replica
independently. A closed block uploads asynchronously after it becomes
available; a scrape interval does not determine S3 upload frequency.

Check the Kubernetes components, synced credential object metadata, and
Compactor/Store Gateway readiness:

```bash
kubectl -n thanos get pods -o wide
kubectl -n thanos get secret thanos-objstore-credentials
kubectl -n thanos logs statefulset/thanos-compactor --tail=50
```

The Secret command prints only metadata. Never use `kubectl get secret -o yaml`
for the credential Secret. Store Gateway's `thanos_bucket_store_blocks_loaded`
metric reports loaded object-store blocks. Thanos Query's
`/api/v1/stores` endpoint reports Sidecar and Store Gateway health and time
ranges; query it through the internal ClusterIP or a temporary local
port-forward.

Use the project runners to plan Authentik provider changes and inspect chart
changes before applying. Apply the Authentik provider first, then the Thanos
release so the forward-auth middleware has an application to evaluate:

```bash
just plan-apps
just k8s-diff thanos
just apply-apps
just k8s-apply thanos
```

## Provisioning and recovery safeguards

The bucket and grant are declared unconditionally in
`nix/modules/sliver/prometheus/s3.nix`, alongside the Prometheus sliver. The
leader-only SeaweedFS provisioner creates the bucket, scoped IAM
policy/identity, and OpenBao binding.
Its reconciliation is additive: removing a registry declaration does not
remove a bucket, IAM identity, policy, or OpenBao binding. Do not delete the
bucket as a routine cleanup or rotate its access key by reapplying Nix.

The Compactor must remain a singleton writer for this bucket. Preserve its
working PVC during ordinary upgrades. The SeaweedFS bucket is the durable
long-horizon copy; a Sidecar outage or object-store outage can delay uploads,
while destructive loss of a Prometheus host can lose its WAL, open block, and
other blocks not yet uploaded. Keep local Prometheus retention unchanged until
upload/recovery behavior and the required recovery point have been tested.
