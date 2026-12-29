# Decisions

| # | Decision | Why | Trade-off |
|---|---|---|---|
| 1 | `eksctl` to build EKS | One command builds the VPC, roles and cluster through CloudFormation. Easy to read and to delete | Terraform is the next step for shared, reviewed infrastructure |
| 2 | Managed node group | AWS handles node images and joining the cluster | Less control than self-managed nodes |
| 3 | 2 x `t3.small` | A `t3.small` holds about 11 pods. System pods use many of them | Small and cheap, not for real traffic |
| 4 | Kustomize base and overlay | Same app for Minikube (base) and EKS (overlay with LoadBalancer and HPA). No copy-paste | One more tool to learn |
| 5 | ClusterIP and port-forward for tests | No public address while testing | Port-forward is for tests only |
| 6 | LoadBalancer Service for the demo | Quickest way to a public address | Classic ELB. An Ingress with the AWS Load Balancer Controller is better |
| 7 | HPA with CPU 70%, 2 to 10 pods | Needs CPU `requests` in the Deployment and metrics-server | Not load-tested yet |
| 8 | Argo CD with `--server-side` | The CRDs are too big for client-side apply | Needs `--force-conflicts` on a re-run |
| 9 | Delete `argocd-initial-admin-secret` after the first login | The first password should not stay in the cluster | Reset needed if the changed password is lost |
| 10 | `--disable-nodegroup-eviction` only at teardown | A normal delete timed out while draining | Never use it on a cluster that serves users |
| 11 | Delete everything the same day | NAT gateway, nodes, control plane and load balancer cost money by the hour | No long-running demo |
