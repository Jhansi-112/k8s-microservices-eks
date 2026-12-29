<p align="center"><img src="assets/banner.svg" alt="Running Microservices on Kubernetes and Amazon EKS" width="100%"></p>

<p align="center">
<img src="https://img.shields.io/badge/Kubernetes-1.36-326CE5?logo=kubernetes&logoColor=white">
<img src="https://img.shields.io/badge/Amazon_EKS-ap--south--1-FF9900?logo=amazoneks&logoColor=white">
<img src="https://img.shields.io/badge/eksctl-0.232.0-7B42BC">
<img src="https://img.shields.io/badge/Argo_CD-v3.6.3-EF7B4D?logo=argo&logoColor=white">
<img src="https://img.shields.io/badge/Minikube-Docker-1B9AF0?logo=docker&logoColor=white">
<img src="https://img.shields.io/badge/Jira-KUBE--1..32-0052CC?logo=jira&logoColor=white">
</p>

> **In one line:** I ran the same nginx app on Minikube and then on Amazon EKS, opened it from the internet, scaled it, installed Argo CD, and deleted everything the same day. Every step below has the **command** and a **real screenshot**.

## At a glance

| | Phase A | Phase B | Phase C |
|---|---|---|---|
| **Where** | Minikube on my laptop | EKS `devops-eks` | New EKS `devops-eks` |
| **Date** | Nov 2026 | 25 Nov 2026 | 27 Nov 2026 |
| **Built** | Namespace `dev`, Deployment `web`, Service `web` | Node group, LoadBalancer, HPA | 2 nodes, `nginx-deployment`, `nginx-service`, Argo CD v3.6.3 |
| **Proof** | 2 pods, self-healing, port-forward | nginx page from the internet | 2 pods on 2 nodes, Argo CD login and UI |
| **Jira** | KUBE-1 | KUBE-12 | KUBE-23 |

