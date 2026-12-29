<p align="center"><img src="assets/banner.svg" alt="Running Microservices on Kubernetes and Amazon EKS" width="100%"></p>

# Running Microservices on Kubernetes and Amazon EKS

> Run a containerised web service on Minikube and on Amazon EKS. Expose it, scale it, install Argo CD for GitOps, then tear everything down and verify nothing is left.

<p>
<img src="https://img.shields.io/badge/Kubernetes-1.36-326CE5?logo=kubernetes&logoColor=white" alt="Kubernetes 1.36">
<img src="https://img.shields.io/badge/Amazon_EKS-managed-FF9900?logo=amazoneks&logoColor=white" alt="Amazon EKS">
<img src="https://img.shields.io/badge/eksctl-0.232.0-7B42BC" alt="eksctl">
<img src="https://img.shields.io/badge/Argo_CD-v3.6.3-EF7B4D?logo=argo&logoColor=white" alt="Argo CD">
<img src="https://img.shields.io/badge/Docker-Minikube-1B9AF0?logo=docker&logoColor=white" alt="Docker and Minikube">
</p>

## Table of contents

1. [Overview](#1-overview)
2. [Tech stack](#2-tech-stack)
3. [Architecture](#3-architecture)
4. [Prerequisites](#4-prerequisites)
5. [Repository structure](#5-repository-structure)
6. [Implementation](#6-implementation)
7. [Challenges and fixes](#7-challenges-and-fixes)
8. [Results](#8-results)
9. [Cleanup](#9-cleanup)
10. [Security and cost](#10-security-and-cost)
11. [Key learnings](#11-key-learnings)
12. [Next steps](#12-next-steps)

---

## 1. Overview

**Objective:** learn how a real Kubernetes cluster is built, used and removed. First on a free local cluster, then on Amazon EKS.

| | Phase A | Phase B | Phase C |
|---|---|---|---|
| Platform | Minikube (Docker driver) | Amazon EKS `devops-eks` | New Amazon EKS `devops-eks` |
| Date | Nov 2026 | 25 Nov 2026 | 27 Nov 2026 |
| Built | Namespace `dev`, Deployment `web`, Service `web` | Node group, LoadBalancer Service, node scaling, HPA | 2 nodes, `nginx-deployment`, `nginx-service`, Argo CD |
| Proof | 2 pods, self-healing | nginx page opened from the internet | 2 pods on 2 nodes, Argo CD UI |
| Jira | KUBE-1 | KUBE-12 | KUBE-23 |

**Outcome**

- A 2-zone EKS cluster built with `eksctl` through CloudFormation, with a managed node group.
- An nginx service reached three ways: port-forward, in-cluster DNS and a public load balancer.
- Self-healing, pod scaling, node scaling and an HPA tested.
- Argo CD v3.6.3 installed and its UI opened.
- Both EKS clusters deleted the same day and checked for leftovers.

---

## 2. Tech stack

| Tool | Detail | Use |
|---|---|---|
| WSL2 Ubuntu + VS Code | Windows laptop | Run every command |
| Docker + Minikube | Docker driver | Local cluster |
| kubectl | v1.37.2 | Talk to the cluster |
| AWS CLI | 2.37.10 | AWS login and checks |
| eksctl | 0.232.0 | Create and delete EKS |
| CloudFormation | made by eksctl | Network, roles, cluster |
| Amazon EKS + EC2 | K8s 1.36, t3.small, ap-south-1 | Cluster and nodes |
| Classic ELB | made by LoadBalancer Service | Public address |
| nginx | `nginx:1.27` | Sample app |
| Argo CD | v3.6.3 | GitOps |
| Git, GitHub, Jira | one commit and one ticket per step | Notes and tracking |

---

## 3. Architecture

<p align="center"><img src="assets/architecture.svg" alt="Architecture of devops-eks" width="100%"></p>

### Parts of the picture

| Part | What it is | Who manages it |
|---|---|---|
| My laptop | WSL2 Ubuntu with kubectl, eksctl, AWS CLI, Git | Me |
| CloudFormation | Builds the network, roles and cluster from eksctl's plan (2 stacks) | AWS, started by eksctl |
| VPC `192.168.0.0/16` | Private network for the cluster | eksctl creates it |
| Subnets | 4 in total: public and private in each zone | eksctl |
| Internet gateway | Gives the VPC internet access | eksctl |
| NAT gateway (1) | Lets private subnets reach the internet | eksctl |
| EKS control plane | API server, etcd, scheduler, controller manager | **AWS** |
| Managed node group | 2 t3.small EC2 nodes, 1 in `ap-south-1a`, 1 in `ap-south-1b`. Nodes sit in the public subnets with public IPs | Me (AWS patches the AMI on request) |
| Add-ons | vpc-cni, kube-proxy, coredns, metrics-server | EKS |
| Argo CD | 7 pods in namespace `argocd` | Me |

### Control plane and node jobs

| Control plane | Job |
|---|---|
| API server | Receives every request |
| etcd | Stores cluster data |
| Scheduler | Chooses a node for each pod |
| Controller manager | Keeps actual state equal to wanted state |

| On every node | Job |
|---|---|
| kubelet | Starts and watches the pods |
| kube-proxy | Writes the Service network rules |
| Container runtime | Runs the containers (containerd) |
| vpc-cni (`aws-node`) | Gives each pod a VPC IP |

### Project flow

<p align="center"><img src="assets/project-flow.svg" alt="Project flow" width="100%"></p>

| Stage | What happens | Tool |
|---|---|---|
| 1. Learn local | Run Kubernetes on my laptop first. It is free. | Docker, Minikube, kubectl |
| 2. AWS access | Use an IAM user, install eksctl, make an SSH key pair | AWS CLI, eksctl |
| 3. Cluster | Build the EKS control plane | eksctl, CloudFormation |
| 4. Nodes | Add worker nodes (EC2) in a managed node group | eksctl |
| 5. Deploy | Create namespace, Deployment, Service | kubectl |
| 6. Expose | LoadBalancer (Phase B) or port-forward (Phase C) | Service, kubectl |
| 7. GitOps | Install Argo CD and open its UI | kubectl, Argo CD |
| 8. Delete | Delete the cluster and check AWS for leftovers | eksctl, AWS console |

### How `kubectl apply` works

<p align="center"><img src="assets/apply-flow.svg" alt="kubectl apply flow" width="100%"></p>

1. `kubectl` sends the YAML to the **API server**.
2. The API server checks it and saves the wanted state in **etcd**.
3. The **Deployment controller** makes a **ReplicaSet**. The ReplicaSet makes the **pods**.
4. The **scheduler** picks a node for each pod.
5. The **kubelet** on that node starts the container.

### How a browser request reaches nginx (Phase B)

<p align="center"><img src="assets/traffic-flow.svg" alt="traffic flow" width="100%"></p>

Browser → classic load balancer → node (NodePort 32458) → kube-proxy rules → one of the nginx pods → page returned.

---

## 4. Prerequisites

| Need | Detail |
|---|---|
| Workstation | Windows with WSL2 Ubuntu and VS Code |
| AWS account | An **IAM user** with EKS, EC2, CloudFormation and IAM permissions. Do not use the root login for the CLI |
| Tools | Docker, Minikube, kubectl, AWS CLI v2, eksctl, Git |
| GitHub | Repository with a Personal Access Token for `git push` |
| Budget | EKS control plane, NAT gateway, nodes and load balancer are billed by the hour. Plan to delete the cluster the same day |

Check the tools before you start:

```bash
docker --version
minikube version
kubectl version --client
aws --version
eksctl version
git --version
aws sts get-caller-identity --query Arn --output text
```

`get-caller-identity` must show the IAM user, not root. Never paste access keys into a file, a screenshot or a chat. Enter them only with `aws configure`.

---

## 5. Repository structure

```
k8s-microservices-eks/
├── README.md                    this portfolio
├── deployment.yaml              Deployment web (2 x nginx:1.27, probe, limits)
├── service.yaml                 Service web (ClusterIP)
├── service-loadbalancer.yaml    Service web (LoadBalancer)
├── .gitignore                   blocks *.pem, *.key, .env, .aws/
├── assets/                      diagrams and screenshots
├── phase-b/                     step notes 01 to 10 (KUBE-13 to KUBE-22)
└── phase-c/                     step notes 01 to 09 (KUBE-24 to KUBE-32)
```

Open the repo in VS Code from the Ubuntu terminal and run every command in the VS Code terminal:

```bash
cd ~/projects/k8s-microservices-eks
git pull
code .
```

---

## 6. Implementation

Each step has a flow picture with the tools it uses, the commands, a command breakdown, the verification and a screenshot. The notes for each step are saved with one commit per file.

### Phase A · Kubernetes on Minikube

<p align="center"><img src="assets/flow-a-minikube.svg" alt="Phase A flow" width="100%"></p>

**Goal:** learn the basics on a free local cluster before paying for EKS.
**Tools:** Docker, kubectl, Minikube, nginx:1.27.

<details><summary><b>The two manifest files</b> (click to open)</summary>

`deployment.yaml` runs 2 nginx pods with resource limits and a readiness probe. `service.yaml` gives them one address.

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: dev
spec:
  replicas: 2
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      containers:
      - name: web
        image: nginx:1.27
        ports:
        - containerPort: 80
        resources:
          requests: {cpu: 100m, memory: 128Mi}
          limits: {cpu: 250m, memory: 256Mi}
        readinessProbe:
          httpGet: {path: /, port: 80}
---
apiVersion: v1
kind: Service
metadata:
  name: web
  namespace: dev
spec:
  type: ClusterIP
  selector:
    app: web
  ports:
  - port: 80
    targetPort: 80
```
Requests are used for scheduling. Limits cap use. The readiness probe keeps traffic away until the pod answers on `/`. In the repo these are two files.
</details>

#### A1 · Install the tools

<p align="center"><img src="assets/steps/A1.svg" alt="A1 flow: Install the tools" width="100%"></p>

**Objective:** Docker runs the Minikube cluster. kubectl and Minikube are the two tools I use every day.

**Commands**
```bash
sudo apt update && sudo apt install -y docker.io
sudo usermod -aG docker $USER && newgrp docker
sudo service docker start
docker --version
kubectl version --client
minikube version
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `apt install docker.io` | Installs Docker |
| `usermod -aG docker $USER` | Lets my user run docker without sudo |
| `service docker start` | Starts the Docker service in WSL2 |
| `--version / version --client` | Checks each tool is installed |

**Verification:** Docker, kubectl v1.37.2 and Minikube v1.39.0 print their versions.

<p align="center"><img src="assets/screenshots/a-01-tools-installed.jpg" alt="Tool versions in WSL2 (other folder names hidden)" width="92%"><br><sub><i>Figure: Tool versions in WSL2 (other folder names hidden)</i></sub></p>

<details>
<summary><b>Save notes to Git</b> (one file, one commit)</summary>

Put these lines in `.gitignore` so keys never reach GitHub: `*.pem`, `*.key`, `.env`, `.aws/`.

```bash
cd ~/projects/k8s-microservices-eks
code .gitignore        # add the 4 lines
git add .gitignore
git commit -m "Add gitignore to keep keys and secrets out of the repo"
git push
```

</details>

#### A2 · Start the cluster

<p align="center"><img src="assets/steps/A2.svg" alt="A2 flow: Start the cluster" width="100%"></p>

**Objective:** I need a cluster to learn on. Minikube makes a one-node cluster inside Docker.

**Commands**
```bash
minikube start --driver=docker
kubectl get node
kubectl get pods -n kube-system
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `minikube start` | Creates and starts the cluster |
| `--driver=docker` | Runs the node as a Docker container |
| `get node` | Lists the nodes and their state |
| `get pods -n kube-system` | Shows the control plane pods in the `kube-system` namespace |

**Verification:** One node `minikube` in Ready state, and the kube-system pods Running.

<p align="center"><img src="assets/screenshots/a-02-minikube-start.jpg" alt="Minikube started, node Ready" width="92%"><br><sub><i>Figure: Minikube started, node Ready</i></sub></p>

<sub>Notes: no file for this step. The result goes into the Phase A README (step A7).</sub>

#### A3 · Create the namespace

<p align="center"><img src="assets/steps/A3.svg" alt="A3 flow: Create the namespace" width="100%"></p>

**Objective:** A namespace keeps my app apart from the system pods.

**Commands**
```bash
kubectl create namespace dev
kubectl get ns
cat deployment.yaml
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `create namespace dev` | Makes the namespace `dev` |
| `get ns` | Lists all namespaces |
| `cat deployment.yaml` | Shows the file I will apply next |

**Verification:** `dev` is listed as Active.

<p align="center"><img src="assets/screenshots/a-03-namespace-and-manifests.jpg" alt="Namespace dev and deployment.yaml" width="92%"><br><sub><i>Figure: Namespace dev and deployment.yaml</i></sub></p>

<sub>Notes: no file for this step. The result goes into the Phase A README (step A7).</sub>

#### A4 · Apply the files and check the pods

<p align="center"><img src="assets/steps/A4.svg" alt="A4 flow: Apply the files and check the pods" width="100%"></p>

**Objective:** `apply` tells Kubernetes the state I want: 2 nginx pods and one Service.

**Commands**
```bash
kubectl apply -f deployment.yaml -f service.yaml
kubectl get pods -n dev
kubectl get svc,deploy -n dev
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `apply -f` | Creates or updates what is in the file |
| `-n dev` | Works in namespace `dev` |
| `get svc,deploy` | Lists Services and Deployments together |

**Verification:** 2 pods go from ContainerCreating to Running. Deployment 2/2. Service `web` has a ClusterIP.

<p align="center"><img src="assets/screenshots/a-04-apply-and-pods.jpg" alt="Apply and pods Running" width="92%"><br><sub><i>Figure: Apply and pods Running</i></sub></p>

<details>
<summary><b>Save notes to Git</b> (one file, one commit)</summary>

The two YAML files from this step, one commit each.

```bash
cd ~/projects/k8s-microservices-eks
code deployment.yaml        # paste the file from this step
git add deployment.yaml
git commit -m "Add deployment: 2 nginx replicas with resource limits and readiness probe"
code service.yaml        # paste the file from this step
git add service.yaml
git commit -m "Add ClusterIP service to expose the web pods inside the cluster"
git push
```

</details>

#### A5 · Test self-healing and scaling

<p align="center"><img src="assets/steps/A5.svg" alt="A5 flow: Test self-healing and scaling" width="100%"></p>

**Objective:** A Deployment should keep the wanted number of pods, and I should be able to change that number.

**Commands**
```bash
kubectl delete pod <pod-name> -n dev
kubectl get pods -n dev
kubectl scale deploy web --replicas=4 -n dev
kubectl get pods -n dev
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `delete pod` | Removes one pod on purpose |
| `scale --replicas=4` | Changes the wanted pod count to 4 |

**Verification:** A new pod appears in seconds, so the count stays 2. After scaling, 4 pods run.

<p align="center"><img src="assets/screenshots/a-05-self-healing-and-scaling.jpg" alt="Delete a pod, then scale to 4" width="92%"><br><sub><i>Figure: Delete a pod, then scale to 4</i></sub></p>

<sub>Notes: no file for this step. The result goes into the Phase A README (step A7).</sub>

#### A6 · Debug with describe and logs

<p align="center"><img src="assets/steps/A6.svg" alt="A6 flow: Debug with describe and logs" width="100%"></p>

**Objective:** These are the first two commands to use when something is wrong.

**Commands**
```bash
kubectl describe pod <pod-name> -n dev
kubectl logs <pod-name> -n dev
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `describe pod` | Shows details and the Events list |
| `logs` | Shows what the container printed |

**Verification:** Events show Scheduled, Pulled, Created, Started. Logs show the readiness probe calling `/` with status 200.

<p align="center"><img src="assets/screenshots/a-06-events-and-logs.jpg" alt="Events and logs" width="92%"><br><sub><i>Figure: Events and logs</i></sub></p>

<sub>Notes: no file for this step. The result goes into the Phase A README (step A7).</sub>

#### A7 · Test the app through the Service

<p align="center"><img src="assets/steps/A7.svg" alt="A7 flow: Test the app through the Service" width="100%"></p>

**Objective:** A ClusterIP Service has no public address. Port-forward opens a tunnel from my laptop.

**Commands**
```bash
kubectl port-forward svc/web 8080:80 -n dev &
curl -s localhost:8080 | head -n 5
kill %1
kubectl scale deploy web --replicas=2 -n dev
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `port-forward svc/web 8080:80` | Laptop port 8080 goes to Service port 80 |
| `&` | Runs it in the background |
| `curl -s localhost:8080` | Calls the app |
| `kill %1` | Stops the tunnel |

**Verification:** The page `Welcome to nginx!` comes back. Replicas are back to 2.

<p align="center"><img src="assets/screenshots/a-07-port-forward-test.jpg" alt="Port-forward and curl" width="92%"><br><sub><i>Figure: Port-forward and curl</i></sub></p>

**Problem in Phase A:** the cluster refused connections after I closed the terminal, because Docker and Minikube had stopped.

<p align="center"><img src="assets/screenshots/a-08-problem-minikube-stopped.jpg" alt="Docker and Minikube had stopped" width="92%"><br><sub><i>Figure: Docker and Minikube had stopped</i></sub></p>

**Fix:** `sudo service docker start`, then `minikube start --driver=docker`.

<details>
<summary><b>Save notes to Git</b> (one file, one commit)</summary>

Write the Phase A steps, results and fixes in `README.md`.

```bash
cd ~/projects/k8s-microservices-eks
code README.md        # write what you did and the result
git add README.md
git commit -m "Add README with Phase A Minikube steps, results and fixes"
git push
```

</details>


### Phase B · Amazon EKS with a load balancer

<p align="center"><img src="assets/flow-b-eks.svg" alt="Phase B flow" width="100%"></p>

**Goal:** build a real EKS cluster with `eksctl`, open the app from the internet, scale it, then delete it.
**Cluster:** `devops-eks` · **Kubernetes:** 1.36 · **Region:** ap-south-1 · **Jira:** KUBE-12 (KUBE-13 to KUBE-22)

#### B1 · AWS access (KUBE-13)

<p align="center"><img src="assets/steps/B1.svg" alt="B1 flow: AWS access" width="100%"></p>

**Objective:** eksctl and kubectl need a safe AWS login. I use an IAM user, not the root login.

**Commands**
```bash
aws configure
aws sts get-caller-identity
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `aws configure` | Asks for the access key, secret key, region (`ap-south-1`) and output (`json`). I type them at the prompt and never paste them anywhere |
| `sts get-caller-identity` | Shows which AWS user I am |

**Verification:** The Arn ends with `user/eks-admin`.

<p align="center"><img src="assets/screenshots/b-01-iam-user.jpg" alt="IAM user eks-admin created (account number hidden)" width="92%"><br><sub><i>Figure: IAM user eks-admin created (account number hidden)</i></sub></p>

<details>
<summary><b>Save notes to Git</b> (one file, one commit)</summary>

```bash
cd ~/projects/k8s-microservices-eks
mkdir -p phase-b
code phase-b/01-aws-access.md        # write what you did and the result
git add phase-b/01-aws-access.md
git commit -m "Add Phase B step 1 notes: IAM user and AWS CLI setup"
git push
```

Never write keys or the account number in this file.

</details>

#### B2 · Install eksctl (KUBE-14)

<p align="center"><img src="assets/steps/B2.svg" alt="B2 flow: Install eksctl" width="100%"></p>

**Objective:** eksctl builds the whole cluster through CloudFormation.

**Commands**
```bash
cd ~
ARCH=amd64
PLATFORM=$(uname -s)_$ARCH
curl -sLO "https://github.com/eksctl-io/eksctl/releases/latest/download/eksctl_$PLATFORM.tar.gz"
curl -sL "https://github.com/eksctl-io/eksctl/releases/latest/download/eksctl_checksums.txt" | grep $PLATFORM | sha256sum --check
tar -xzf eksctl_$PLATFORM.tar.gz -C /tmp && rm eksctl_$PLATFORM.tar.gz
sudo install -m 0755 /tmp/eksctl /usr/local/bin && rm /tmp/eksctl
eksctl version
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `PLATFORM=$(uname -s)_$ARCH` | Builds the file name, for example `Linux_amd64` |
| `sha256sum --check` | Checks the download is not damaged |
| `tar -xzf` | Unpacks the program |
| `sudo install ... /usr/local/bin` | Puts it in my PATH |

**Verification:** `eksctl_Linux_amd64.tar.gz: OK` and eksctl 0.232.0.

<p align="center"><img src="assets/screenshots/b-02-eksctl-install.jpg" alt="eksctl installed" width="92%"><br><sub><i>Figure: eksctl installed</i></sub></p>

<details>
<summary><b>Save notes to Git</b> (one file, one commit)</summary>

```bash
cd ~/projects/k8s-microservices-eks
mkdir -p phase-b
code phase-b/02-install-eksctl.md        # write what you did and the result
git add phase-b/02-install-eksctl.md
git commit -m "Add Phase B step 2 notes: install eksctl and verify tools"
git push
```

</details>

#### B3 · Create the EC2 key pair (KUBE-15)

<p align="center"><img src="assets/steps/B3.svg" alt="B3 flow: Create the EC2 key pair" width="100%"></p>

**Objective:** The node group can use a key pair for SSH access.

**Commands**
```bash
aws ec2 describe-key-pairs --key-names mykeypair1 --region ap-south-1
mkdir -p ~/.ssh
aws ec2 create-key-pair --key-name mykeypair1 --region ap-south-1 --query 'KeyMaterial' --output text > ~/.ssh/mykeypair1.pem
chmod 400 ~/.ssh/mykeypair1.pem
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `describe-key-pairs` | Checks if the key already exists |
| `create-key-pair ... > ~/.ssh/mykeypair1.pem` | Creates it and saves the private key to a file |
| `chmod 400` | Only I can read the file |

**Verification:** The first check says `InvalidKeyPair.NotFound` (expected). Then the key pair is created. The `.pem` stays in `~/.ssh`, never in the project folder.

<p align="center"><img src="assets/screenshots/b-03-key-pair.jpg" alt="Key pair created (fingerprint hidden)" width="92%"><br><sub><i>Figure: Key pair created (fingerprint hidden)</i></sub></p>

<details>
<summary><b>Save notes to Git</b> (one file, one commit)</summary>

```bash
cd ~/projects/k8s-microservices-eks
mkdir -p phase-b
code phase-b/03-ec2-key-pair.md        # write what you did and the result
git add phase-b/03-ec2-key-pair.md
git commit -m "Add Phase B step 3 notes: EC2 key pair for node group SSH"
git push
```

Never commit the `.pem` file. `.gitignore` blocks it.

</details>

#### B4 · Create the EKS control plane (KUBE-16)

<p align="center"><img src="assets/steps/B4.svg" alt="B4 flow: Create the EKS control plane" width="100%"></p>

**Objective:** The control plane comes first. Billing starts here.

**Commands**
```bash
eksctl create cluster --name devops-eks --region ap-south-1 --zones ap-south-1a,ap-south-1b --version 1.36 --without-nodegroup
aws eks describe-cluster --name devops-eks --region ap-south-1 --query cluster.version --output text
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `--name devops-eks` | Cluster name |
| `--zones` | Two Availability Zones |
| `--version 1.36` | Kubernetes version. kubectl works within one minor version, and mine is 1.37 |
| `--without-nodegroup` | No worker nodes yet |

**Verification:** `EKS cluster "devops-eks" in "ap-south-1" region is ready`, then version 1.36 and Active in the console.

<p align="center"><img src="assets/screenshots/b-04-create-cluster-log.jpg" alt="eksctl: cluster is ready" width="92%"><br><sub><i>Figure: eksctl: cluster is ready</i></sub></p>

<p align="center"><img src="assets/screenshots/b-05-cluster-check.jpg" alt="Cluster check and version 1.36" width="92%"><br><sub><i>Figure: Cluster check and version 1.36</i></sub></p>

<p align="center"><img src="assets/screenshots/b-06-console-cluster-active.jpg" alt="Cluster Active in the AWS console" width="92%"><br><sub><i>Figure: Cluster Active in the AWS console</i></sub></p>

<details>
<summary><b>Save notes to Git</b> (one file, one commit)</summary>

```bash
cd ~/projects/k8s-microservices-eks
mkdir -p phase-b
code phase-b/04-create-eks-control-plane.md        # write what you did and the result
git add phase-b/04-create-eks-control-plane.md
git commit -m "Add Phase B step 4 notes: create EKS control plane with eksctl"
git push
```

</details>

#### B5 · Create the node group (KUBE-17)

<p align="center"><img src="assets/steps/B5.svg" alt="B5 flow: Create the node group" width="100%"></p>

**Objective:** Pods need worker nodes to run.

**Commands**
```bash
eksctl create nodegroup --cluster devops-eks --region ap-south-1 --name devops-eks-nodegroup --node-type t3.small --managed --nodes 1 --nodes-min 1 --nodes-max 2 --ssh-access --ssh-public-key mykeypair1 --asg-access
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `--node-type t3.small` | 2 vCPU, 2 GB memory |
| `--managed` | EKS managed node group |
| `--nodes 1 --nodes-min 1 --nodes-max 2` | Start with 1 node. Limits 1 to 2 |
| `--ssh-access --ssh-public-key` | SSH with my key pair |
| `--asg-access` | Lets an autoscaler change the group size |

**Verification:** Node group `devops-eks-nodegroup` is ACTIVE.

<p align="center"><img src="assets/screenshots/b-07-create-node-group.jpg" alt="Node group created" width="92%"><br><sub><i>Figure: Node group created</i></sub></p>

<details>
<summary><b>Save notes to Git</b> (one file, one commit)</summary>

```bash
cd ~/projects/k8s-microservices-eks
mkdir -p phase-b
code phase-b/05-add-node-group.md        # write what you did and the result
git add phase-b/05-add-node-group.md
git commit -m "Add Phase B step 5 notes: add managed node group with eksctl"
git push
```

</details>

#### B6 · Connect kubectl (KUBE-18)

<p align="center"><img src="assets/steps/B6.svg" alt="B6 flow: Connect kubectl" width="100%"></p>

**Objective:** kubectl must point at the new cluster.

**Commands**
```bash
eksctl get nodegroup --cluster devops-eks --region ap-south-1
kubectl get node -o wide
aws eks update-kubeconfig --region ap-south-1 --name devops-eks
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `get node -o wide` | Shows node IPs and OS |
| `update-kubeconfig` | Writes the cluster login into `~/.kube/config`. eksctl already did this, but it is useful on a new machine |

**Verification:** Node group ACTIVE, 1 node Ready.

<p align="center"><img src="assets/screenshots/b-08-nodes-and-kubeconfig.jpg" alt="Node group, node and kubeconfig (public IP hidden)" width="92%"><br><sub><i>Figure: Node group, node and kubeconfig (public IP hidden)</i></sub></p>

<details>
<summary><b>Save notes to Git</b> (one file, one commit)</summary>

Two notes files: the kubectl connection, and the AWS console review.

```bash
cd ~/projects/k8s-microservices-eks
mkdir -p phase-b
code phase-b/06-connect-kubectl.md        # write what you did and the result
git add phase-b/06-connect-kubectl.md
git commit -m "Add Phase B step 6 notes: connect kubectl to EKS"
code phase-b/07-console-review.md        # write what you did and the result
git add phase-b/07-console-review.md
git commit -m "Add Phase B step 7 notes: review EKS resources in the AWS console"
git push
```

</details>

#### B7 · Deploy with a LoadBalancer (KUBE-20)

<p align="center"><img src="assets/steps/B7.svg" alt="B7 flow: Deploy with a LoadBalancer" width="100%"></p>

**Objective:** I want to open the app from the internet.

**Commands**
```bash
kubectl create namespace dev
kubectl apply -f deployment.yaml -f service-loadbalancer.yaml
kubectl get pods -n dev -o wide
kubectl get svc -n dev
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `service-loadbalancer.yaml` | The same Service as Phase A, but `type: LoadBalancer` |
| `get pods -o wide` | Shows which node each pod is on |
| `get svc` | Shows the EXTERNAL-IP (the load balancer address) |

**Verification:** AWS makes a classic load balancer. The nginx page opens in a browser. In the console, both nodes are In-service behind it.

<p align="center"><img src="assets/screenshots/b-09-loadbalancer-deploy.jpg" alt="LoadBalancer Service created (address hidden)" width="92%"><br><sub><i>Figure: LoadBalancer Service created (address hidden)</i></sub></p>

<p align="center"><img src="assets/screenshots/b-10-nginx-in-browser.jpg" alt="nginx opened from the internet (address hidden)" width="92%"><br><sub><i>Figure: nginx opened from the internet (address hidden)</i></sub></p>

<p align="center"><img src="assets/screenshots/b-11-load-balancer-console.jpg" alt="Load balancer in the AWS console" width="92%"><br><sub><i>Figure: Load balancer in the AWS console</i></sub></p>

<p align="center"><img src="assets/screenshots/b-12-load-balancer-targets.jpg" alt="Both nodes In-service" width="92%"><br><sub><i>Figure: Both nodes In-service</i></sub></p>

<details>
<summary><b>Save notes to Git</b> (one file, one commit)</summary>

```bash
cd ~/projects/k8s-microservices-eks
code service-loadbalancer.yaml        # paste the file from this step
git add service-loadbalancer.yaml
git commit -m "Add LoadBalancer service manifest to expose the web pods on EKS"
code phase-b/08-deploy-app-on-eks.md        # write what you did and the result
git add phase-b/08-deploy-app-on-eks.md
git commit -m "Add Phase B step 8 notes: deploy nginx on EKS with a LoadBalancer service"
git push
```

</details>

#### B8 · Scale nodes and pods (KUBE-21)

<p align="center"><img src="assets/steps/B8.svg" alt="B8 flow: Scale nodes and pods" width="100%"></p>

**Objective:** Nodes and pods are scaled in two different ways.

**Commands**
```bash
eksctl scale nodegroup --cluster devops-eks --name devops-eks-nodegroup --nodes 2 --nodes-min 1 --nodes-max 3 --region ap-south-1
kubectl get nodes
kubectl autoscale deploy web --cpu=70% --min=2 --max=10 -n dev
kubectl get hpa -n dev
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `eksctl scale nodegroup` | Changes the number of EC2 nodes |
| `autoscale deploy` | Creates an HPA that changes the number of pods |
| `--cpu=70% --min=2 --max=10` | Add pods when CPU is above 70%. Stay between 2 and 10 pods |

**Verification:** Node group goes from 1 to 2 nodes (2 EC2 instances). The HPA shows `1%/70%`. I did not run a load test. The older `--cpu-percent` flag gave a deprecation warning, so I used `--cpu=70%`.

<p align="center"><img src="assets/screenshots/b-13-scale-node-group.jpg" alt="Scale the node group" width="92%"><br><sub><i>Figure: Scale the node group</i></sub></p>

<p align="center"><img src="assets/screenshots/b-14-hpa-and-nodes.jpg" alt="2 nodes, HPA and all resources (address hidden)" width="92%"><br><sub><i>Figure: 2 nodes, HPA and all resources (address hidden)</i></sub></p>

<p align="center"><img src="assets/screenshots/b-15-two-ec2-instances.jpg" alt="2 EC2 instances in the console" width="92%"><br><sub><i>Figure: 2 EC2 instances in the console</i></sub></p>

<details>
<summary><b>Save notes to Git</b> (one file, one commit)</summary>

```bash
cd ~/projects/k8s-microservices-eks
mkdir -p phase-b
code phase-b/09-scaling.md        # write what you did and the result
git add phase-b/09-scaling.md
git commit -m "docs(phase-b): add step 9 scaling notes - 2 nodes and HPA (KUBE-21)"
git push
```

</details>

#### B9 · Delete everything (KUBE-22)

<p align="center"><img src="assets/steps/B9.svg" alt="B9 flow: Delete everything" width="100%"></p>

**Objective:** The control plane, NAT gateway, nodes and load balancer charge by the hour.

**Commands**
```bash
eksctl delete cluster --name devops-eks --region ap-south-1 --disable-nodegroup-eviction
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `delete cluster` | Removes the node group, then the cluster, through CloudFormation |
| `--disable-nodegroup-eviction` | Skips the pod drain. The first try timed out because 2 system pods could not be evicted |

**Verification:** `all cluster resources were deleted`.

<p align="center"><img src="assets/screenshots/b-16-cleanup-delete-cluster.jpg" alt="Drain error, then the cluster is deleted" width="92%"><br><sub><i>Figure: Drain error, then the cluster is deleted</i></sub></p>

<details>
<summary><b>Save notes to Git</b> (one file, one commit)</summary>

```bash
cd ~/projects/k8s-microservices-eks
mkdir -p phase-b
code phase-b/10-cleanup.md        # write what you did and the result
git add phase-b/10-cleanup.md
git commit -m "docs(phase-b): add step 10 cleanup notes - delete service, cluster and verify no leftovers (KUBE-22)"
git push
```

</details>


### Phase C · Resources and Argo CD on EKS

<p align="center"><img src="assets/flow-c-argocd.svg" alt="Phase C flow" width="100%"></p>

**Goal (trainer assignment):** my own cluster, study the architecture, learn Namespace, Service, Pod, Deployment and ReplicaSet, and install Argo CD.
**Jira:** KUBE-23 (KUBE-24 to KUBE-32) · New cluster `devops-eks` · 2 nodes made at once · plain names `nginx-deployment` and `nginx-service`.

#### C0 · Pre-checks (KUBE-24 to KUBE-26)

<details>
<summary><b>Save notes to Git</b> (plan, login check, tool check)</summary>

```bash
cd ~/projects/k8s-microservices-eks
mkdir -p phase-c
code phase-c/01-plan.md
git add phase-c/01-plan.md
git commit -m "docs: add Phase C plan (KUBE-24)"
code phase-c/02-aws-login.md
git add phase-c/02-aws-login.md
git commit -m "docs: add AWS login check notes (KUBE-25)"
code phase-c/03-tool-check.md
git add phase-c/03-tool-check.md
git commit -m "docs: add tool check notes (KUBE-26)"
git push
```

</details>

Before step C1, check the tools and the login:

```bash
aws sts get-caller-identity
eksctl version
kubectl version --client
```

| Command | Meaning |
|---|---|
| `aws sts get-caller-identity` | Shows which IAM user I am. It must be the IAM user, not root. Do not screenshot the account number |
| `eksctl version` | Checks eksctl is installed |
| `kubectl version --client` | Checks kubectl is installed |

#### C1 · Create the cluster (KUBE-27)

<p align="center"><img src="assets/steps/C1.svg" alt="C1 flow: Create the cluster" width="100%"></p>

**Objective:** A fresh cluster for the trainer's tasks.

**Commands**
```bash
eksctl get cluster --region ap-south-1
eksctl create cluster --name devops-eks --region ap-south-1 --zones ap-south-1a,ap-south-1b --version 1.36 --without-nodegroup
aws eks describe-cluster --name devops-eks --region ap-south-1 --query "cluster.[status,version]" --output text
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `get cluster` | First shows `No clusters found` |
| `create cluster` | Same options as Phase B |
| `describe-cluster --query` | Prints status and version only |

**Verification:** About 10 minutes, then `ACTIVE 1.36`. Add-ons: vpc-cni, kube-proxy, coredns, metrics-server.

<p align="center"><img src="assets/screenshots/c-01-create-cluster-log.jpg" alt="eksctl create cluster" width="92%"><br><sub><i>Figure: eksctl create cluster</i></sub></p>

<details>
<summary><b>Save notes to Git</b> (one file, one commit)</summary>

```bash
cd ~/projects/k8s-microservices-eks
mkdir -p phase-c
code phase-c/04-eks-cluster.md        # write what you did and the result
git add phase-c/04-eks-cluster.md
git commit -m "docs: add EKS cluster creation notes (KUBE-27)"
git push
```

</details>

#### C2 · What eksctl built

<p align="center"><img src="assets/steps/C2.svg" alt="C2 flow: What eksctl built" width="100%"></p>

CloudFormation made 2 stacks (cluster and node group). The cluster stack has 26 resources. The network is one VPC, 4 subnets, an internet gateway, 1 NAT gateway and route tables.

<p align="center"><img src="assets/screenshots/c-02-cloudformation-stacks.jpg" alt="2 CloudFormation stacks, CREATE_COMPLETE" width="92%"><br><sub><i>Figure: 2 CloudFormation stacks, CREATE_COMPLETE</i></sub></p>

<p align="center"><img src="assets/screenshots/c-03-cloudformation-resources.jpg" alt="Cluster stack resources" width="92%"><br><sub><i>Figure: Cluster stack resources</i></sub></p>

<p align="center"><img src="assets/screenshots/c-04-vpc.jpg" alt="VPC" width="92%"><br><sub><i>Figure: VPC</i></sub></p>

<p align="center"><img src="assets/screenshots/c-05-subnets.jpg" alt="Subnets" width="92%"><br><sub><i>Figure: Subnets</i></sub></p>

<p align="center"><img src="assets/screenshots/c-06-internet-gateway.jpg" alt="Internet gateway" width="92%"><br><sub><i>Figure: Internet gateway</i></sub></p>

<p align="center"><img src="assets/screenshots/c-07-nat-gateway.jpg" alt="NAT gateway" width="92%"><br><sub><i>Figure: NAT gateway</i></sub></p>

<p align="center"><img src="assets/screenshots/c-08-route-tables.jpg" alt="Route tables" width="92%"><br><sub><i>Figure: Route tables</i></sub></p>

<sub>Notes: this is part of `phase-c/04-eks-cluster.md` (step C1). Add the network table there.</sub>

#### C3 · Add 2 worker nodes (KUBE-28)

<p align="center"><img src="assets/steps/C3.svg" alt="C3 flow: Add 2 worker nodes" width="100%"></p>

**Objective:** A t3.small allows about 11 pods, so I used 2 nodes.

**Commands**
```bash
eksctl create nodegroup --cluster devops-eks --region ap-south-1 --name devops-eks-nodegroup --node-type t3.small --managed --nodes 2 --nodes-min 1 --nodes-max 2
kubectl get nodes
kubectl get pods -n kube-system
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `--nodes 2` | Start with 2 nodes at once (Phase B started with 1) |
| `get pods -n kube-system` | Shows the system pods |

**Verification:** About 3.5 minutes. 2 nodes Ready (v1.36.5), one per zone. 8 system pods Running.

<p align="center"><img src="assets/screenshots/c-09-create-node-group.jpg" alt="Node group created, nodes Ready" width="92%"><br><sub><i>Figure: Node group created, nodes Ready</i></sub></p>

<p align="center"><img src="assets/screenshots/c-10-console-compute.jpg" alt="Nodes and node group in the console" width="92%"><br><sub><i>Figure: Nodes and node group in the console</i></sub></p>

<details>
<summary><b>Save notes to Git</b> (one file, one commit)</summary>

```bash
cd ~/projects/k8s-microservices-eks
mkdir -p phase-c
code phase-c/05-node-group.md        # write what you did and the result
git add phase-c/05-node-group.md
git commit -m "docs: add node group notes (KUBE-28)"
git push
```

</details>

#### C4 · Namespace and Deployment (KUBE-29)

<p align="center"><img src="assets/steps/C4.svg" alt="C4 flow: Namespace and Deployment" width="100%"></p>

**Objective:** The Deployment makes the ReplicaSet and the pods.

**Commands**
```bash
kubectl create namespace dev
kubectl create deployment nginx-deployment --image=nginx:1.27 --replicas=2 --port=80 -n dev
kubectl rollout status deployment/nginx-deployment -n dev
kubectl get deployment,replicaset,pods -n dev -o wide
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `create deployment` | Makes a Deployment without a YAML file |
| `--replicas=2` | 2 pods |
| `rollout status` | Waits until the pods are ready |

**Verification:** Deployment 2/2, one ReplicaSet, 2 pods on 2 different nodes.

<p align="center"><img src="assets/screenshots/c-11-namespace-and-deployment.jpg" alt="Namespace, Deployment, ReplicaSet and pods" width="92%"><br><sub><i>Figure: Namespace, Deployment, ReplicaSet and pods</i></sub></p>

<sub>Notes: write the result in `phase-c/06-k8s-resources.md`. Commit it after step C8.</sub>

#### C5 · Service and in-cluster test

<p align="center"><img src="assets/steps/C5.svg" alt="C5 flow: Service and in-cluster test" width="100%"></p>

**Objective:** The pods need one stable address.

**Commands**
```bash
kubectl expose deployment nginx-deployment --name=nginx-service --type=ClusterIP --port=80 --target-port=80 -n dev
kubectl get service -n dev
kubectl get endpointslices -n dev
kubectl run curl-client --image=curlimages/curl --restart=Never --rm -i -n dev --command -- curl -sS http://nginx-service
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `expose` | Makes a Service for the Deployment |
| `--port=80` | The Service port |
| `--target-port=80` | The port inside the pod |
| `get endpointslices` | Lists the pod IPs behind the Service |
| `run curl-client --rm` | Starts a temporary pod, runs curl, then deletes the pod |

**Verification:** The EndpointSlice lists 2 pod IPs. The temporary pod prints `Welcome to nginx!`.

<p align="center"><img src="assets/screenshots/c-12-service-endpoints-curl.jpg" alt="Service, EndpointSlice and curl from inside" width="92%"><br><sub><i>Figure: Service, EndpointSlice and curl from inside</i></sub></p>

<sub>Notes: write the result in `phase-c/06-k8s-resources.md`. Commit it after step C8.</sub>

#### C6 · Test in the browser

<p align="center"><img src="assets/steps/C6.svg" alt="C6 flow: Test in the browser" width="100%"></p>

**Objective:** A ClusterIP Service has no public address, so I used port forwarding.

**Commands**
```bash
kubectl port-forward service/nginx-service 8081:80 -n dev
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `8081:80` | Laptop port 8081 goes to Service port 80 |

**Verification:** `http://localhost:8081` shows `Welcome to nginx!`. Stop with `Ctrl+C`.

<p align="center"><img src="assets/screenshots/c-13-port-forward-browser.jpg" alt="nginx at http://localhost:8081" width="92%"><br><sub><i>Figure: nginx at http://localhost:8081</i></sub></p>

<sub>Notes: write the result in `phase-c/06-k8s-resources.md`. Commit it after step C8.</sub>

#### C7 · Self-healing and scaling

<p align="center"><img src="assets/steps/C7.svg" alt="C7 flow: Self-healing and scaling" width="100%"></p>

**Objective:** The same tests as Phase A, now on EKS.

**Commands**
```bash
kubectl delete pod <pod-name> -n dev
kubectl scale deployment nginx-deployment --replicas=3 -n dev
kubectl scale deployment nginx-deployment --replicas=2 -n dev
kubectl get deployment,replicaset,pods,service -n dev
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `delete pod` | I removed the pod ending `jnzfz` |
| `scale` | 3 pods, then back to 2 |

**Verification:** The ReplicaSet made a new pod ending `d7rhk` within seconds. Final: Deployment 2/2.

<p align="center"><img src="assets/screenshots/c-14-self-healing-and-scaling.jpg" alt="Self-healing and scaling" width="92%"><br><sub><i>Figure: Self-healing and scaling</i></sub></p>

<sub>Notes: write the result in `phase-c/06-k8s-resources.md`. Commit it after step C8.</sub>

#### C8 · See the resources in the AWS console

<p align="center"><img src="assets/steps/C8.svg" alt="C8 flow: See the resources in the AWS console" width="100%"></p>

**Objective:** to view Deployments, Pods and Services in the console.
At first the console said `Error loading resources`. The console login had no EKS access entry (kubectl was never affected). I added an access entry with `AmazonEKSAdminViewPolicy`.

<p align="center"><img src="assets/screenshots/c-15-access-entry-fix.jpg" alt="Access entry with view policy added (ARNs hidden)" width="92%"><br><sub><i>Figure: Access entry with view policy added (ARNs hidden)</i></sub></p>

<p align="center"><img src="assets/screenshots/c-16-console-namespaces.jpg" alt="Namespaces visible in the console" width="92%"><br><sub><i>Figure: Namespaces visible in the console</i></sub></p>

<details>
<summary><b>Save notes to Git</b> (one file, one commit)</summary>

```bash
cd ~/projects/k8s-microservices-eks
mkdir -p phase-c
code phase-c/06-k8s-resources.md        # write what you did and the result
git add phase-c/06-k8s-resources.md
git commit -m "docs: add Kubernetes resource test results (KUBE-29)"
git push
```

</details>

#### C9 · Install Argo CD (KUBE-30)

<p align="center"><img src="assets/steps/C9.svg" alt="C9 flow: Install Argo CD" width="100%"></p>

**Objective:** Argo CD is a GitOps tool. It compares Git with the cluster and keeps them the same.

**Commands**
```bash
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl get pods -n argocd
kubectl get services -n argocd
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `--server-side` | The API server does the apply. Needed for large Argo CD files |
| `--force-conflicts` | Takes control of conflicting fields |
| `-f <url>` | Applies the file from GitHub |

**Verification:** 7 pods Running (1/1), 0 restarts, 9 services (all ClusterIP). `argocd-server` is the web UI and API. `argocd-repo-server` reads Git. `argocd-application-controller` compares and syncs. The others are redis, dex, notifications and applicationset.

<p align="center"><img src="assets/screenshots/c-17-argocd-install.jpg" alt="Install Argo CD" width="92%"><br><sub><i>Figure: Install Argo CD</i></sub></p>

<p align="center"><img src="assets/screenshots/c-18-argocd-pods-services.jpg" alt="Argo CD pods and services" width="92%"><br><sub><i>Figure: Argo CD pods and services</i></sub></p>

<p align="center"><img src="assets/screenshots/c-19-argocd-pods-console.jpg" alt="Argo CD pods in the console" width="92%"><br><sub><i>Figure: Argo CD pods in the console</i></sub></p>

<details>
<summary><b>Save notes to Git</b> (one file, one commit)</summary>

```bash
cd ~/projects/k8s-microservices-eks
mkdir -p phase-c
code phase-c/07-argocd-install.md        # write what you did and the result
git add phase-c/07-argocd-install.md
git commit -m "docs: add Argo CD installation notes (KUBE-30)"
git push
```

</details>

<p align="center"><img src="assets/screenshots/c-24-notes-argocd-install.jpg" alt="Notes file 07 committed and pushed" width="92%"><br><sub><i>Figure: Notes file 07 committed and pushed</i></sub></p>

#### C10 · Open the Argo CD UI (KUBE-31)

<p align="center"><img src="assets/steps/C10.svg" alt="C10 flow: Open the Argo CD UI" width="100%"></p>

**Objective:** `argocd-server` is ClusterIP, so I used port forwarding again.

**Commands**
```bash
kubectl port-forward service/argocd-server -n argocd 8080:443
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `8080:443` | Laptop port 8080 goes to the HTTPS port 443 |

**Verification:** At `https://localhost:8080` the browser warns about the certificate because it is self-signed (expected). The login page opens, and after login the page says no applications yet. The first admin password is never shown here. I changed it and deleted `argocd-initial-admin-secret`.

<p align="center"><img src="assets/screenshots/c-20-argocd-certificate-warning.jpg" alt="Self-signed certificate warning" width="92%"><br><sub><i>Figure: Self-signed certificate warning</i></sub></p>

<p align="center"><img src="assets/screenshots/c-21-argocd-login.jpg" alt="Argo CD login page" width="92%"><br><sub><i>Figure: Argo CD login page</i></sub></p>

<p align="center"><img src="assets/screenshots/c-22-argocd-ui.jpg" alt="Argo CD v3.6.3, no applications yet" width="92%"><br><sub><i>Figure: Argo CD v3.6.3, no applications yet</i></sub></p>

<details>
<summary><b>Save notes to Git</b> (one file, one commit)</summary>

```bash
cd ~/projects/k8s-microservices-eks
mkdir -p phase-c
code phase-c/08-argocd-ui.md        # write what you did and the result
git add phase-c/08-argocd-ui.md
git commit -m "docs: add Argo CD UI access notes (KUBE-31)"
git push
```

Never write the Argo CD password in this file.

</details>

<p align="center"><img src="assets/screenshots/c-25-notes-argocd-ui.jpg" alt="Notes file 08 committed and pushed" width="92%"><br><sub><i>Figure: Notes file 08 committed and pushed</i></sub></p>

#### C11 · Delete the cluster (KUBE-32)

<p align="center"><img src="assets/steps/C11.svg" alt="C11 flow: Delete the cluster" width="100%"></p>

**Objective:** Stop the charges the same day.

**Commands**
```bash
eksctl delete cluster --name devops-eks --region ap-south-1 --disable-nodegroup-eviction --wait
eksctl get cluster --region ap-south-1
```

**Command breakdown**

| Part | Meaning |
|---|---|
| `--wait` | Waits until deletion is finished (about 12 minutes) |
| `get cluster` | Confirms nothing is left |

**Verification:** `all cluster resources were deleted` and `No clusters found`. I also checked EKS, CloudFormation, EC2, Auto Scaling, load balancers, volumes, NAT gateways, Elastic IPs and VPCs in the console.

<p align="center"><img src="assets/screenshots/c-23-cleanup-delete-cluster.jpg" alt="Cluster deleted" width="92%"><br><sub><i>Figure: Cluster deleted</i></sub></p>

<details>
<summary><b>Save notes to Git</b> (one file, one commit)</summary>

```bash
cd ~/projects/k8s-microservices-eks
mkdir -p phase-c
code phase-c/09-cleanup.md        # write what you did and the result
git add phase-c/09-cleanup.md
git commit -m "docs: add EKS cleanup verification notes (KUBE-32)"
git push
```

</details>

<p align="center"><img src="assets/screenshots/c-26-notes-cleanup.jpg" alt="Notes file 09 committed and pushed" width="92%"><br><sub><i>Figure: Notes file 09 committed and pushed</i></sub></p>

---

## 7. Challenges and fixes

| # | Phase | Problem | Fix |
|---|---|---|---|
| 1 | A | Minikube refused connections after the terminal closed | Start Docker, then `minikube start --driver=docker` |
| 2 | A | First `git push` failed (password login not supported) | Use a Personal Access Token |
| 3 | B | `dpkg was interrupted` | `sudo dpkg --configure -a` |
| 4 | B, C | Console showed `Unauthorized` or `Error loading resources` | Add an EKS access entry for the console login (`AmazonEKSAdminViewPolicy`) |
| 5 | B | Cluster delete timed out while draining | `--disable-nodegroup-eviction` |
| 6 | B | `--cpu-percent` is deprecated | Use `--cpu=70%` |
| 7 | C | `couldn't attach to pod/curl-client` | Harmless. The test still worked |
| 8 | C | Argo CD certificate warning | Expected with a self-signed local setup |

---

## 8. Results

| Check | Result |
|---|---|
| Control plane creation | about 10 minutes |
| Node group creation (2 nodes) | about 3.5 minutes |
| Pods | 2 of 2 Ready, on 2 different nodes in 2 zones |
| Self-healing | A deleted pod was replaced. The new pod was Running 16 seconds later |
| Pod scaling | `kubectl scale` 2 to 3 to 2 worked |
| Node scaling | `eksctl scale nodegroup` 1 to 2 nodes (max 3) worked |
| HPA | Created for 2 to 10 pods at 70% CPU. metrics-server read CPU at 1%. No load test run |
| Public access | nginx page opened from the internet through the load balancer |
| Argo CD | v3.6.3, 7 of 7 pods Running, UI opened by port-forward |
| Teardown | Cluster delete took about 10 to 12 minutes. `No clusters found` |

---

## 9. Cleanup

Delete the cluster the same day. Delete Services first so AWS removes the load balancer.

```bash
kubectl delete svc --all -n dev
eksctl delete cluster --name devops-eks --region ap-south-1 --disable-nodegroup-eviction --wait
eksctl get cluster --region ap-south-1
```

| Part | Meaning |
|---|---|
| `kubectl delete svc --all` | Removes the Services, so the load balancer is deleted |
| `--disable-nodegroup-eviction` | Skips pod draining. Used once, when a normal delete timed out. Use only on a throwaway cluster |
| `--wait` | Waits until the stacks are deleted (about 10 to 12 minutes) |
| `eksctl get cluster` | Must say `No clusters found` |

Then check the console for leftovers: EKS, CloudFormation, EC2, Auto Scaling, load balancers, volumes, NAT gateways, Elastic IPs and VPCs.

---

## 10. Security and cost

| Topic | What I did |
|---|---|
| Identity | IAM user for CLI work. The console login has its own view-only EKS access entry |
| Keys | Only in `~/.aws/credentials`. One key was shown once. It was rotated and the old one deleted |
| Git | `.gitignore` blocks `*.pem`, `*.key`, `.env` and `.aws/` |
| Argo CD | The first admin password is never written anywhere. It was changed and `argocd-initial-admin-secret` was deleted |
| Screenshots | Account number, ARNs, IP addresses, load balancer address and email are hidden |
| Cost | Control plane, NAT gateway, nodes and load balancer are billed by the hour. Both clusters were deleted the same day |

**Known limits:** worker nodes are in the public subnets (the `eksctl` default), the HPA was not load-tested, and the Argo CD UI has no application yet.

---

## 11. Key learnings

- Docker runs containers. Kubernetes manages them.
- A Deployment keeps the right number of pods. A ReplicaSet replaces a deleted pod. A Service gives pods one stable address.
- In EKS, AWS runs the control plane and I run the nodes. eksctl builds the network and roles through CloudFormation.
- LoadBalancer gives a public address. ClusterIP works only inside the cluster. Port-forward is for testing.
- HPA scales pods and needs metrics-server. A node group scale changes the number of nodes.
- The CLI login and the console login need separate access.
- Always delete paid resources and check for leftovers.

---

## 12. Next steps

- Rolling update and rollback, blue-green deployment
- Write the Deployment and Service files from memory
- Deploy an app through Argo CD from this repo
- Create the same EKS cluster with Terraform (new repo), then modules
- Add a CI/CD pipeline

---

<p align="center">Built by <b>Jhansi Bukke</b> · DevOps</p>
