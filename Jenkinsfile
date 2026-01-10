pipeline {
  agent any

  options {
    timestamps()
  }

  parameters {
    string(name: 'CLUSTER_NAME', defaultValue: '', description: 'EKS cluster name')
    string(name: 'AWS_REGION', defaultValue: 'ap-south-1', description: 'AWS region')
    choice(name: 'ACTION', choices: ['apply', 'diff', 'uninstall'], description: 'Pipeline action')
    string(name: 'ROUTE53_HOSTED_ZONE_ID', defaultValue: 'Z001903711JO3EW5QTC55', description: 'Route53 hosted zone ID for ExternalDNS')
    string(name: 'DOMAIN_FILTER', defaultValue: 'rdhcloudlab.com', description: 'Domain filter (e.g., rdhcloudlab.com)')
  }

  environment {
    ALB_CHART_VERSION = '1.7.1'
    METRICS_SERVER_CHART_VERSION = '3.12.1'
    EXTERNAL_DNS_CHART_VERSION = '1.13.1'
    EXTERNAL_SECRETS_CHART_VERSION = '0.10.4'
  }

  stages {
    stage('Validate Params') {
      steps {
        sh '''#!/usr/bin/env bash
set -euo pipefail

if [[ -z "$CLUSTER_NAME" ]]; then
  echo "CLUSTER_NAME is required"
  exit 1
fi

if [[ -z "$AWS_REGION" ]]; then
  echo "AWS_REGION is required"
  exit 1
fi

if [[ "$ACTION" != "apply" && "$ACTION" != "diff" && "$ACTION" != "uninstall" ]]; then
  echo "ACTION must be apply, diff, or uninstall"
  exit 1
fi

if [[ "$ACTION" != "uninstall" ]]; then
  if [[ -z "$ROUTE53_HOSTED_ZONE_ID" ]]; then
    echo "ROUTE53_HOSTED_ZONE_ID is required for ExternalDNS"
    exit 1
  fi
  if [[ -z "$DOMAIN_FILTER" ]]; then
    echo "DOMAIN_FILTER is required for ExternalDNS"
    exit 1
  fi
fi
'''
      }
    }

    stage('Update Kubeconfig') {
      steps {
        sh 'scripts/kubeconfig_update.sh'
      }
    }

    stage('Preflight Checks') {
      steps {
        sh 'scripts/preflight_checks.sh'
      }
    }

    stage('Namespaces') {
      when {
        expression { return params.ACTION != 'uninstall' }
      }
      steps {
        sh '''#!/usr/bin/env bash
set -euo pipefail

if [[ "$ACTION" == "diff" ]]; then
  kubectl apply --dry-run=server -f k8s/namespaces.yaml
else
  kubectl apply -f k8s/namespaces.yaml
fi
'''
      }
    }

    stage('Create IRSA') {
      when {
        expression { return params.ACTION == 'apply' }
      }
      steps {
        sh 'scripts/iam_irsa_create.sh apply'
      }
    }

    stage('Helm Repos') {
      when {
        expression { return params.ACTION != 'uninstall' }
      }
      steps {
        sh '''#!/usr/bin/env bash
set -euo pipefail

helm repo add eks https://aws.github.io/eks-charts
helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/
helm repo add external-dns https://kubernetes-sigs.github.io/external-dns/
helm repo add external-secrets https://charts.external-secrets.io
helm repo update
'''
      }
    }

    stage('Apply Addons') {
      when {
        expression { return params.ACTION == 'apply' }
      }
      steps {
        sh '''#!/usr/bin/env bash
set -euo pipefail

helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller \
  --namespace kube-system \
  --version "$ALB_CHART_VERSION" \
  --values helm/alb-controller/values.yaml \
  --set clusterName="$CLUSTER_NAME" \
  --set region="$AWS_REGION" \
  --set serviceAccount.create=false \
  --set serviceAccount.name=aws-load-balancer-controller

kubectl -n kube-system rollout status deployment/aws-load-balancer-controller --timeout=5m
kubectl -n kube-system logs deployment/aws-load-balancer-controller --tail=50

helm upgrade --install metrics-server metrics-server/metrics-server \
  --namespace kube-system \
  --version "$METRICS_SERVER_CHART_VERSION" \
  --values helm/metrics-server/values.yaml

kubectl -n kube-system rollout status deployment/metrics-server --timeout=5m
kubectl top nodes || echo "metrics-server not ready yet"

helm upgrade --install external-dns external-dns/external-dns \
  --namespace kube-system \
  --version "$EXTERNAL_DNS_CHART_VERSION" \
  --values helm/external-dns/values.yaml \
  --set txtOwnerId="$CLUSTER_NAME" \
  --set domainFilters[0]="$DOMAIN_FILTER" \
  --set zoneIdFilters[0]="$ROUTE53_HOSTED_ZONE_ID"

kubectl -n kube-system rollout status deployment/external-dns --timeout=5m
kubectl -n kube-system logs deployment/external-dns --tail=50
aws route53 list-resource-record-sets --hosted-zone-id "$ROUTE53_HOSTED_ZONE_ID" --max-items 10

helm upgrade --install external-secrets external-secrets/external-secrets \
  --namespace platform \
  --version "$EXTERNAL_SECRETS_CHART_VERSION" \
  --values helm/external-secrets/values.yaml

kubectl -n platform rollout status deployment/external-secrets --timeout=5m
if kubectl -n platform get externalsecret example-secret >/dev/null 2>&1; then
  kubectl -n platform describe externalsecret example-secret
  if kubectl -n platform get secret example-secret >/dev/null 2>&1; then
    echo "ExternalSecret example-secret synced successfully."
  else
    echo "ExternalSecret example-secret not synced yet."
  fi
else
  echo "ExternalSecret example-secret not found. Apply k8s/examples/external-secret-sample.yaml to validate sync."
fi
'''
      }
    }

    stage('Diff Addons') {
      when {
        expression { return params.ACTION == 'diff' }
      }
      steps {
        sh '''#!/usr/bin/env bash
set -euo pipefail

helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller \
  --namespace kube-system \
  --version "$ALB_CHART_VERSION" \
  --values helm/alb-controller/values.yaml \
  --set clusterName="$CLUSTER_NAME" \
  --set region="$AWS_REGION" \
  --set serviceAccount.create=false \
  --set serviceAccount.name=aws-load-balancer-controller \
  --dry-run --debug

helm upgrade --install metrics-server metrics-server/metrics-server \
  --namespace kube-system \
  --version "$METRICS_SERVER_CHART_VERSION" \
  --values helm/metrics-server/values.yaml \
  --dry-run --debug

helm upgrade --install external-dns external-dns/external-dns \
  --namespace kube-system \
  --version "$EXTERNAL_DNS_CHART_VERSION" \
  --values helm/external-dns/values.yaml \
  --set txtOwnerId="$CLUSTER_NAME" \
  --set domainFilters[0]="$DOMAIN_FILTER" \
  --set zoneIdFilters[0]="$ROUTE53_HOSTED_ZONE_ID" \
  --dry-run --debug

helm upgrade --install external-secrets external-secrets/external-secrets \
  --namespace platform \
  --version "$EXTERNAL_SECRETS_CHART_VERSION" \
  --values helm/external-secrets/values.yaml \
  --dry-run --debug
'''
      }
    }

    stage('Uninstall Addons') {
      when {
        expression { return params.ACTION == 'uninstall' }
      }
      steps {
        sh '''#!/usr/bin/env bash
set -euo pipefail

helm uninstall external-secrets --namespace platform || true
helm uninstall external-dns --namespace kube-system || true
helm uninstall metrics-server --namespace kube-system || true
helm uninstall aws-load-balancer-controller --namespace kube-system || true
'''
      }
    }
  }
}