**Jump to:** [Goal](#goal) · [Tools](#tools) · [Architecture](#architecture) · [Phase A](#phase-a--kubernetes-on-minikube) · [Phase B](#phase-b--amazon-eks-with-a-load-balancer) · [Phase C](#phase-c--resources-and-argo-cd-on-eks) · [Problems](#problems-and-fixes) · [Cost and security](#cost-and-security) · [Learned](#what-i-learned) · [Next](#next-steps)

---

## Goal
Run a small microservice (nginx) on Kubernetes, first on my laptop and then on Amazon EKS, and learn how a real cluster is built, used and removed.

- Understand Namespace, Pod, ReplicaSet, Deployment and Service.
- Build an EKS cluster with `eksctl` and open the app from the internet.
- Scale nodes and pods. Test self-healing.
- Install Argo CD for GitOps.
- Delete everything and check that no cost is left.

## Tools

| Tool | Detail | Use |
|---|---|---|
| WSL2 Ubuntu + VS Code | Windows laptop | Where every command runs |
| Docker + Minikube | Docker driver | Local cluster (Phase A) |
| kubectl | v1.37.2 | Talks to the cluster |
| AWS CLI | 2.37.10 | AWS login and checks |
| eksctl | 0.232.0 | Creates and deletes EKS clusters |
| CloudFormation | made by eksctl | Builds VPC, subnets, NAT gateway, IAM roles |
| Amazon EKS + EC2 | K8s 1.36, t3.small, ap-south-1 | Cluster and worker nodes |
| Classic ELB | from a LoadBalancer Service | Public address (Phase B) |
| nginx | `nginx:1.27` | The sample app |
| Argo CD | v3.6.3 | GitOps tool |
| Git, GitHub, Jira | one commit and one ticket per step | Notes and tracking |

## Architecture

<p align="center"><img src="assets/architecture.svg" alt="Animated architecture" width="100%"></p>

- **eksctl** sends a plan to **CloudFormation**. It builds the VPC, 4 subnets, internet gateway, 1 NAT gateway, security groups, IAM roles, and the EKS control plane.
- AWS runs the **control plane** (API server, etcd, scheduler, controller manager). I run the **worker nodes**.
- The **managed node group** has 2 t3.small nodes, one in `ap-south-1a` and one in `ap-south-1b`. They sit in public subnets and have public IPs.
- **Phase B:** Internet → load balancer → Service → nginx pods.
- **Phase C:** Argo CD runs in the `argocd` namespace.

`Deployment → ReplicaSet → Pods`, and the Service sends traffic to the pods.

---

## Phase A · Kubernetes on Minikube
<p align="center"><img src="assets/flow-a-minikube.svg" alt="Phase A flow" width="100%"></p>

**Goal:** learn the basics on a local cluster before paying for EKS. **Tools:** Docker, kubectl, Minikube, nginx:1.27.

<details><summary><b>deployment.yaml and service.yaml</b> (click to open)</summary>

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
(In the repo these are two files: `deployment.yaml` and `service.yaml`.)
</details>

### A1 · Install the tools
```bash
sudo apt update && sudo apt install -y docker.io
sudo usermod -aG docker $USER && newgrp docker
sudo service docker start
docker --version
kubectl version --client
minikube version
```
Result: Docker, kubectl v1.37.2 and Minikube v1.39.0 are ready.

<p align="center"><img src="assets/screenshots/a-01-tools-installed.jpg" alt="Tool versions in WSL2 (other folder names hidden)" width="92%"><br><sub><i>Tool versions in WSL2 (other folder names hidden)</i></sub></p>

### A2 · Start the cluster and check it
```bash
minikube start --driver=docker
kubectl get node
kubectl get pods -n kube-system
```
Result: one node `minikube` is Ready. The kube-system pods are the control plane parts.

<p align="center"><img src="assets/screenshots/a-02-minikube-start.jpg" alt="Minikube started, node Ready" width="92%"><br><sub><i>Minikube started, node Ready</i></sub></p>

### A3 · Namespace and files
```bash
kubectl create namespace dev
kubectl get ns
cat deployment.yaml
```

<p align="center"><img src="assets/screenshots/a-03-namespace-and-manifests.jpg" alt="Namespace dev and deployment.yaml" width="92%"><br><sub><i>Namespace dev and deployment.yaml</i></sub></p>

### A4 · Apply and check the pods
```bash
kubectl apply -f deployment.yaml -f service.yaml
kubectl get pods -n dev
kubectl get svc,deploy -n dev
```
Result: 2 pods go from ContainerCreating to Running.

<p align="center"><img src="assets/screenshots/a-04-apply-and-pods.jpg" alt="Apply and pods Running" width="92%"><br><sub><i>Apply and pods Running</i></sub></p>

### A5 · Self-healing and scaling
```bash
kubectl delete pod <pod-name> -n dev
kubectl get pods -n dev
kubectl scale deploy web --replicas=4 -n dev
```
Result: a new pod appears in seconds. The count stays at 2. Then 4 pods run after scaling.

<p align="center"><img src="assets/screenshots/a-05-self-healing-and-scaling.jpg" alt="Delete a pod, scale to 4" width="92%"><br><sub><i>Delete a pod, scale to 4</i></sub></p>

### A6 · Debug with describe and logs
```bash
kubectl describe pod <pod-name> -n dev
kubectl logs <pod-name> -n dev
```
Result: Events show Scheduled, Pulled, Created, Started. Logs show the readiness probe calling `/` with status 200.

<p align="center"><img src="assets/screenshots/a-06-events-and-logs.jpg" alt="Events and logs" width="92%"><br><sub><i>Events and logs</i></sub></p>

### A7 · Test through the Service
```bash
kubectl port-forward svc/web 8080:80 -n dev &
curl -s localhost:8080 | head -n 5
kill %1
kubectl scale deploy web --replicas=2 -n dev
```
Result: `Welcome to nginx!` comes back through the Service.

<p align="center"><img src="assets/screenshots/a-07-port-forward-test.jpg" alt="Port-forward and curl" width="92%"><br><sub><i>Port-forward and curl</i></sub></p>

**Problem in this phase:** the cluster refused connections after the terminal closed.

<p align="center"><img src="assets/screenshots/a-08-problem-minikube-stopped.jpg" alt="Docker and Minikube had stopped" width="92%"><br><sub><i>Docker and Minikube had stopped</i></sub></p>

Fix: `sudo service docker start`, then `minikube start --driver=docker`.

---

## Phase B · Amazon EKS with a load balancer
<p align="center"><img src="assets/flow-b-eks.svg" alt="Phase B flow" width="100%"></p>

**Goal:** build a real EKS cluster with `eksctl`, open the app from the internet, scale it, then delete it.
**Cluster:** `devops-eks` · **Kubernetes:** 1.36 · **Region:** ap-south-1 · **Jira:** KUBE-12 (KUBE-13 to KUBE-22)

### B1 · AWS access (KUBE-13)
I made the IAM user `eks-admin` (lab account only) and used it for the CLI instead of the root login.
```bash
aws configure          # type the key at the prompt. Never paste keys anywhere else
aws sts get-caller-identity
```
Result: the Arn ends with `user/eks-admin`.

<p align="center"><img src="assets/screenshots/b-01-iam-user.jpg" alt="IAM user eks-admin created (account number hidden)" width="92%"><br><sub><i>IAM user eks-admin created (account number hidden)</i></sub></p>

### B2 · Install eksctl (KUBE-14)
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
Result: checksum `OK`, eksctl 0.232.0.

<p align="center"><img src="assets/screenshots/b-02-eksctl-install.jpg" alt="eksctl installed" width="92%"><br><sub><i>eksctl installed</i></sub></p>

### B3 · Create the key pair (KUBE-15)
```bash
aws ec2 describe-key-pairs --key-names mykeypair1 --region ap-south-1
mkdir -p ~/.ssh
aws ec2 create-key-pair --key-name mykeypair1 --region ap-south-1 --query 'KeyMaterial' --output text > ~/.ssh/mykeypair1.pem
chmod 400 ~/.ssh/mykeypair1.pem
```
Result: the first check says `InvalidKeyPair.NotFound` (expected), then the key pair is created. The `.pem` stays in `~/.ssh`.

<p align="center"><img src="assets/screenshots/b-03-key-pair.jpg" alt="Key pair created (fingerprint hidden)" width="92%"><br><sub><i>Key pair created (fingerprint hidden)</i></sub></p>

### B4 · Create the EKS control plane (KUBE-16)
```bash
eksctl create cluster --name devops-eks --region ap-south-1 --zones ap-south-1a,ap-south-1b --version 1.36 --without-nodegroup
aws eks describe-cluster --name devops-eks --region ap-south-1 --query cluster.version --output text
```
I chose 1.36 because kubectl works within one minor version of the cluster (my kubectl is 1.37).

<p align="center"><img src="assets/screenshots/b-04-create-cluster-log.jpg" alt="eksctl: cluster is ready" width="92%"><br><sub><i>eksctl: cluster is ready</i></sub></p>

<p align="center"><img src="assets/screenshots/b-05-cluster-check.jpg" alt="Cluster check and version 1.36" width="92%"><br><sub><i>Cluster check and version 1.36</i></sub></p>

<p align="center"><img src="assets/screenshots/b-06-console-cluster-active.jpg" alt="Cluster Active in the AWS console" width="92%"><br><sub><i>Cluster Active in the AWS console</i></sub></p>

### B5 · Create the node group (KUBE-17)
```bash
eksctl create nodegroup --cluster devops-eks --region ap-south-1 --name devops-eks-nodegroup --node-type t3.small --managed --nodes 1 --nodes-min 1 --nodes-max 2 --ssh-access --ssh-public-key mykeypair1 --asg-access
```
| Option | Meaning |
|---|---|
| `--managed` | EKS managed node group |
| `--nodes 1 --nodes-min 1 --nodes-max 2` | Start with 1 node. Limits 1 to 2 |
| `--ssh-access --ssh-public-key` | SSH with the key pair |
| `--asg-access` | Lets an autoscaler change the group size |

<p align="center"><img src="assets/screenshots/b-07-create-node-group.jpg" alt="Node group created" width="92%"><br><sub><i>Node group created</i></sub></p>

### B6 · Connect kubectl (KUBE-18)
```bash
eksctl get nodegroup --cluster devops-eks --region ap-south-1
kubectl get node -o wide
aws eks update-kubeconfig --region ap-south-1 --name devops-eks
```
Result: node group ACTIVE, 1 node Ready.

<p align="center"><img src="assets/screenshots/b-08-nodes-and-kubeconfig.jpg" alt="Node group, node and kubeconfig (public IP hidden)" width="92%"><br><sub><i>Node group, node and kubeconfig (public IP hidden)</i></sub></p>

### B7 · Deploy with a LoadBalancer (KUBE-20)
`service-loadbalancer.yaml` is the same Service as Phase A with `type: LoadBalancer`.
```bash
kubectl create namespace dev
kubectl apply -f deployment.yaml -f service-loadbalancer.yaml
kubectl get pods -n dev -o wide
kubectl get svc -n dev
```
Result: AWS made a load balancer and the Service got an external address.

<p align="center"><img src="assets/screenshots/b-09-loadbalancer-deploy.jpg" alt="LoadBalancer Service created (address hidden)" width="92%"><br><sub><i>LoadBalancer Service created (address hidden)</i></sub></p>

Open the address in a browser:

<p align="center"><img src="assets/screenshots/b-10-nginx-in-browser.jpg" alt="nginx opened from the internet (address hidden)" width="92%"><br><sub><i>nginx opened from the internet (address hidden)</i></sub></p>

<p align="center"><img src="assets/screenshots/b-11-load-balancer-console.jpg" alt="Load balancer in the AWS console" width="92%"><br><sub><i>Load balancer in the AWS console</i></sub></p>

<p align="center"><img src="assets/screenshots/b-12-load-balancer-targets.jpg" alt="Both nodes In-service behind the load balancer" width="92%"><br><sub><i>Both nodes In-service behind the load balancer</i></sub></p>

### B8 · Scale nodes and pods (KUBE-21)
```bash
eksctl scale nodegroup --cluster devops-eks --name devops-eks-nodegroup --nodes 2 --nodes-min 1 --nodes-max 3 --region ap-south-1
kubectl get nodes
kubectl autoscale deploy web --cpu=70% --min=2 --max=10 -n dev
kubectl get hpa -n dev
```
Result: the node group went from 1 to 2 nodes. The HPA was created for 2 to 10 pods at 70% CPU and showed `1%/70%`. I did not run a load test.

<p align="center"><img src="assets/screenshots/b-13-scale-node-group.jpg" alt="Scale the node group" width="92%"><br><sub><i>Scale the node group</i></sub></p>

<p align="center"><img src="assets/screenshots/b-14-hpa-and-nodes.jpg" alt="2 nodes, HPA, all resources (address hidden)" width="92%"><br><sub><i>2 nodes, HPA, all resources (address hidden)</i></sub></p>

<p align="center"><img src="assets/screenshots/b-15-two-ec2-instances.jpg" alt="2 EC2 instances in the console" width="92%"><br><sub><i>2 EC2 instances in the console</i></sub></p>

> The CLI warned that `--cpu-percent` is deprecated, so the command above uses the new `--cpu=70%` form.

### B9 · Cleanup (KUBE-22)
```bash
eksctl delete cluster --name devops-eks --region ap-south-1 --disable-nodegroup-eviction
```
The first delete stopped with a drain timeout because 2 system pods could not be evicted. Adding `--disable-nodegroup-eviction` fixed it.

<p align="center"><img src="assets/screenshots/b-16-cleanup-delete-cluster.jpg" alt="Drain error, then the cluster is deleted" width="92%"><br><sub><i>Drain error, then the cluster is deleted</i></sub></p>

---

## Phase C · Resources and Argo CD on EKS
<p align="center"><img src="assets/flow-c-argocd.svg" alt="Phase C flow" width="100%"></p>

**Goal (trainer assignment):** my own cluster, study the architecture, learn Namespace, Service, Pod, Deployment and ReplicaSet, install Argo CD.
**Jira:** KUBE-23 (KUBE-24 to KUBE-32) · New cluster `devops-eks` · 2 nodes made at once · plain names `nginx-deployment` and `nginx-service` (ClusterIP).

### C1 · Create the cluster (KUBE-27)
```bash
eksctl get cluster --region ap-south-1
eksctl create cluster --name devops-eks --region ap-south-1 --zones ap-south-1a,ap-south-1b --version 1.36 --without-nodegroup
aws eks describe-cluster --name devops-eks --region ap-south-1 --query "cluster.[status,version]" --output text
```
Result: about 10 minutes, then `ACTIVE 1.36`. Add-ons: vpc-cni, kube-proxy, coredns, metrics-server.

<p align="center"><img src="assets/screenshots/c-01-create-cluster-log.jpg" alt="eksctl create cluster" width="92%"><br><sub><i>eksctl create cluster</i></sub></p>

### C2 · What eksctl built
CloudFormation made 2 stacks. The cluster stack has 26 resources.

<p align="center"><img src="assets/screenshots/c-02-cloudformation-stacks.jpg" alt="2 CloudFormation stacks, CREATE_COMPLETE" width="92%"><br><sub><i>2 CloudFormation stacks, CREATE_COMPLETE</i></sub></p>

<p align="center"><img src="assets/screenshots/c-03-cloudformation-resources.jpg" alt="Cluster stack resources" width="92%"><br><sub><i>Cluster stack resources</i></sub></p>

The network: one VPC, 4 subnets (public and private in each zone), an internet gateway, 1 NAT gateway and route tables.

<p align="center"><img src="assets/screenshots/c-04-vpc.jpg" alt="VPC" width="92%"><br><sub><i>VPC</i></sub></p>

<p align="center"><img src="assets/screenshots/c-05-subnets.jpg" alt="Subnets" width="92%"><br><sub><i>Subnets</i></sub></p>

<p align="center"><img src="assets/screenshots/c-06-internet-gateway.jpg" alt="Internet gateway" width="92%"><br><sub><i>Internet gateway</i></sub></p>

<p align="center"><img src="assets/screenshots/c-07-nat-gateway.jpg" alt="NAT gateway" width="92%"><br><sub><i>NAT gateway</i></sub></p>

<p align="center"><img src="assets/screenshots/c-08-route-tables.jpg" alt="Route tables" width="92%"><br><sub><i>Route tables</i></sub></p>

### C3 · Add 2 worker nodes (KUBE-28)
A t3.small allows about 11 pods, so I used 2 nodes.
```bash
eksctl create nodegroup --cluster devops-eks --region ap-south-1 --name devops-eks-nodegroup --node-type t3.small --managed --nodes 2 --nodes-min 1 --nodes-max 2
kubectl get nodes
kubectl get pods -n kube-system
```
Result: about 3.5 minutes. 2 nodes Ready, one per zone. 8 system pods Running.

<p align="center"><img src="assets/screenshots/c-09-create-node-group.jpg" alt="Node group created, nodes Ready" width="92%"><br><sub><i>Node group created, nodes Ready</i></sub></p>

<p align="center"><img src="assets/screenshots/c-10-console-compute.jpg" alt="Nodes and node group in the console" width="92%"><br><sub><i>Nodes and node group in the console</i></sub></p>

### C4 · Namespace and Deployment (KUBE-29)
```bash
kubectl create namespace dev
kubectl create deployment nginx-deployment --image=nginx:1.27 --replicas=2 --port=80 -n dev
kubectl rollout status deployment/nginx-deployment -n dev
kubectl get deployment,replicaset,pods -n dev -o wide
```
Result: Deployment 2/2, one ReplicaSet, 2 pods on 2 different nodes.

<p align="center"><img src="assets/screenshots/c-11-namespace-and-deployment.jpg" alt="Namespace, Deployment, ReplicaSet and pods" width="92%"><br><sub><i>Namespace, Deployment, ReplicaSet and pods</i></sub></p>

### C5 · Service and in-cluster test
```bash
kubectl expose deployment nginx-deployment --name=nginx-service --type=ClusterIP --port=80 --target-port=80 -n dev
kubectl get service -n dev
kubectl get endpointslices -n dev
kubectl run curl-client --image=curlimages/curl --restart=Never --rm -i -n dev --command -- curl -sS http://nginx-service
```
Result: the EndpointSlice lists the 2 pod IPs. The curl pod prints `Welcome to nginx!` and is deleted.

<p align="center"><img src="assets/screenshots/c-12-service-endpoints-curl.jpg" alt="Service, EndpointSlice and curl from inside" width="92%"><br><sub><i>Service, EndpointSlice and curl from inside</i></sub></p>

### C6 · Test in the browser
A ClusterIP Service has no public address, so I used port forwarding.
```bash
kubectl port-forward service/nginx-service 8081:80 -n dev
```

<p align="center"><img src="assets/screenshots/c-13-port-forward-browser.jpg" alt="nginx at http://localhost:8081" width="92%"><br><sub><i>nginx at http://localhost:8081</i></sub></p>

### C7 · Self-healing and scaling
```bash
kubectl delete pod <pod-name> -n dev
kubectl scale deployment nginx-deployment --replicas=3 -n dev
kubectl scale deployment nginx-deployment --replicas=2 -n dev
```
Result: I deleted the pod ending in `jnzfz`, and the ReplicaSet made a new one ending in `d7rhk`. Then 3 pods, then back to 2.

<p align="center"><img src="assets/screenshots/c-14-self-healing-and-scaling.jpg" alt="Self-healing and scaling" width="92%"><br><sub><i>Self-healing and scaling</i></sub></p>

### C8 · See it in the AWS console
At first the console showed `Error loading resources`. My console login had no EKS access entry. I added one with `AmazonEKSAdminViewPolicy`. kubectl was never affected.

<p align="center"><img src="assets/screenshots/c-15-access-entry-fix.jpg" alt="Access entry with view policy added (ARNs hidden)" width="92%"><br><sub><i>Access entry with view policy added (ARNs hidden)</i></sub></p>

<p align="center"><img src="assets/screenshots/c-16-console-namespaces.jpg" alt="Namespaces visible in the console" width="92%"><br><sub><i>Namespaces visible in the console</i></sub></p>

### C9 · Install Argo CD (KUBE-30)
```bash
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl get pods -n argocd
kubectl get services -n argocd
```
| Option | Meaning |
|---|---|
| `--server-side` | The API server does the apply. Needed for large Argo CD files |
| `--force-conflicts` | Takes control of conflicting fields |

Result: 7 pods Running (1/1), 0 restarts, 9 services.

<p align="center"><img src="assets/screenshots/c-17-argocd-install.jpg" alt="Install Argo CD" width="92%"><br><sub><i>Install Argo CD</i></sub></p>

<p align="center"><img src="assets/screenshots/c-18-argocd-pods-services.jpg" alt="Argo CD pods and services" width="92%"><br><sub><i>Argo CD pods and services</i></sub></p>

<p align="center"><img src="assets/screenshots/c-19-argocd-pods-console.jpg" alt="Argo CD pods in the console" width="92%"><br><sub><i>Argo CD pods in the console</i></sub></p>

### C10 · Open the Argo CD UI (KUBE-31)
```bash
kubectl port-forward service/argocd-server -n argocd 8080:443
```
Open `https://localhost:8080`. The browser warns about the certificate because it is self-signed. This is expected.

<p align="center"><img src="assets/screenshots/c-20-argocd-certificate-warning.jpg" alt="Self-signed certificate warning" width="92%"><br><sub><i>Self-signed certificate warning</i></sub></p>

<p align="center"><img src="assets/screenshots/c-21-argocd-login.jpg" alt="Argo CD login page" width="92%"><br><sub><i>Argo CD login page</i></sub></p>

<p align="center"><img src="assets/screenshots/c-22-argocd-ui.jpg" alt="Argo CD v3.6.3: no applications yet" width="92%"><br><sub><i>Argo CD v3.6.3: no applications yet</i></sub></p>

> The first admin password is read from a secret and never shown here. I changed it and deleted `argocd-initial-admin-secret`.

### C11 · Delete the cluster (KUBE-32)
```bash
eksctl delete cluster --name devops-eks --region ap-south-1 --disable-nodegroup-eviction --wait
eksctl get cluster --region ap-south-1
```
Result (about 12 minutes): `all cluster resources were deleted` and `No clusters found`.

<p align="center"><img src="assets/screenshots/c-23-cleanup-delete-cluster.jpg" alt="Cluster deleted" width="92%"><br><sub><i>Cluster deleted</i></sub></p>

---

## Problems and fixes

| # | Phase | Problem | Fix |
|---|---|---|---|
| 1 | A | Minikube refused connections after the terminal closed | Start Docker, then `minikube start --driver=docker` |
| 2 | A | First `git push` failed (password login not supported) | Use a Personal Access Token |
| 3 | B | `dpkg was interrupted` | `sudo dpkg --configure -a` |
| 4 | B and C | Console showed `Unauthorized` or `Error loading resources` | Add an EKS access entry for the console login (`AmazonEKSAdminViewPolicy`) |
| 5 | B | Cluster delete timed out while draining | Add `--disable-nodegroup-eviction` |
| 6 | B | `--cpu-percent` is deprecated | Use `--cpu=70%` |
| 7 | C | `couldn't attach to pod/curl-client` message | Harmless. The test still worked |
| 8 | C | Argo CD certificate warning | Expected with a self-signed local setup |

## Cost and security
- The EKS control plane, NAT gateway, nodes and load balancer charge by the hour. I deleted both clusters the same day and checked for leftovers.
- IAM user `eks-admin` for CLI work, not the root login.
- Keys only in `~/.aws/credentials`. One key once appeared on screen, so I rotated it and deleted the old one.
- `.gitignore` blocks `*.pem`, `*.key`, `.env` and `.aws/`.
- Screenshots have the account number, ARNs, public IPs, load balancer address and email hidden.

## What I learned
- Docker runs containers. Kubernetes manages them.
- A Deployment keeps the right number of pods. A ReplicaSet replaces a deleted pod. A Service gives pods one stable address.
- In EKS, AWS runs the control plane and I run the nodes. eksctl builds the network and roles through CloudFormation.
- LoadBalancer gives a public address. ClusterIP works only inside the cluster. Port-forward is for testing.
- HPA scales pods and needs metrics-server. A node group scale changes the number of nodes.
- The CLI login and the console login need separate access.
- Always delete paid resources and check for leftovers.

## Next steps
- Rolling update and rollback, blue-green deployment
- Write the Deployment and Service files from memory
- Deploy an app through Argo CD from this repo
- Create the same EKS cluster with Terraform (new repo), then modules
- Add a CI/CD pipeline

---
<p align="center">Built by <b>Jhansi Bukke</b> · DevOps · Hyderabad</p>
