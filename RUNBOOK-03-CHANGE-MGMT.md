# Runbook 03 - Change Management and Git Workflow

## Purpose
Safely modify chart versions, Helm values, or IAM policies and push changes back to git.

## Common change types
- Update chart versions in `Jenkinsfile` and `README.md`.
- Adjust Helm values in `helm/*/values.yaml`.
- Update IAM policies in `scripts/iam_irsa_create.sh`.
- Update docs or examples in `README.md` and `k8s/examples/*`.

## Step-by-step change workflow with checkpoints

### Stage 1 - Prepare a change
1) Create a branch:
```bash
git checkout -b feature/update-addons
```
2) Make edits in the relevant files.

Checkpoint (CLI):
```bash
git status -sb
```

### Stage 2 - Validate with Jenkins (diff)
1) In Jenkins UI, run the job with `ACTION=diff` using your branch if you have multibranch pipelines.
2) If using a single pipeline job, temporarily point it at your branch.

Checkpoint (UI): All stages complete and show the expected Helm templates.

Checkpoint (CLI on agent):
```bash
helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller \
  --namespace kube-system \
  --version 1.7.1 \
  --values helm/alb-controller/values.yaml \
  --set clusterName="$CLUSTER_NAME" \
  --set region="$AWS_REGION" \
  --set serviceAccount.create=false \
  --set serviceAccount.name=aws-load-balancer-controller \
  --dry-run --debug
```

### Stage 3 - Validate with Jenkins (apply) in a non-production cluster
1) Run Jenkins with `ACTION=apply` against a staging cluster.
2) Verify add-on health in the UI and CLI.

Checkpoint (CLI on agent):
```bash
kubectl -n kube-system get deployment aws-load-balancer-controller
kubectl -n kube-system get deployment metrics-server
kubectl -n kube-system get deployment external-dns
kubectl -n platform get deployment external-secrets
```

### Stage 4 - Stage, commit, and push
1) Stage changes:
```bash
git add Jenkinsfile README.md helm/ scripts/ k8s/ RUNBOOK-01-BOOTSTRAP.md RUNBOOK-02-OPERATIONS.md RUNBOOK-03-CHANGE-MGMT.md
```
2) Commit:
```bash
git commit -m "Update EKS add-on automation"
```
3) Push:
```bash
git push origin feature/update-addons
```

Checkpoint (CLI):
```bash
git status -sb
```

## Risks and best practices
- Always test changes with `ACTION=diff` and a staging cluster before production.
- Keep chart versions pinned and recorded in `README.md`.
- Avoid widening IAM policies without review.
- Do not store secrets in git; use external secret stores and IRSA.
