# Runbook 01 - Bootstrap and Initial Install

## Purpose
Set up the Jenkins job that uses this repository, validate prerequisites, and run the first install safely.

## What this repo does (and does not do)
- This repo manages EKS add-ons using a Jenkins pipeline defined in `Jenkinsfile`.
- Jenkins uses this repo to run the pipeline and deploy Helm charts and IRSA roles.
- This repo does not manage Jenkins server configuration (users, plugins, global settings). Use Jenkins administration or a separate Jenkins Configuration as Code setup for that.

## Prerequisites
- Jenkins Admin access.
- Jenkins agents (or controller) with `aws`, `kubectl`, and `helm` in PATH.
- AWS credentials available to the Jenkins agent process (instance profile, assumed role, or injected env vars).
- EKS cluster exists and has an OIDC provider configured.
- Route53 Hosted Zone ID and domain filter for ExternalDNS.
- Network access from Jenkins agents to EKS API and AWS APIs.

## Required permissions
See `README.md` for the IAM action list required by the Jenkins AWS identity.

## Key files and paths
- `Jenkinsfile` - pipeline definition.
- `scripts/kubeconfig_update.sh` - updates kubeconfig using `aws eks update-kubeconfig`.
- `scripts/preflight_checks.sh` - validates cluster access.
- `scripts/iam_irsa_create.sh` - creates IRSA roles and service accounts.
- `helm/` - Helm values for each add-on.
- `k8s/` - namespaces and example manifests.

## Usage model (UI vs server access)
- You must configure the pipeline job in the Jenkins UI (Pipeline from SCM).
- You do not need to manually clone the repo on the Jenkins server for normal runs; Jenkins will check it out automatically in the job workspace.
- You may SSH to the Jenkins server (or agent) to run CLI validations or debug issues. In that case, cloning the repo locally on the server is optional but helpful.

## Step-by-step (Jenkins Admin + CLI) with checkpoints

### Stage 1 - Jenkins Admin: Verify tools and plugins
1) In Jenkins UI, go to Manage Jenkins -> Plugin Manager and confirm:
   - Pipeline
   - Git
   - Credentials (if you use Jenkins credentials)
2) In Jenkins UI, go to Manage Jenkins -> Global Tool Configuration:
   - Ensure `kubectl`, `helm`, and `aws` are available on the agent PATH (this repo does not install them).

Checkpoint (UI): Jenkins shows the required plugins installed and tools available.

### Stage 2 - Jenkins Admin: Configure AWS credentials
Choose one method and document it internally:
- Preferred: attach an IAM role to the Jenkins agent (EC2 instance profile or Kubernetes IRSA for the agent pod).
- Alternate: set `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, and `AWS_SESSION_TOKEN` as agent environment variables.

Checkpoint (CLI on the agent):
```bash
aws sts get-caller-identity
```

### Stage 3 - Jenkins Admin: Create the pipeline job
1) Jenkins UI -> New Item -> Pipeline.
2) Configure "Pipeline script from SCM":
   - SCM: Git
   - Repository URL: your git repo URL
   - Credentials: if required for repo access
   - Branch: main or your target branch
   - Script Path: `Jenkinsfile`
3) Save the job.

Checkpoint (UI): Job configuration loads the Jenkinsfile from SCM without errors.

### Stage 4 - Jenkins Admin: Run a safe dry-run
1) Open the job -> Build with Parameters.
2) Set parameters:
   - `CLUSTER_NAME`
   - `AWS_REGION`
   - `ACTION=diff`
   - `ROUTE53_HOSTED_ZONE_ID`
   - `DOMAIN_FILTER`
3) Run the build.

Checkpoint (UI): All stages show green, and the console output shows `--dry-run --debug` for Helm.

### Stage 5 - CLI on Jenkins agent: Validate cluster access
If you have shell access to the agent:
```bash
export CLUSTER_NAME="my-eks-cluster"
export AWS_REGION="ap-south-1"
./scripts/kubeconfig_update.sh
./scripts/preflight_checks.sh
```

Checkpoint (CLI): `kubectl cluster-info` and `kubectl get nodes` succeed.

### Stage 6 - Jenkins Admin: First apply
1) Open the job -> Build with Parameters.
2) Set `ACTION=apply` with the same parameters.
3) Run the build.

Checkpoint (UI): All stages succeed in the specified order.

Checkpoint (CLI on the agent):
```bash
kubectl -n kube-system get deployment aws-load-balancer-controller
kubectl -n kube-system get deployment metrics-server
kubectl -n kube-system get deployment external-dns
kubectl -n platform get deployment external-secrets
```

## Risks to note
- Running `ACTION=apply` modifies AWS and cluster resources.
- ExternalDNS can modify Route53 records in the specified hosted zone.
- Uninstalling add-ons does not remove External Secrets CRDs by default.

## Best practices
- Always run `ACTION=diff` before `apply`.
- Use a dedicated IAM role for Jenkins with least privilege.
- Keep Helm chart versions pinned and documented.
- Do not store AWS credentials or secrets in git.
