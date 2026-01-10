# Runbook 02 - Day-to-Day Operations

## Purpose
Use this repo safely for routine add-on management (diff, apply, uninstall) and validate each stage from Jenkins UI and CLI.

## Daily workflow overview
- Use Jenkins UI for all standard operations.
- Use CLI (on the Jenkins agent or server) for deeper validation and debugging.
- Prefer `ACTION=diff` before any changes.

## Step-by-step operations with checkpoints

### Operation A - Preview changes (diff)
1) Jenkins UI -> Job -> Build with Parameters.
2) Set parameters:
   - `ACTION=diff`
   - `CLUSTER_NAME`, `AWS_REGION`, `ROUTE53_HOSTED_ZONE_ID`, `DOMAIN_FILTER`
3) Run the build.

Checkpoint (UI): Stage output shows `--dry-run --debug` for all charts.

Checkpoint (CLI on agent):
```bash
helm list -n kube-system
helm list -n platform
```

### Operation B - Apply changes (install/upgrade)
1) Jenkins UI -> Job -> Build with Parameters.
2) Set `ACTION=apply`.
3) Run the build.

Checkpoint (UI): All stages succeed and complete in order.

Checkpoint (CLI on agent):
```bash
kubectl -n kube-system rollout status deployment/aws-load-balancer-controller --timeout=5m
kubectl -n kube-system rollout status deployment/metrics-server --timeout=5m
kubectl -n kube-system rollout status deployment/external-dns --timeout=5m
kubectl -n platform rollout status deployment/external-secrets --timeout=5m
```

### Operation C - Uninstall add-ons
1) Jenkins UI -> Job -> Build with Parameters.
2) Set `ACTION=uninstall` and run.

Checkpoint (UI): Uninstall stage completes without errors.

Checkpoint (CLI on agent):
```bash
helm list -n kube-system
helm list -n platform
```

## Validate add-ons end-to-end (CLI)
AWS Load Balancer Controller:
```bash
kubectl -n kube-system logs deployment/aws-load-balancer-controller --tail=50
```

metrics-server:
```bash
kubectl top nodes
```

ExternalDNS:
```bash
kubectl -n kube-system logs deployment/external-dns --tail=50
aws route53 list-resource-record-sets --hosted-zone-id "$ROUTE53_HOSTED_ZONE_ID" --max-items 10
```

External Secrets Operator:
```bash
kubectl -n platform get externalsecret
kubectl -n platform describe externalsecret example-secret
kubectl -n platform get secret example-secret
```

## Using the example manifests
Ingress sample:
1) Edit the host in `k8s/examples/ingress-sample.yaml`.
2) Apply and verify:
```bash
kubectl apply -f k8s/examples/ingress-sample.yaml
kubectl -n platform get ingress
```

ExternalSecret sample:
1) Create a Secrets Manager secret at `/platform/sample` with `username` and `password` keys.
2) Update the region in `k8s/examples/external-secret-sample.yaml` if needed.
3) Apply and verify:
```bash
kubectl apply -f k8s/examples/external-secret-sample.yaml
kubectl -n platform get externalsecret example-secret
kubectl -n platform get secret example-secret
```

## Risks and best practices
- ExternalDNS can change DNS records; use a strict `DOMAIN_FILTER`.
- Deleting IRSA roles before uninstalling add-ons can break running pods.
- metrics-server uses `--kubelet-insecure-tls` by default; tighten this if your environment supports proper kubelet certs.
- Use `ACTION=diff` for every change and keep a change log.
- Keep `EXTERNAL_SECRETS_PREFIX` narrow to minimize Secrets Manager access.
