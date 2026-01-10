#!/usr/bin/env bash
set -euo pipefail

ACTION="${1:-apply}"

if [[ "$ACTION" != "apply" && "$ACTION" != "delete" ]]; then
  echo "Usage: $0 [apply|delete]" >&2
  exit 1
fi

: "${CLUSTER_NAME:?CLUSTER_NAME is required}"
: "${AWS_REGION:?AWS_REGION is required}"

ROLE_ALB="eks-${CLUSTER_NAME}-alb-controller"
ROLE_DNS="eks-${CLUSTER_NAME}-external-dns"
ROLE_EXT="eks-${CLUSTER_NAME}-external-secrets"

SA_ALB="aws-load-balancer-controller"
SA_DNS="external-dns"
SA_EXT="external-secrets"

NS_ALB="kube-system"
NS_DNS="kube-system"
NS_EXT="platform"

EXTERNAL_SECRETS_PREFIX="${EXTERNAL_SECRETS_PREFIX:-platform/*}"

require_oidc_provider() {
  local account_id="$1"
  local oidc_issuer="$2"

  if [[ -z "$oidc_issuer" || "$oidc_issuer" == "None" ]]; then
    echo "OIDC issuer not found for cluster $CLUSTER_NAME in $AWS_REGION" >&2
    exit 1
  fi

  local oidc_host
  oidc_host="${oidc_issuer#https://}"

  local oidc_arn
  oidc_arn="arn:aws:iam::${account_id}:oidc-provider/${oidc_host}"

  if ! aws iam list-open-id-connect-providers --query "OpenIDConnectProviderList[].Arn" --output text \
    | tr '\t' '\n' | grep -q "^${oidc_arn}$"; then
    echo "OIDC provider ${oidc_arn} not found. Ensure it exists before continuing." >&2
    exit 1
  fi

  echo "$oidc_host"
}

build_trust_policy() {
  local oidc_host="$1"
  local account_id="$2"
  local namespace="$3"
  local sa_name="$4"

  cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::${account_id}:oidc-provider/${oidc_host}"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "${oidc_host}:sub": "system:serviceaccount:${namespace}:${sa_name}",
          "${oidc_host}:aud": "sts.amazonaws.com"
        }
      }
    }
  ]
}
EOF
}

create_or_update_role() {
  local role_name="$1"
  local policy_name="$2"
  local namespace="$3"
  local sa_name="$4"
  local trust_json="$5"
  local policy_json="$6"

  local trust_file policy_file
  trust_file="$(mktemp)"
  policy_file="$(mktemp)"

  printf '%s' "$trust_json" > "$trust_file"
  printf '%s' "$policy_json" > "$policy_file"

  if aws iam get-role --role-name "$role_name" >/dev/null 2>&1; then
    aws iam update-assume-role-policy --role-name "$role_name" --policy-document "file://${trust_file}"
  else
    aws iam create-role --role-name "$role_name" --assume-role-policy-document "file://${trust_file}" >/dev/null
  fi

  aws iam put-role-policy --role-name "$role_name" --policy-name "${policy_name}-policy" \
    --policy-document "file://${policy_file}"

  local role_arn
  role_arn="$(aws iam get-role --role-name "$role_name" --query 'Role.Arn' --output text)"

  kubectl -n "$namespace" apply -f - <<EOF
apiVersion: v1
kind: ServiceAccount
metadata:
  name: ${sa_name}
  namespace: ${namespace}
  annotations:
    eks.amazonaws.com/role-arn: ${role_arn}
EOF

  rm -f "$trust_file" "$policy_file"
}

delete_role() {
  local role_name="$1"
  local policy_name="$2"
  local namespace="$3"
  local sa_name="$4"

  kubectl -n "$namespace" delete serviceaccount "$sa_name" --ignore-not-found
  aws iam delete-role-policy --role-name "$role_name" --policy-name "${policy_name}-policy" >/dev/null 2>&1 || true
  aws iam delete-role --role-name "$role_name" >/dev/null 2>&1 || true
}

if [[ "$ACTION" == "delete" ]]; then
  delete_role "$ROLE_ALB" "alb-controller" "$NS_ALB" "$SA_ALB"
  delete_role "$ROLE_DNS" "external-dns" "$NS_DNS" "$SA_DNS"
  delete_role "$ROLE_EXT" "external-secrets" "$NS_EXT" "$SA_EXT"
  exit 0
fi

: "${ROUTE53_HOSTED_ZONE_ID:?ROUTE53_HOSTED_ZONE_ID is required for ExternalDNS policy}"

ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
OIDC_ISSUER="$(aws eks describe-cluster --name "$CLUSTER_NAME" --region "$AWS_REGION" \
  --query "cluster.identity.oidc.issuer" --output text)"
