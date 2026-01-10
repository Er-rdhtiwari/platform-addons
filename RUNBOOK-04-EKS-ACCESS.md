# Runbook 04 - EKS API Access and DNS Troubleshooting

## Purpose
Restore `kubectl` access when the EKS API endpoint cannot be resolved or reached from a Jenkins agent or admin host.

## When to use
- `kubectl` fails with `no such host`, `dial tcp`, or `couldn't get current server API group list`.
- `aws eks list-clusters` works but `kubectl get nodes` fails.

## Prerequisites
- `aws`, `kubectl`, and `dig` (or `getent`) available on the host.
- AWS credentials valid for `eks:DescribeCluster`.
- Network access from the host to the EKS API endpoint.

## Required variables
```bash
export CLUSTER_NAME="platform-dev"
export AWS_REGION="ap-south-1"
```

## Optional: confirm cluster name (default)
```bash
aws eks list-clusters --region ap-south-1 --query "clusters[]" --output table
```
Expected output:
```
------------------
|  ListClusters  |
+----------------+
|  platform-dev  |
+----------------+
```

## Step-by-step triage with checkpoints

### Stage 1 - Confirm user context and kubeconfig
1) Use the same user that runs `kubectl`:
```bash
whoami
echo $HOME
echo $KUBECONFIG
kubectl config current-context
```
Checkpoint: `kubectl config current-context` returns the expected cluster context.

2) Compare kubeconfig endpoint vs actual cluster endpoint:
```bash
aws eks describe-cluster --name "$CLUSTER_NAME" --region "$AWS_REGION" --query 'cluster.endpoint' --output text
kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}'; echo
```
Checkpoint: endpoints match. If they do not, kubeconfig is stale.

### Stage 2 - Check endpoint access mode
```bash
aws eks describe-cluster --name "$CLUSTER_NAME" --region "$AWS_REGION" \
  --query "cluster.resourcesVpcConfig.{public:endpointPublicAccess,private:endpointPrivateAccess,publicCidrs:publicAccessCidrs}"
```
Checkpoint: if `public` is `false`, you must be inside the VPC (or VPN/DirectConnect) to reach the endpoint.

### Stage 3 - Validate DNS resolution
```bash
ENDPOINT_HOST="$(aws eks describe-cluster --name "$CLUSTER_NAME" --region "$AWS_REGION" --query 'cluster.endpoint' --output text | sed 's#https://##')"
dig +short "$ENDPOINT_HOST"
getent hosts "$ENDPOINT_HOST"
```
Checkpoint: at least one command returns an IP.

### Stage 4 - Validate network connectivity (if DNS resolves)
```bash
curl -vk "https://$ENDPOINT_HOST/" >/dev/null
```
Checkpoint: TLS connect succeeds (HTTP auth errors are acceptable).

## Common fixes

### Fix A - Stale kubeconfig
```bash
aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME"
kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}'; echo
```

### Fix B - Wrong user or HOME
Prefer a login shell for the Jenkins user:
```bash
sudo -iu jenkins
aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME"
```

### Fix C - DNS resolver issues on the host (Ubuntu/systemd-resolved)
```bash
sudo systemctl restart systemd-resolved
resolvectl flush-caches
dig +short "$ENDPOINT_HOST"
```
If DNS still fails, verify VPC settings:
- VPC `EnableDnsSupport` and `EnableDnsHostnames` are true.
- DHCP options use AmazonProvidedDNS.

### Fix D - Private-only endpoint access
- Run `kubectl` from an instance in the same VPC/subnet.
- Use a VPN/DirectConnect or a bastion host with VPC DNS access.
- If allowed, enable public endpoint access for the cluster.

## Validation
```bash
kubectl get nodes -o wide
kubectl cluster-info
```
Checkpoint: both commands return without DNS or connectivity errors.

## Notes
- `aws eks list-clusters` does not validate connectivity to the API endpoint.
- Endpoint hostnames change if the cluster is recreated.
