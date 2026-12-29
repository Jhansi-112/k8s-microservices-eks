# Architecture

## Cluster

| Item | Value |
|---|---|
| Cluster | `devops-eks`, Kubernetes 1.36 |
| Built with | `eksctl` through CloudFormation: stacks `eksctl-devops-eks-cluster` (26 resources) and `eksctl-devops-eks-nodegroup-devops-eks-nodegroup` |
| Node group | `devops-eks-nodegroup`, managed, `t3.small`, On-Demand, min 1, max 2 (3 in Phase B), desired 2 |
| Node image | Amazon Linux 2023, release 1.36.5-20261119 |
| Pods per node | about 11 on a `t3.small` (network interface limit), so I used 2 nodes |

## Network (built by eksctl)

| Part | Detail |
|---|---|
| VPC | 192.168.0.0/16 |
| Zone A | public 192.168.0.0/19, private 192.168.64.0/19 |
| Zone B | public 192.168.32.0/19, private 192.168.96.0/19 |
| Gateways | 1 internet gateway, 1 NAT gateway |
| Route tables | 1 public (2 subnets), 2 private |
| Security groups | control plane, cluster shared, EKS cluster |

The worker nodes run in the **public** subnets and have public IP addresses. This is the `eksctl` default. It is simple, but production should put nodes in the private subnets.

## IAM and access

| Who | How |
|---|---|
| CLI and `kubectl` | IAM user with an EKS access entry |
| AWS console | Its own access entry with `AmazonEKSAdminViewPolicy`. Without it the console showed "Data unavailable" |
| Cluster role | Service role for EKS |
| Node role | Node role for EC2 (created by `eksctl`) |

## Add-ons

| Add-on | Version | Job |
|---|---|---|
| CoreDNS | v1.14.7-eksbuild.35 | DNS for Services |
| VPC CNI | v1.22.4-eksbuild.14 | Pod networking |
| kube-proxy | v1.36.0-eksbuild.65 | Service routing on each node |
| Metrics Server | v0.9.1-eksbuild.2 | CPU and memory for HPA |

## Request flow

```mermaid
sequenceDiagram
    participant B as Browser
    participant L as Classic load balancer
    participant N as Node (kube-proxy)
    participant P as nginx pod
    B->>L: HTTP 80
    L->>N: node port
    N->>P: Service web picks a ready pod
    P-->>B: Welcome to nginx
```

A pod is only used after its readiness probe passes on `/`.

## Argo CD

| Item | Value |
|---|---|
| Version | v3.6.3 |
| Namespace | `argocd` |
| Pods | 7: application-controller, applicationset-controller, dex-server, notifications-controller, redis, repo-server, server |
| Services | 9, all ClusterIP |
| Install | `kubectl apply --server-side --force-conflicts` (the files are too large for a normal apply) |
| UI | Port-forward `8080:443` to `argocd-server` |