OIDC_HOST="$(require_oidc_provider "$ACCOUNT_ID" "$OIDC_ISSUER")"

ALB_POLICY_JSON="$(cat <<'EOF'
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "iam:CreateServiceLinkedRole"
      ],
      "Resource": "*",
      "Condition": {
        "StringEquals": {
          "iam:AWSServiceName": "elasticloadbalancing.amazonaws.com"
        }
      }
    },
    {
      "Effect": "Allow",
      "Action": [
        "ec2:DescribeAccountAttributes",
        "ec2:DescribeAddresses",
        "ec2:DescribeAvailabilityZones",
        "ec2:DescribeInternetGateways",
        "ec2:DescribeVpcs",
        "ec2:DescribeVpcPeeringConnections",
        "ec2:DescribeSubnets",
        "ec2:DescribeSecurityGroups",
        "ec2:DescribeInstances",
        "ec2:DescribeNetworkInterfaces",
        "ec2:DescribeTags",
        "ec2:GetCoipPoolUsage",
        "ec2:DescribeCoipPools",
        "elasticloadbalancing:DescribeLoadBalancers",
        "elasticloadbalancing:DescribeLoadBalancerAttributes",
        "elasticloadbalancing:DescribeListeners",
        "elasticloadbalancing:DescribeListenerCertificates",
        "elasticloadbalancing:DescribeSSLPolicies",
        "elasticloadbalancing:DescribeRules",
        "elasticloadbalancing:DescribeTargetGroups",
        "elasticloadbalancing:DescribeTargetGroupAttributes",
        "elasticloadbalancing:DescribeTargetHealth",
        "elasticloadbalancing:DescribeTags"
      ],
      "Resource": "*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "cognito-idp:DescribeUserPoolClient",
        "acm:ListCertificates",
        "acm:DescribeCertificate",
        "iam:ListServerCertificates",
        "iam:GetServerCertificate",
        "waf-regional:GetWebACL",
        "waf-regional:GetWebACLForResource",
        "waf-regional:AssociateWebACL",
        "waf-regional:DisassociateWebACL",
        "wafv2:GetWebACL",
        "wafv2:GetWebACLForResource",
        "wafv2:AssociateWebACL",
        "wafv2:DisassociateWebACL",
        "shield:GetSubscriptionState",
        "shield:DescribeProtection",
        "shield:CreateProtection",
        "shield:DeleteProtection"
      ],
      "Resource": "*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "ec2:AuthorizeSecurityGroupIngress",
        "ec2:RevokeSecurityGroupIngress"
      ],
      "Resource": "*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "ec2:CreateSecurityGroup"
      ],
      "Resource": "*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "ec2:CreateTags"
      ],
      "Resource": "arn:aws:ec2:*:*:security-group/*",
      "Condition": {
        "StringEquals": {
          "ec2:CreateAction": "CreateSecurityGroup"
        },
        "Null": {
          "aws:RequestTag/elbv2.k8s.aws/cluster": "false"
        }
      }
    },
    {
      "Effect": "Allow",
      "Action": [
        "ec2:CreateTags",
        "ec2:DeleteTags"
      ],
      "Resource": "arn:aws:ec2:*:*:security-group/*",
      "Condition": {
        "Null": {
          "aws:RequestTag/elbv2.k8s.aws/cluster": "true",
          "aws:ResourceTag/elbv2.k8s.aws/cluster": "false"
        }
      }
    },
    {
      "Effect": "Allow",
      "Action": [
        "ec2:AuthorizeSecurityGroupIngress",
        "ec2:RevokeSecurityGroupIngress",
        "ec2:DeleteSecurityGroup"
      ],
      "Resource": "*",
      "Condition": {
        "Null": {
          "aws:ResourceTag/elbv2.k8s.aws/cluster": "false"
        }
      }
    },
    {
      "Effect": "Allow",
      "Action": [
        "elasticloadbalancing:CreateLoadBalancer",
        "elasticloadbalancing:CreateTargetGroup"
      ],
      "Resource": "*",
      "Condition": {
        "Null": {
          "aws:RequestTag/elbv2.k8s.aws/cluster": "false"
        }
      }
    },
    {
      "Effect": "Allow",
      "Action": [
        "elasticloadbalancing:CreateListener",
        "elasticloadbalancing:DeleteListener",
        "elasticloadbalancing:CreateRule",
        "elasticloadbalancing:DeleteRule"
      ],
      "Resource": "*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "elasticloadbalancing:AddTags",
        "elasticloadbalancing:RemoveTags"
      ],
      "Resource": [
        "arn:aws:elasticloadbalancing:*:*:targetgroup/*/*",
        "arn:aws:elasticloadbalancing:*:*:loadbalancer/net/*/*",
        "arn:aws:elasticloadbalancing:*:*:loadbalancer/app/*/*"
      ],
      "Condition": {
        "Null": {
          "aws:RequestTag/elbv2.k8s.aws/cluster": "true",
          "aws:ResourceTag/elbv2.k8s.aws/cluster": "false"
        }
      }
    },
    {
      "Effect": "Allow",
      "Action": [
        "elasticloadbalancing:AddTags",
        "elasticloadbalancing:RemoveTags"
      ],
      "Resource": [
        "arn:aws:elasticloadbalancing:*:*:listener/net/*/*/*",
        "arn:aws:elasticloadbalancing:*:*:listener/app/*/*/*",
        "arn:aws:elasticloadbalancing:*:*:listener-rule/net/*/*/*",
        "arn:aws:elasticloadbalancing:*:*:listener-rule/app/*/*/*"
      ]
    },
    {
      "Effect": "Allow",
      "Action": [
        "elasticloadbalancing:ModifyLoadBalancerAttributes",
        "elasticloadbalancing:SetIpAddressType",
        "elasticloadbalancing:SetSecurityGroups",
        "elasticloadbalancing:SetSubnets",
        "elasticloadbalancing:DeleteLoadBalancer",
        "elasticloadbalancing:ModifyTargetGroup",
        "elasticloadbalancing:ModifyTargetGroupAttributes",
        "elasticloadbalancing:DeleteTargetGroup"
      ],
      "Resource": "*",
      "Condition": {
        "Null": {
          "aws:ResourceTag/elbv2.k8s.aws/cluster": "false"
        }
      }
    },
    {
      "Effect": "Allow",
      "Action": [
        "elasticloadbalancing:RegisterTargets",
        "elasticloadbalancing:DeregisterTargets"
      ],
      "Resource": "arn:aws:elasticloadbalancing:*:*:targetgroup/*/*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "elasticloadbalancing:SetWebAcl",
        "elasticloadbalancing:ModifyListener",
        "elasticloadbalancing:AddListenerCertificates",
        "elasticloadbalancing:RemoveListenerCertificates",
        "elasticloadbalancing:ModifyRule"
      ],
      "Resource": "*"
    }
  ]
}
EOF
)"

