#!/usr/bin/env bash
set -euo pipefail

: "${CLUSTER_NAME:?CLUSTER_NAME is required}"
: "${AWS_REGION:?AWS_REGION is required}"

aws eks update-kubeconfig --name "$CLUSTER_NAME" --region "$AWS_REGION"
