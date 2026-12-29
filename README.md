# Kubernetes microservices on Amazon EKS

[![validate](https://github.com/Jhansi-112/k8s-microservices-eks/actions/workflows/validate.yml/badge.svg)](https://github.com/Jhansi-112/k8s-microservices-eks/actions/workflows/validate.yml)

An nginx service run on **Minikube** and on **Amazon EKS** (Kubernetes 1.36). The cluster is built with `eksctl`. The app is deployed with Kustomize, opened to the internet with a load balancer, and scaled with a node group and an HPA. Argo CD v3.6.3 is installed for GitOps. Every cluster was deleted the same day and checked for leftovers.

## What this repo shows

| Area | What I did |
|---|---|
| Cluster build | EKS with `eksctl`: VPC, 4 subnets, NAT gateway, IAM roles, managed node group |
| Workloads | Deployment, ReplicaSet, Service, readiness probe, requests and limits |
| Traffic | ClusterIP, port-forward, LoadBalancer (classic ELB) |
| Scaling | Node group 1 to 2 nodes, HPA 2 to 10 pods at 70% CPU, metrics-server |
| Reliability | Pod deleted on purpose: the ReplicaSet replaced it |
| GitOps | Argo CD installed. Application manifest ready in `argocd/` |
| Access | IAM user for the CLI, EKS access entry for the console |
| Quality | CI checks the manifests and shell scripts on every push |
| Operations | Runbook, cost notes, one-command teardown with a leftover check |

## Architecture

```mermaid
flowchart TB
    user["Browser"] -->|"HTTP 80"| elb["Classic load balancer"]
    subgraph aws["AWS region"]
        cp["EKS control plane (managed by AWS)"]
        subgraph vpc["VPC 192.168.0.0/16 (built by eksctl)"]
            igw["Internet gateway"]
            nat["NAT gateway"]
            subgraph za["Zone A"]
                pubA["Public subnet 192.168.0.0/19<br/>Node 1 (t3.small)"]
                privA["Private subnet 192.168.64.0/19"]
            end
            subgraph zb["Zone B"]
                pubB["Public subnet 192.168.32.0/19<br/>Node 2 (t3.small)"]
                privB["Private subnet 192.168.96.0/19"]
            end
        end
    end
    elb --> pubA
    elb --> pubB
    igw --- pubA
    igw --- pubB
    nat --- privA
    cp -.->|"API"| pubA
    cp -.->|"API"| pubB
```

Inside the cluster (namespace `dev`):

```mermaid
flowchart LR
    svc["Service web<br/>ClusterIP :80"] --> p1["Pod 1<br/>nginx:1.27"]
    svc --> p2["Pod 2<br/>nginx:1.27"]
    dep["Deployment web"] --> rs["ReplicaSet"]
    rs --> p1
    rs --> p2
    hpa["HPA<br/>2 to 10 pods, CPU 70%"] -.->|"scales"| dep
```

GitOps flow (Argo CD is installed. The Application is defined but not synced yet):

```mermaid
flowchart LR
    eng["Engineer"] -->|"git push"| repo["GitHub repo<br/>k8s/overlays/eks"]
    ci["GitHub Actions<br/>kubeconform, shell checks"] -.->|"checks"| repo
    repo -->|"watched by"| argo["Argo CD"]
    argo -->|"sync"| eks["EKS cluster"]
```

More detail is in [docs/architecture.md](docs/architecture.md).

## Repository layout

```
.
├── Makefile                    one command per task (make help)
├── eks/cluster.yaml            eksctl cluster config
├── k8s/
│   ├── base/                   namespace, Deployment, Service (ClusterIP)
│   └── overlays/eks/           LoadBalancer patch and HPA
├── argocd/application.yaml     Argo CD Application for k8s/overlays/eks
├── scripts/                    smoke test, teardown, leftover check
├── .github/workflows/          CI: manifest and script checks
└── docs/                       architecture, decisions, runbook, cost, security, lab journal
```

## Quick start

Needs: AWS CLI, `eksctl`, `kubectl`, an IAM user with EKS permissions. **Billing starts at `make cluster`.**

```bash
git clone https://github.com/Jhansi-112/k8s-microservices-eks.git
cd k8s-microservices-eks

make check          # tools and AWS identity
make plan           # dry run, no cost
make cluster        # about 13 minutes
make deploy         # namespace, Deployment, Service
make test           # in-cluster curl against the Service
make expose         # LoadBalancer and HPA
make status         # nodes, pods, services, HPA
make destroy        # always finish with this
make verify-clean   # checks that nothing is left in AWS
```

Run `make help` for all targets.

## Results

Measured in my own runs on 25 and 27 Nov 2026.

| Check | Result |
|---|---|
| Control plane creation | about 10 minutes |
| Node group creation (2 nodes) | about 3.5 minutes |
| Pods | 2 of 2 Ready, on 2 different nodes in 2 zones |
| Self-healing | Deleted pod replaced. New pod was Running 16 seconds later |
| Scale pods | `kubectl scale` 2 to 3 to 2, worked |
| Scale nodes | `eksctl scale nodegroup` 1 to 2 nodes (max 3), worked |
| HPA | Created (2 to 10 pods, 70% CPU). metrics-server read CPU at 1% |
| Public access | nginx page opened from the internet through the load balancer |
| Argo CD | v3.6.3, 7 of 7 pods Running, UI opened through port-forward |
| Teardown | Cluster delete about 10 to 12 minutes. `No clusters found` |

| | |
|---|---|
| ![Pods and Service](docs/evidence/c-11-namespace-and-deployment.jpg) | ![Self-healing](docs/evidence/c-14-self-healing-and-scaling.jpg) |
| Deployment, ReplicaSet, 2 pods, Service | Self-healing and scaling |
| ![nginx from the internet](docs/evidence/b-10-nginx-in-browser.jpg) | ![Argo CD](docs/evidence/c-22-argocd-ui.jpg) |
| nginx through the load balancer | Argo CD UI |

All screenshots are in [docs/evidence](docs/evidence). Account numbers, ARNs and IP addresses are hidden.

## Security

- CLI work uses an IAM user, not the root login. Keys live only in `~/.aws/credentials`.
- `.gitignore` blocks `*.pem`, `*.key`, `.env` and `.aws/`.
- A key was once shown on screen. I rotated it and deleted the old one.
- The Argo CD first admin password is never written anywhere. I changed it and deleted `argocd-initial-admin-secret`.
- The console login got its own EKS access entry with a view-only policy.

Details: [docs/security.md](docs/security.md).

## Cost control

The control plane, NAT gateway, nodes and load balancer are billed by the hour. `make destroy` deletes the Services first, then the cluster, then runs `make verify-clean`. Details: [docs/cost-and-cleanup.md](docs/cost-and-cleanup.md).

## Known limits

I list these on purpose. They are the next things to fix.

- Worker nodes are in the **public** subnets (the `eksctl` default). Production should use private subnets.
- The HPA was created and reads metrics, but I did not run a load test.
- `argocd/application.yaml` is ready but not synced yet.
- `eks/cluster.yaml` is the config form of the flags I used. Check it with `make plan` before the first real run.
- The load balancer is a classic ELB from a Service. An Ingress with the AWS Load Balancer Controller is not done.

## Roadmap

1. Rolling update and rollback, then blue-green
2. Sync the app through Argo CD from this repo
3. Rebuild the same cluster with Terraform, then modules
4. CI/CD pipeline that builds an image and updates the manifest
5. Private subnets for nodes, Ingress with the AWS Load Balancer Controller

## Docs

| File | What is in it |
|---|---|
| [docs/architecture.md](docs/architecture.md) | Network, IAM, add-ons, request flow |
| [docs/decisions.md](docs/decisions.md) | Why I chose each tool and setting |
| [docs/runbook.md](docs/runbook.md) | Problems I hit and how I fixed them |
| [docs/cost-and-cleanup.md](docs/cost-and-cleanup.md) | What costs money and the teardown check |
| [docs/security.md](docs/security.md) | Access, secrets, screenshots |
| [docs/phase-a-minikube.md](docs/phase-a-minikube.md) | Lab journal: Minikube, step by step |
| [docs/phase-b-eks.md](docs/phase-b-eks.md) | Lab journal: EKS and load balancer |
| [docs/phase-c-eks-argocd.md](docs/phase-c-eks-argocd.md) | Lab journal: resources and Argo CD |
| [docs/notes](docs/notes) | My raw daily notes, one file per Jira task |
