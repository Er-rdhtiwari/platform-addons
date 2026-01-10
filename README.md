# platform-addons

Installs and manages essential EKS add-ons with Helm, fully automated via Jenkins. IRSA is used for AWS Load Balancer Controller, ExternalDNS, and External Secrets Operator. No secrets are stored in git.

Add-on install order:
1) AWS Load Balancer Controller
2) metrics-server
3) ExternalDNS (Route53)
4) External Secrets Operator (AWS Secrets Manager)

## Repo layout
- `Jenkinsfile` - Jenkins pipeline
- `scripts/` - kubeconfig, preflight, and IRSA automation
- `k8s/` - namespaces and example manifests
- `helm/` - values files per add-on
- `RUNBOOK-01-BOOTSTRAP.md` - Jenkins setup and first install
- `RUNBOOK-02-OPERATIONS.md` - day-to-day operations
- `RUNBOOK-03-CHANGE-MGMT.md` - change management and git workflow
- `RUNBOOK-04-EKS-ACCESS.md` - EKS API access and DNS troubleshooting

## Chart versions (pinned)
- AWS Load Balancer Controller chart: `1.7.1` (repo: `https://aws.github.io/eks-charts`)
- metrics-server chart: `3.12.1` (repo: `https://kubernetes-sigs.github.io/metrics-server/`)
- ExternalDNS chart: `1.13.1` (repo: `https://kubernetes-sigs.github.io/external-dns/`)
- External Secrets Operator chart: `0.10.4` (repo: `https://charts.external-secrets.io`)

## Jenkins parameters
- `CLUSTER_NAME`
- `AWS_REGION`
- `ACTION` (`apply|diff|uninstall`)
- `ROUTE53_HOSTED_ZONE_ID`
- `DOMAIN_FILTER` (e.g., `rdhcloudlab.com`)

## Required Jenkins AWS permissions
Minimum IAM actions for the Jenkins AWS identity:
- `eks:DescribeCluster`
- `sts:GetCallerIdentity`
- `iam:GetRole`
- `iam:CreateRole`
- `iam:UpdateAssumeRolePolicy`
- `iam:PutRolePolicy`
- `iam:DeleteRolePolicy`
- `iam:DeleteRole`
- `iam:ListOpenIDConnectProviders`
- `route53:ListHostedZones`
- `route53:ListHostedZonesByName`
- `route53:ListResourceRecordSets`
- `route53:ChangeResourceRecordSets`

If your cluster OIDC provider is not pre-created, you must also allow `iam:CreateOpenIDConnectProvider` and `iam:GetOpenIDConnectProvider` and pre-create it outside this repo.

## Run locally (step-by-step)
1) Export variables:
```bash
export CLUSTER_NAME="platform-dev"
export AWS_REGION="ap-south-1"
export ROUTE53_HOSTED_ZONE_ID="Z001903711JO3EW5QTC55"
export DOMAIN_FILTER="rdhcloudlab.com"
export EXTERNAL_SECRETS_PREFIX="platform/*"  # optional
```
Hint: confirm the cluster name with `aws eks list-clusters --region ap-south-1 --query "clusters[]" --output table`.

2) Update kubeconfig and verify cluster access:
```bash
./scripts/kubeconfig_update.sh
./scripts/preflight_checks.sh
```

3) Apply namespaces:
```bash
kubectl apply -f k8s/namespaces.yaml
```

4) Create IRSA roles and serviceaccounts:
```bash
./scripts/iam_irsa_create.sh apply
```

5) Install Helm charts (in order):
```bash
helm repo add eks https://aws.github.io/eks-charts
helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/
helm repo add external-dns https://kubernetes-sigs.github.io/external-dns/
helm repo add external-secrets https://charts.external-secrets.io
helm repo update

helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller \
  --namespace kube-system \
  --version 1.7.1 \
  --values helm/alb-controller/values.yaml \
  --set clusterName="$CLUSTER_NAME" \
  --set region="$AWS_REGION" \
  --set serviceAccount.create=false \
  --set serviceAccount.name=aws-load-balancer-controller

helm upgrade --install metrics-server metrics-server/metrics-server \
  --namespace kube-system \
  --version 3.12.1 \
  --values helm/metrics-server/values.yaml

helm upgrade --install external-dns external-dns/external-dns \
  --namespace kube-system \
  --version 1.13.1 \
  --values helm/external-dns/values.yaml \
  --set txtOwnerId="$CLUSTER_NAME" \
  --set domainFilters[0]="$DOMAIN_FILTER" \
  --set zoneIdFilters[0]="$ROUTE53_HOSTED_ZONE_ID"

helm upgrade --install external-secrets external-secrets/external-secrets \
  --namespace platform \
  --version 0.10.4 \
  --values helm/external-secrets/values.yaml
```

