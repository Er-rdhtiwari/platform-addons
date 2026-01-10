# Execution Artifact - platform-dev bootstrap (ap-south-1)

## Environment
```bash
export CLUSTER_NAME="platform-dev"
export AWS_REGION="ap-south-1"
export ROUTE53_HOSTED_ZONE_ID="Z001903711JO3EW5QTC55"
export DOMAIN_FILTER="rdhcloudlab.com"
```

## Transcript
```text
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ export CLUSTER_NAME="platform-dev"
export AWS_REGION="ap-south-1"
export ROUTE53_HOSTED_ZONE_ID="Z001903711JO3EW5QTC55"
export DOMAIN_FILTER="rdhcloudlab.com"
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ ./scripts/kubeconfig_update.sh
Updated context arn:aws:eks:ap-south-1:253484721204:cluster/platform-dev in /var/lib/jenkins/.kube/config
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ ./scripts/preflight_checks.sh
Kubernetes control plane is running at https://96C26FEFFAF6BEB18D3D9A6A68858B40.yl4.ap-south-1.eks.amazonaws.com
CoreDNS is running at https://96C26FEFFAF6BEB18D3D9A6A68858B40.yl4.ap-south-1.eks.amazonaws.com/api/v1/namespaces/kube-system/services/kube-dns:dns/proxy

To further debug and diagnose cluster problems, use 'kubectl cluster-info dump'.
NAME                                         STATUS   ROLES    AGE   VERSION                INTERNAL-IP   EXTERNAL-IP   OS-IMAGE         KERNEL-VERSION                  CONTAINER-RUNTIME
ip-10-10-48-31.ap-south-1.compute.internal   Ready    <none>   26m   v1.29.15-eks-ecaa3a6   10.10.48.31   <none>        Amazon Linux 2   5.10.245-245.983.amzn2.x86_64   containerd://1.7.29
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ kubectl apply -f k8s/namespaces.yaml
namespace/platform created
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ ./scripts/iam_irsa_create.sh apply
serviceaccount/aws-load-balancer-controller created
serviceaccount/external-dns created
serviceaccount/external-secrets created
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ helm repo add eks https://aws.github.io/eks-charts
"eks" has been added to your repositories
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/
"metrics-server" has been added to your repositories
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ helm repo add external-dns https://kubernetes-sigs.github.io/external-dns/
"external-dns" has been added to your repositories
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ helm repo add external-secrets https://charts.external-secrets.io
"external-secrets" has been added to your repositories
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ helm repo update
Hang tight while we grab the latest from your chart repositories...
...Successfully got an update from the "metrics-server" chart repository
...Successfully got an update from the "external-dns" chart repository
...Successfully got an update from the "eks" chart repository
...Successfully got an update from the "external-secrets" chart repository
Update Complete. Happy Helming!
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller \
  --namespace kube-system \
  --version 1.7.1 \
  --values helm/alb-controller/values.yaml \
  --set clusterName="$CLUSTER_NAME" \
  --set region="$AWS_REGION" \
  --set serviceAccount.create=false \
  --set serviceAccount.name=aws-load-balancer-controller
Release "aws-load-balancer-controller" does not exist. Installing it now.
NAME: aws-load-balancer-controller
LAST DEPLOYED: Sat Jan 10 11:42:05 2026
NAMESPACE: kube-system
STATUS: deployed
REVISION: 1
TEST SUITE: None
NOTES:
AWS Load Balancer controller installed!
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ helm upgrade --install metrics-server metrics-server/metrics-server   --namespace kube-system   --version 3.12.1   --values helm/metrics-server/values.yaml
Release "metrics-server" has been upgraded. Happy Helming!
NAME: metrics-server
LAST DEPLOYED: Sat Jan 10 11:45:47 2026
NAMESPACE: kube-system
STATUS: deployed
REVISION: 2
TEST SUITE: None
NOTES:
***********************************************************************
* Metrics Server                                                      *
***********************************************************************
  Chart version: 3.12.1
  App version:   0.7.1
  Image tag:     registry.k8s.io/metrics-server/metrics-server:v0.7.1
***********************************************************************
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ helm upgrade --install external-dns external-dns/external-dns \
  --namespace kube-system \
  --version 1.13.1 \
  --values helm/external-dns/values.yaml \
  --set txtOwnerId="$CLUSTER_NAME" \
  --set domainFilters[0]="$DOMAIN_FILTER" \
  --set zoneIdFilters[0]="$ROUTE53_HOSTED_ZONE_ID"
Release "external-dns" does not exist. Installing it now.
NAME: external-dns
LAST DEPLOYED: Sat Jan 10 11:47:05 2026
NAMESPACE: kube-system
STATUS: deployed
REVISION: 1
TEST SUITE: None
NOTES:
***********************************************************************
* External DNS                                                        *
***********************************************************************
  Chart version: 1.13.1
  App version:   0.13.6
  Image tag:     registry.k8s.io/external-dns/external-dns:v0.13.6
***********************************************************************
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ helm upgrade --install external-secrets external-secrets/external-secrets \
  --namespace platform \
  --version 0.10.4 \
  --values helm/external-secrets/values.yaml
Release "external-secrets" does not exist. Installing it now.
NAME: external-secrets
LAST DEPLOYED: Sat Jan 10 11:47:20 2026
NAMESPACE: platform
STATUS: deployed
REVISION: 1
TEST SUITE: None
NOTES:
external-secrets has been deployed successfully in namespace platform!

In order to begin using ExternalSecrets, you will need to set up a SecretStore
or ClusterSecretStore resource (for example, by creating a 'vault' SecretStore).

More information on the different types of SecretStores and how to configure them
can be found in our Github: https://github.com/external-secrets/external-secrets
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ kubectl cluster-info
Kubernetes control plane is running at https://96C26FEFFAF6BEB18D3D9A6A68858B40.yl4.ap-south-1.eks.amazonaws.com
CoreDNS is running at https://96C26FEFFAF6BEB18D3D9A6A68858B40.yl4.ap-south-1.eks.amazonaws.com/api/v1/namespaces/kube-system/services/kube-dns:dns/proxy

To further debug and diagnose cluster problems, use 'kubectl cluster-info dump'.
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ kubectl get nodes -o wide
NAME                                         STATUS   ROLES    AGE   VERSION                INTERNAL-IP   EXTERNAL-IP   OS-IMAGE         KERNEL-VERSION                  CONTAINER-RUNTIME
ip-10-10-48-31.ap-south-1.compute.internal   Ready    <none>   37m   v1.29.15-eks-ecaa3a6   10.10.48.31   <none>        Amazon Linux 2   5.10.245-245.983.amzn2.x86_64   containerd://1.7.29
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ helm list -n kube-system
NAME                        	NAMESPACE  	REVISION	UPDATED                                	STATUS  	CHART                             	APP VERSION
aws-load-balancer-controller	kube-system	1       	2026-01-10 11:42:05.426877335 +0000 UTC	deployed	aws-load-balancer-controller-1.7.1	v2.7.1
external-dns                	kube-system	1       	2026-01-10 11:47:05.700318253 +0000 UTC	deployed	external-dns-1.13.1               	0.13.6
metrics-server              	kube-system	2       	2026-01-10 11:45:47.942574535 +0000 UTC	deployed	metrics-server-3.12.1             	0.7.1
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ helm list -n platform
NAME            	NAMESPACE	REVISION	UPDATED                                	STATUS  	CHART                  	APP VERSION
external-secrets	platform 	1       	2026-01-10 11:47:20.157125367 +0000 UTC	deployed	external-secrets-0.10.4	v0.10.4
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ kubectl -n kube-system rollout status deployment/aws-load-balancer-controller --timeout=5m
deployment "aws-load-balancer-controller" successfully rolled out
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ kubectl -n kube-system get endpoints aws-load-balancer-webhook-service
NAME                                ENDPOINTS                            AGE
aws-load-balancer-webhook-service   10.10.52.241:9443,10.10.56.38:9443   8m34s
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ kubectl -n kube-system logs deployment/aws-load-balancer-controller --tail=50
Found 2 pods, using pod/aws-load-balancer-controller-76d9d7f6f9-8cl9q
{"level":"info","ts":"2026-01-10T11:42:13Z","msg":"version","GitVersion":"v2.7.1","GitCommit":"f689bbdf73d30f23b44acfef2c3b8e7280cd66ee","BuildDate":"2024-02-09T16:21:17+0000"}
{"level":"info","ts":"2026-01-10T11:42:13Z","logger":"controller-runtime.metrics","msg":"Metrics server is starting to listen","addr":":8080"}
{"level":"info","ts":"2026-01-10T11:42:13Z","logger":"setup","msg":"adding health check for controller"}
{"level":"info","ts":"2026-01-10T11:42:13Z","logger":"setup","msg":"adding readiness check for webhook"}
{"level":"info","ts":"2026-01-10T11:42:13Z","logger":"controller-runtime.webhook","msg":"Registering webhook","path":"/mutate-v1-pod"}
{"level":"info","ts":"2026-01-10T11:42:13Z","logger":"controller-runtime.webhook","msg":"Registering webhook","path":"/mutate-v1-service"}
{"level":"info","ts":"2026-01-10T11:42:13Z","logger":"controller-runtime.webhook","msg":"Registering webhook","path":"/validate-elbv2-k8s-aws-v1beta1-ingressclassparams"}
{"level":"info","ts":"2026-01-10T11:42:13Z","logger":"controller-runtime.webhook","msg":"Registering webhook","path":"/mutate-elbv2-k8s-aws-v1beta1-targetgroupbinding"}
{"level":"info","ts":"2026-01-10T11:42:13Z","logger":"controller-runtime.webhook","msg":"Registering webhook","path":"/validate-elbv2-k8s-aws-v1beta1-targetgroupbinding"}
{"level":"info","ts":"2026-01-10T11:42:13Z","logger":"controller-runtime.webhook","msg":"Registering webhook","path":"/validate-networking-v1-ingress"}
{"level":"info","ts":"2026-01-10T11:42:13Z","logger":"setup","msg":"starting podInfo repo"}
{"level":"info","ts":"2026-01-10T11:42:15Z","logger":"controller-runtime.webhook.webhooks","msg":"Starting webhook server"}
{"level":"info","ts":"2026-01-10T11:42:15Z","msg":"Starting server","path":"/metrics","kind":"metrics","addr":"[::]:8080"}
{"level":"info","ts":"2026-01-10T11:42:15Z","msg":"Starting server","kind":"health probe","addr":"[::]:61779"}
{"level":"info","ts":"2026-01-10T11:42:15Z","logger":"controller-runtime.certwatcher","msg":"Updated current TLS certificate"}
{"level":"info","ts":"2026-01-10T11:42:15Z","logger":"controller-runtime.webhook","msg":"Serving webhook server","host":"","port":9443}
{"level":"info","ts":"2026-01-10T11:42:15Z","logger":"controller-runtime.certwatcher","msg":"Starting certificate watcher"}
I0110 11:42:15.297572       1 leaderelection.go:248] attempting to acquire leader lease kube-system/aws-load-balancer-controller-leader...
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ kubectl -n kube-system rollout status deployment/metrics-server --timeout=5m
deployment "metrics-server" successfully rolled out
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ kubectl top nodes
NAME                                         CPU(cores)   CPU(%)   MEMORY(bytes)   MEMORY(%)
ip-10-10-48-31.ap-south-1.compute.internal   63m          0%       764Mi           2%
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ kubectl top pods -n kube-system
NAME                                            CPU(cores)   MEMORY(bytes)
aws-load-balancer-controller-76d9d7f6f9-8cl9q   2m           22Mi
aws-load-balancer-controller-76d9d7f6f9-fm97f   4m           26Mi
aws-node-n72p4                                  4m           56Mi
coredns-5d5f56f475-jbq6n                        2m           13Mi
coredns-5d5f56f475-zb7kg                        2m           13Mi
external-dns-d769986dd-bw6lq                    1m           20Mi
kube-proxy-kk2xb                                1m           12Mi
metrics-server-575c8f84c5-wmkwp                 4m           19Mi
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ kubectl -n kube-system rollout status deployment/external-dns --timeout=5m
deployment "external-dns" successfully rolled out
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ kubectl -n kube-system logs deployment/external-dns --tail=100
time="2026-01-10T11:47:10Z" level=info msg="config: {APIServerURL: KubeConfig: RequestTimeout:30s DefaultTargets:[] GlooNamespace:gloo-system SkipperRouteGroupVersion:zalando.org/v1 Sources:[service ingress] Namespace: AnnotationFilter: LabelFilter: IngressClassNames:[] FQDNTemplate: CombineFQDNAndAnnotation:false IgnoreHostnameAnnotation:false IgnoreIngressRulesSpec:false GatewayNamespace: GatewayLabelFilter: Compatibility: PublishInternal:false PublishHostIP:false AlwaysPublishNotReadyAddresses:false ConnectorSourceServer:localhost:8080 Provider:aws GoogleProject: GoogleBatchChangeSize:1000 GoogleBatchChangeInterval:1s GoogleZoneVisibility: DomainFilter:[rdhcloudlab.com] ExcludeDomains:[] RegexDomainFilter: RegexDomainExclusion: ZoneNameFilter:[] ZoneIDFilter:[] TargetNetFilter:[] ExcludeTargetNets:[] AlibabaCloudConfigFile:/etc/kubernetes/alibaba-cloud.json AlibabaCloudZoneType: AWSZoneType: AWSZoneTagFilter:[] AWSAssumeRole: AWSAssumeRoleExternalID: AWSBatchChangeSize:1000 AWSBatchChangeInterval:1s AWSEvaluateTargetHealth:true AWSAPIRetries:3 AWSPreferCNAME:false AWSZoneCacheDuration:0s AWSSDServiceCleanup:false AWSDynamoDBRegion: AWSDynamoDBTable:external-dns AzureConfigFile:/etc/kubernetes/azure.json AzureResourceGroup: AzureSubscriptionID: AzureUserAssignedIdentityClientID: BluecatDNSConfiguration: BluecatConfigFile:/etc/kubernetes/bluecat.json BluecatDNSView: BluecatGatewayHost: BluecatRootZone: BluecatDNSServerName: BluecatDNSDeployType:no-deploy BluecatSkipTLSVerify:false CloudflareProxied:false CloudflareDNSRecordsPerPage:100 CoreDNSPrefix:/skydns/ RcodezeroTXTEncrypt:false AkamaiServiceConsumerDomain: AkamaiClientToken: AkamaiClientSecret: AkamaiAccessToken: AkamaiEdgercPath: AkamaiEdgercSection: InfobloxGridHost: InfobloxWapiPort:443 InfobloxWapiUsername:admin InfobloxWapiPassword: InfobloxWapiVersion:2.3.1 InfobloxSSLVerify:true InfobloxView: InfobloxMaxResults:0 InfobloxFQDNRegEx: InfobloxNameRegEx: InfobloxCreatePTR:false InfobloxCacheDuration:0 DynCustomerName: DynUsername: DynPassword: DynMinTTLSeconds:0 OCIConfigFile:/etc/kubernetes/oci.yaml OCICompartmentOCID: OCIAuthInstancePrincipal:false InMemoryZones:[] OVHEndpoint:ovh-eu OVHApiRateLimit:20 PDNSServer:http://localhost:8081 PDNSAPIKey: PDNSSkipTLSVerify:false TLSCA: TLSClientCert: TLSClientCertKey: Policy:upsert-only Registry:txt TXTOwnerID:platform-dev TXTPrefix: TXTSuffix: TXTEncryptEnabled:false TXTEncryptAESKey: Interval:1m0s MinEventSyncInterval:5s Once:false DryRun:false UpdateEvents:false LogFormat:text MetricsAddress::7979 LogLevel:info TXTCacheInterval:0s TXTWildcardReplacement: ExoscaleEndpoint: ExoscaleAPIKey: ExoscaleAPISecret: ExoscaleAPIEnvironment:api ExoscaleAPIZone:ch-gva-2 CRDSourceAPIVersion:externaldns.k8s.io/v1alpha1 CRDSourceKind:DNSEndpoint ServiceTypeFilter:[] CFAPIEndpoint: CFUsername: CFPassword: ResolveServiceLoadBalancerHostname:false RFC2136Host: RFC2136Port:0 RFC2136Zone: RFC2136Insecure:false RFC2136GSSTSIG:false RFC2136KerberosRealm: RFC2136KerberosUsername: RFC2136KerberosPassword: RFC2136TSIGKeyName: RFC2136TSIGSecret: RFC2136TSIGSecretAlg: RFC2136TAXFR:false RFC2136MinTTL:0s RFC2136BatchChangeSize:50 NS1Endpoint: NS1IgnoreSSL:false NS1MinTTLSeconds:0 TransIPAccountName: TransIPPrivateKeyFile: DigitalOceanAPIPageSize:50 ManagedDNSRecordTypes:[A AAAA CNAME] GoDaddyAPIKey: GoDaddySecretKey: GoDaddyTTL:0 GoDaddyOTE:false OCPRouterName: IBMCloudProxied:false IBMCloudConfigFile:/etc/kubernetes/ibmcloud.json TencentCloudConfigFile:/etc/kubernetes/tencent-cloud.json TencentCloudZoneType: PiholeServer: PiholePassword: PiholeTLSInsecureSkipVerify:false PluralCluster: PluralProvider:}"
time="2026-01-10T11:47:10Z" level=info msg="Instantiating new Kubernetes client"
time="2026-01-10T11:47:10Z" level=info msg="Using inCluster-config based on serviceaccount-token"
time="2026-01-10T11:47:10Z" level=info msg="Created Kubernetes client https://172.20.0.1:443"
time="2026-01-10T11:47:11Z" level=info msg="Applying provider record filter for domains: [rdhcloudlab.com. .rdhcloudlab.com.]"
time="2026-01-10T11:47:11Z" level=info msg="All records are already up to date"
time="2026-01-10T11:48:11Z" level=info msg="Applying provider record filter for domains: [rdhcloudlab.com. .rdhcloudlab.com.]"
time="2026-01-10T11:48:11Z" level=info msg="All records are already up to date"
time="2026-01-10T11:49:11Z" level=info msg="Applying provider record filter for domains: [rdhcloudlab.com. .rdhcloudlab.com.]"
time="2026-01-10T11:49:11Z" level=info msg="All records are already up to date"
time="2026-01-10T11:50:12Z" level=info msg="Applying provider record filter for domains: [rdhcloudlab.com. .rdhcloudlab.com.]"
time="2026-01-10T11:50:12Z" level=info msg="All records are already up to date"
time="2026-01-10T11:51:12Z" level=info msg="Applying provider record filter for domains: [rdhcloudlab.com. .rdhcloudlab.com.]"
time="2026-01-10T11:51:12Z" level=info msg="All records are already up to date"
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ aws route53 list-resource-record-sets --hosted-zone-id "$ROUTE53_HOSTED_ZONE_ID" --max-items 20
{
    "ResourceRecordSets": [
        {
            "Name": "rdhcloudlab.com.",
            "Type": "NS",
            "TTL": 172800,
            "ResourceRecords": [
                {
                    "Value": "ns-574.awsdns-07.net."
                },
                {
                    "Value": "ns-1461.awsdns-54.org."
                },
                {
                    "Value": "ns-1786.awsdns-31.co.uk."
                },
                {
                    "Value": "ns-306.awsdns-38.com."
                }
            ]
        },
        {
            "Name": "rdhcloudlab.com.",
            "Type": "SOA",
            "TTL": 900,
            "ResourceRecords": [
                {
                    "Value": "ns-574.awsdns-07.net. awsdns-hostmaster.amazon.com. 1 7200 900 1209600 86400"
                }
            ]
        },
        {
            "Name": "jenkins.rdhcloudlab.com.",
            "Type": "A",
            "TTL": 60,
            "ResourceRecords": [
                {
                    "Value": "13.200.26.100"
                }
            ]
        }
    ]
}
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ kubectl -n platform rollout status deployment/external-secrets --timeout=5m
deployment "external-secrets" successfully rolled out
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ kubectl -n platform get externalsecret
No resources found in platform namespace.
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$ kubectl -n platform get secret
NAME                                     TYPE                 DATA   AGE
external-secrets-webhook                 Opaque               4      4m33s
sh.helm.release.v1.external-secrets.v1   helm.sh/release.v1   1      4m33s
jenkins@ip-172-31-35-61:/home/ubuntu/platform/platform-addons$
```