DNS_POLICY_JSON="$(cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "route53:ChangeResourceRecordSets"
      ],
      "Resource": [
        "arn:aws:route53:::hostedzone/${ROUTE53_HOSTED_ZONE_ID}"
      ]
    },
    {
      "Effect": "Allow",
      "Action": [
        "route53:ListHostedZones",
        "route53:ListHostedZonesByName",
        "route53:ListResourceRecordSets"
      ],
      "Resource": "*"
    }
  ]
}
EOF
)"

EXT_POLICY_JSON="$(cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "secretsmanager:GetSecretValue",
        "secretsmanager:DescribeSecret",
        "secretsmanager:GetResourcePolicy"
      ],
      "Resource": [
        "arn:aws:secretsmanager:${AWS_REGION}:${ACCOUNT_ID}:secret:${EXTERNAL_SECRETS_PREFIX}"
      ]
    },
    {
      "Effect": "Allow",
      "Action": [
        "secretsmanager:ListSecrets"
      ],
      "Resource": "*"
    }
  ]
}
EOF
)"

TRUST_ALB="$(build_trust_policy "$OIDC_HOST" "$ACCOUNT_ID" "$NS_ALB" "$SA_ALB")"
TRUST_DNS="$(build_trust_policy "$OIDC_HOST" "$ACCOUNT_ID" "$NS_DNS" "$SA_DNS")"
TRUST_EXT="$(build_trust_policy "$OIDC_HOST" "$ACCOUNT_ID" "$NS_EXT" "$SA_EXT")"

create_or_update_role "$ROLE_ALB" "alb-controller" "$NS_ALB" "$SA_ALB" "$TRUST_ALB" "$ALB_POLICY_JSON"
create_or_update_role "$ROLE_DNS" "external-dns" "$NS_DNS" "$SA_DNS" "$TRUST_DNS" "$DNS_POLICY_JSON"
create_or_update_role "$ROLE_EXT" "external-secrets" "$NS_EXT" "$SA_EXT" "$TRUST_EXT" "$EXT_POLICY_JSON"