## Run via Jenkins (step-by-step)
1) Create a Pipeline job pointing at this repo.
2) Set the required parameters.
3) Run with `ACTION=apply`.
4) Use `ACTION=diff` for a dry-run preview, or `ACTION=uninstall` to remove releases.

## Validation commands (copy-paste)
Cluster access + releases:
```bash
kubectl cluster-info
kubectl get nodes -o wide
helm list -n kube-system
helm list -n platform
```

AWS Load Balancer Controller:
```bash
kubectl -n kube-system rollout status deployment/aws-load-balancer-controller --timeout=5m
kubectl -n kube-system get endpoints aws-load-balancer-webhook-service
kubectl -n kube-system logs deployment/aws-load-balancer-controller --tail=50
```

metrics-server:
```bash
kubectl -n kube-system rollout status deployment/metrics-server --timeout=5m
kubectl top nodes
kubectl top pods -n kube-system
```

ExternalDNS:
```bash
kubectl -n kube-system rollout status deployment/external-dns --timeout=5m
kubectl -n kube-system logs deployment/external-dns --tail=100
aws route53 list-resource-record-sets --hosted-zone-id "$ROUTE53_HOSTED_ZONE_ID" --max-items 20
```

External Secrets Operator:
```bash
kubectl -n platform rollout status deployment/external-secrets --timeout=5m
kubectl -n platform get externalsecret
kubectl -n platform get secret
```

## Example manifests
Ingress + Service example (ALB):
1) Edit the host in `k8s/examples/ingress-sample.yaml`.
2) Apply and verify:
```bash
kubectl apply -f k8s/examples/ingress-sample.yaml
kubectl -n platform get ingress
```

External Secrets example:
1) Create a Secrets Manager secret at `/platform/sample` with `username` and `password` keys (or update the example).
2) Update the region in `k8s/examples/external-secret-sample.yaml`.
3) Apply and verify:
```bash
kubectl apply -f k8s/examples/external-secret-sample.yaml
kubectl -n platform get externalsecret example-secret
kubectl -n platform describe externalsecret example-secret
kubectl -n platform get secret example-secret -o yaml
```

## Troubleshooting
- `kubectl -n kube-system describe deployment/aws-load-balancer-controller`
- `kubectl -n kube-system describe deployment/external-dns`
- `kubectl -n platform describe deployment/external-secrets`
- `kubectl get events -A --sort-by=.lastTimestamp | tail -n 50`
- `helm status aws-load-balancer-controller -n kube-system`
- `helm history external-secrets -n platform`

## Clean uninstall
Jenkins:
- Run with `ACTION=uninstall`.

Local:
```bash
helm uninstall external-secrets --namespace platform || true
helm uninstall external-dns --namespace kube-system || true
helm uninstall metrics-server --namespace kube-system || true
helm uninstall aws-load-balancer-controller --namespace kube-system || true
```

Optional IRSA cleanup (local):
```bash
./scripts/iam_irsa_create.sh delete
```

Optional AWS tag-based cleanup (post-uninstall):
```bash
aws resourcegroupstaggingapi get-resources \
  --tag-filters Key=elbv2.k8s.aws/cluster,Values="$CLUSTER_NAME" \
  --query 'ResourceTagMappingList[].ResourceARN' \
  --output text
```
Use the returned ARNs to delete any leftover ELBv2/EC2 resources with service-specific delete commands.

Notes:
- External Secrets Operator CRDs remain after uninstall. Remove them only if you are sure:
```bash
kubectl delete crd externalsecrets.external-secrets.io secretstores.external-secrets.io clustersecretstores.external-secrets.io
```
- If your Secrets Manager secrets are encrypted with a customer-managed KMS key, add `kms:Decrypt` to the External Secrets IAM policy.

## Local cleanup (optional)
Helm repos added in this guide:
```bash
helm repo remove eks metrics-server external-dns external-secrets || true
```

Kubeconfig entries created by `aws eks update-kubeconfig`:
```bash
CLUSTER_ARN="$(aws eks describe-cluster --name "$CLUSTER_NAME" --region "$AWS_REGION" --query 'cluster.arn' --output text)"
kubectl config delete-context "$CLUSTER_ARN" || true
kubectl config delete-cluster "$CLUSTER_ARN" || true
kubectl config delete-user "$CLUSTER_ARN" || true
```
