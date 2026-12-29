<p align="center">
  <img src="assets/banner.svg" alt="Running Microservices on Kubernetes and Amazon EKS" width="100%">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Kubernetes-1.36-326CE5?logo=kubernetes&logoColor=white" alt="Kubernetes 1.36">
  <img src="https://img.shields.io/badge/Amazon_EKS-ap--south--1-FF9900?logo=amazoneks&logoColor=white" alt="Amazon EKS">
  <img src="https://img.shields.io/badge/eksctl-0.232.0-7B42BC" alt="eksctl">
  <img src="https://img.shields.io/badge/Argo_CD-v3.6.3-EF7B4D?logo=argo&logoColor=white" alt="Argo CD">
  <img src="https://img.shields.io/badge/Minikube-Docker_driver-1B9AF0?logo=docker&logoColor=white" alt="Minikube">
  <img src="https://img.shields.io/badge/Jira-KUBE--1..32-0052CC?logo=jira&logoColor=white" alt="Jira">
</p>

<h1 align="center">Running Microservices on Kubernetes and Amazon EKS</h1>

<p align="center">
  A hands-on DevOps project in three phases: learn on Minikube, run the same app on Amazon EKS, then install Argo CD for GitOps.<br>
  Built and tested by <b>Jhansi Bukke</b> · Region <b>ap-south-1 (Mumbai)</b> · Every step has a Jira ticket and its notes are committed to Git.
</p>

---

## Contents
1. [Goal](#1-goal)
2. [Results at a glance](#2-results-at-a-glance)
3. [Tools used](#3-tools-used)
4. [Architecture](#4-architecture)
5. [Repository layout](#5-repository-layout)
6. [Before you start](#6-before-you-start)
7. [Phase A: Kubernetes on Minikube](#7-phase-a-kubernetes-on-minikube)
8. [Phase B: Running the app on Amazon EKS](#8-phase-b-running-the-app-on-amazon-eks)
9. [Phase C: Kubernetes resources and Argo CD on EKS](#9-phase-c-kubernetes-resources-and-argo-cd-on-eks)
10. [Problems I hit and how I fixed them](#10-problems-i-hit-and-how-i-fixed-them)
11. [Screenshots](#11-screenshots)
12. [Jira and Git workflow](#12-jira-and-git-workflow)
13. [Cost and security](#13-cost-and-security)
14. [What I learned](#14-what-i-learned)
15. [Next steps](#15-next-steps)

---

## 1. Goal
Run a small microservice (nginx) on Kubernetes, first on my laptop and then on Amazon EKS, and learn how a real cluster is built, used and removed.

| What I wanted to learn | Where it is covered |
|------------------------|---------------------|
| How Kubernetes works (control plane, nodes, pods) | [Architecture](#4-architecture) |
| Namespace, Deployment, ReplicaSet, Pod, Service | Phase A and Phase C |
| Create an EKS cluster with `eksctl` | Phase B and Phase C |
| Expose an app to the internet with a LoadBalancer | Phase B |
| Scale nodes and pods (node group, HPA) | Phase B |
| Install Argo CD (GitOps) | Phase C |
| Delete everything and check for leftover cost | Phase B and Phase C |

---

## 2. Results at a glance

| Phase | What I built | Result |
|-------|--------------|--------|
| **A** | Minikube cluster, namespace `dev`, Deployment `web` (2 replicas), Service `web` (ClusterIP) | 2 pods Running. Self-healing and scaling tested. nginx page returned through the Service |
| **B** | EKS cluster `devops-eks` (Kubernetes 1.36), managed node group (t3.small), Service type LoadBalancer, node scaling, HPA | nginx page opened from the internet through a load balancer. Cluster deleted and checked |
| **C** | New `devops-eks` cluster with 2 nodes in 2 zones, `nginx-deployment` + `nginx-service`, Argo CD v3.6.3 | 2 pods on 2 different nodes. Argo CD login page and empty Applications screen opened. Cluster deleted: `No clusters found` |

---

## 3. Tools used

| Tool | Version or detail | What it does here |
|------|-------------------|-------------------|
| Windows + WSL2 Ubuntu | VS Code terminal | Where all commands run |
| Docker | docker.io | Runs the Minikube cluster (Phase A) |
| Minikube | Docker driver | Local one-node Kubernetes cluster |
| kubectl | v1.37.2 | Talks to the Kubernetes API server |
| AWS CLI | 2.37.10 | Logs in to AWS and reads cluster data |
| eksctl | 0.232.0 | Creates and deletes EKS clusters and node groups |
| AWS CloudFormation | stacks made by eksctl | Builds the VPC, subnets, NAT gateway, IAM roles |
| Amazon EKS | Kubernetes 1.36, region ap-south-1 | Managed Kubernetes control plane |
| Amazon EC2 + Auto Scaling | t3.small nodes | Worker nodes in a managed node group |
| Classic Elastic Load Balancer | made by a Service of type LoadBalancer | Public address for the app (Phase B) |
| nginx | image `nginx:1.27` | The sample app |
| Argo CD | v3.6.3 | GitOps tool inside the cluster |
| Git + GitHub | one commit per file | Version control and notes |
| Jira | Epics KUBE-1, KUBE-12, KUBE-23 | One ticket per step |

---

## 4. Architecture

<p align="center">
  <img src="assets/architecture.svg" alt="Animated architecture of the EKS project" width="100%">
</p>

**How to read the picture**
- **eksctl** sends the cluster plan to **CloudFormation**. CloudFormation builds the VPC, subnets, internet gateway, NAT gateway, security groups and IAM roles, then the EKS control plane.
- **kubectl** talks to the **API server** in the control plane. AWS manages the control plane. I manage the worker nodes.
- The **managed node group** (an Auto Scaling Group) runs 2 t3.small nodes, one in each Availability Zone (`ap-south-1a` and `ap-south-1b`).
- The nodes sit in the **public subnets** and have public IPs. The private subnets and the NAT gateway are also created by eksctl.
- **kubelet** on each node reports to the control plane and starts the pods.
- **Phase B:** a Service of type LoadBalancer creates a load balancer. Traffic goes Internet → load balancer → Service → nginx pods.
- **Phase C:** Argo CD runs in the namespace `argocd` and is the tool that will deploy from the GitHub repo (GitOps).

### Kubernetes parts

| Control plane (managed by AWS in EKS) | Job |
|---------------------------------------|-----|
| API server | Receives every request |
| etcd | Stores the cluster data |
| Scheduler | Chooses a node for each pod |
| Controller manager | Keeps the actual state equal to the wanted state |

| Worker node | Job |
|-------------|-----|
| kubelet | Looks after the pods on the node |
| kube-proxy | Handles Service network rules |
| Container runtime | Runs the containers |

**Request flow:** kubectl → API server → etcd → controllers create the pod records → scheduler picks a node → kubelet asks the container runtime to start the containers.

### Kubernetes resources I used

| Resource | Meaning |
|----------|---------|
| Namespace | Separates resources in one cluster. It does not secure them by itself |
| Pod | Smallest unit that runs. Holds one or more containers |
| ReplicaSet | Keeps the wanted number of pods running |
| Deployment | Manages ReplicaSets and app updates |
| Service | Gives pods one stable address and finds them using labels |

`Deployment → ReplicaSet → Pods`. The Service sends traffic to the Pods.

### System pods on the EKS nodes

| Pod | Count | Job |
|-----|-------|-----|
| aws-node (vpc-cni) | 2 | Pod networking in the VPC |
| coredns | 2 | DNS names inside the cluster |
| kube-proxy | 2 | Service network rules |
| metrics-server | 2 | CPU and memory metrics (needed by HPA) |

---

## 5. Repository layout

```
k8s-microservices-eks/
├── README.md                   <- this portfolio
├── deployment.yaml             <- Deployment web (Phase A, B)
├── service.yaml                <- Service web, ClusterIP (Phase A)
├── service-loadbalancer.yaml   <- Service web, LoadBalancer (Phase B)
├── .gitignore                  <- blocks *.pem, *.key, .env, .aws/
├── assets/
│   ├── banner.svg
│   ├── architecture.svg
│   ├── flow-phase-a.svg
│   ├── flow-phase-b.svg
│   ├── flow-phase-c.svg
│   └── screenshots/            <- proof screenshots (account numbers hidden)
├── phase-b/                    <- notes 01 to 10 (KUBE-13 to KUBE-22)
└── phase-c/                    <- notes 01 to 09 (KUBE-24 to KUBE-32)
```

---

## 6. Before you start

> **Cost warning.** The EKS control plane, NAT gateway, EC2 nodes and load balancer all charge by the hour. Plan to delete everything on the same day.

> **Security rules I followed**
> - Use an IAM user (`eks-admin`), not the root login, for CLI work.
> - Enter keys only with `aws configure`. Never paste keys into chat, files or Git.
> - Keep `.pem` files in `~/.ssh`, never in the project folder.
> - Never show or share the Argo CD password.
> - Hide the AWS account number before publishing any screenshot.

Check your tools first:

```bash
aws --version
eksctl version
kubectl version --client
aws sts get-caller-identity
```

---

## 7. Phase A: Kubernetes on Minikube

<p align="center"><img src="assets/flow-phase-a.svg" alt="Phase A flow" width="100%"></p>

**Goal:** learn the basics on a local cluster before paying for EKS. **Tools:** WSL2 Ubuntu, Docker, kubectl, Minikube, nginx:1.27.

### Manifest files

`deployment.yaml`: 2 replicas, resource requests and limits, readiness probe.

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
```

`service.yaml`: one stable address for the pods.

```yaml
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

### Steps

**1. Install the tools**
```bash
sudo apt update && sudo apt install -y docker.io
sudo usermod -aG docker $USER && newgrp docker
sudo service docker start
# kubectl and minikube: install from the official download pages
docker --version
kubectl version --client
minikube version
```

**2. Start the cluster**
```bash
minikube start --driver=docker
```

**3. Check the cluster**
```bash
kubectl get node
kubectl get pods -n kube-system
```
Result: one node `minikube` in Ready state. The kube-system pods show the control plane parts.

**4. Create a namespace**
```bash
kubectl create namespace dev
```

**5. List namespaces**
```bash
kubectl get ns
```

**6. Create the Deployment file** (`deployment.yaml` above) and **7. the Service file** (`service.yaml` above).

**8. Apply both files**
```bash
kubectl apply -f deployment.yaml -f service.yaml
kubectl get pods -n dev
```
Result: 2 pods in Running state.

**9. Check the Service and Deployment**
```bash
kubectl get svc -n dev
kubectl get deploy -n dev
```

**10. Test self-healing**
```bash
kubectl delete pod <pod-name> -n dev
kubectl get pods -n dev
```
Result: a new pod was created within seconds. The count stayed at 2.

**11. Scale**
```bash
kubectl scale deploy web --replicas=4 -n dev
kubectl get pods -n dev
```
Result: 4 pods running. I then scaled back to 2.

**12. Debug**
```bash
kubectl describe pod <pod-name> -n dev
kubectl logs <pod-name> -n dev
```
Result: Events show Scheduled, Pulled, Created, Started. Logs show the readiness probe calling `/` every 10 seconds with status 200.

**13. Test the app**
```bash
kubectl port-forward svc/web 8080:80 -n dev &
curl -s localhost:8080 | head -n 5
kill %1
```
Result: the page "Welcome to nginx!" is returned through the Service.

**Clean up**
```bash
kubectl delete -f deployment.yaml -f service.yaml
minikube stop
# to remove the cluster fully: minikube delete
```

### Phase A: problems and fixes

| Problem | Cause | Fix |
|---------|-------|-----|
| `connection to the server 127.0.0.1 was refused` | Minikube stopped after the terminal closed | `sudo service docker start` then `minikube start --driver=docker` |
| `namespace "dev" already exists` | The namespace was already created | No fix needed |
| Readiness probe failed warning in events | Pod was still starting after a restart | Harmless. The pod became Ready |

---

## 8. Phase B: Running the app on Amazon EKS

<p align="center"><img src="assets/flow-phase-b.svg" alt="Phase B flow" width="100%"></p>

**Goal:** create a real EKS cluster with `eksctl`, run the same app, open it from the internet, scale it, then delete everything.
**Epic:** KUBE-12 (tasks KUBE-13 to KUBE-22) · **Cluster:** `devops-eks` · **Kubernetes:** 1.36 · **Region:** ap-south-1

### Step 1: AWS access (KUBE-13)
Why: eksctl and kubectl need a safe AWS login.

- Created the IAM user `eks-admin` in the AWS console (AdministratorAccess, lab account only) and made a CLI access key.
- The AWS CLI was already installed. If it is not:
```bash
sudo apt update
sudo apt install -y unzip curl
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip
sudo ./aws/install
aws --version
rm -rf aws awscliv2.zip
```
- Save the keys. Type them at the prompt. Never paste them anywhere else.
```bash
aws configure
# AWS Access Key ID: (type your key)
# AWS Secret Access Key: (type your secret)
# Default region name: ap-south-1
# Default output format: json
aws sts get-caller-identity
```
Result: the Arn ends with `user/eks-admin`.

### Step 2: Install eksctl (KUBE-14)
Why: eksctl builds the cluster for me through CloudFormation.
```bash
cd ~
ARCH=amd64
PLATFORM=$(uname -s)_$ARCH
curl -sLO "https://github.com/eksctl-io/eksctl/releases/latest/download/eksctl_$PLATFORM.tar.gz"
curl -sL "https://github.com/eksctl-io/eksctl/releases/latest/download/eksctl_checksums.txt" | grep $PLATFORM | sha256sum --check
tar -xzf eksctl_$PLATFORM.tar.gz -C /tmp && rm eksctl_$PLATFORM.tar.gz
sudo install -m 0755 /tmp/eksctl /usr/local/bin && rm /tmp/eksctl
eksctl version
kubectl version --client
```
Result: `eksctl_Linux_amd64.tar.gz: OK`, eksctl 0.232.0, kubectl v1.37.2.

### Step 3: Create the EC2 key pair (KUBE-15)
Why: the node group can use a key pair for SSH access.
```bash
cd ~
aws ec2 describe-key-pairs --key-names mykeypair1 --region ap-south-1
mkdir -p ~/.ssh
aws ec2 create-key-pair --key-name mykeypair1 --region ap-south-1 --query 'KeyMaterial' --output text > ~/.ssh/mykeypair1.pem
chmod 400 ~/.ssh/mykeypair1.pem
ls -l ~/.ssh/mykeypair1.pem
aws ec2 describe-key-pairs --key-names mykeypair1 --region ap-south-1
```
Result: the first check says `InvalidKeyPair.NotFound` (expected), then the key pair is created. The `.pem` file stays in `~/.ssh`, never in the project folder.

### Step 4: Create the EKS control plane (KUBE-16)
Why: the control plane comes first. This is where billing starts.
```bash
aws eks describe-cluster-versions --region ap-south-1 --query 'clusterVersions[].[clusterVersion,status]' --output table
eksctl create cluster --name devops-eks --region ap-south-1 --zones ap-south-1a,ap-south-1b --version 1.36 --without-nodegroup
aws eks describe-cluster --name devops-eks --region ap-south-1 --query cluster.version --output text
```
Result: cluster `devops-eks` is Active on version 1.36. I chose 1.36 because kubectl works within one minor version of the cluster (my kubectl is 1.37).

### Step 5: Create the node group (KUBE-17)
Why: pods need worker nodes to run.
```bash
eksctl get nodegroup --cluster devops-eks --region ap-south-1
eksctl create nodegroup --cluster devops-eks --region ap-south-1 --name devops-eks-nodegroup --node-type t3.small --managed --nodes 1 --nodes-min 1 --nodes-max 2 --ssh-access --ssh-public-key mykeypair1 --asg-access
eksctl get nodegroup --cluster devops-eks --region ap-south-1
```
| Option | Meaning |
|--------|---------|
| `--managed` | EKS managed node group |
| `--nodes 1 --nodes-min 1 --nodes-max 2` | Start with 1 node. Size limits 1 to 2 |
| `--ssh-access --ssh-public-key` | Allow SSH with the key pair |
| `--asg-access` | Permission an autoscaler needs to change the group size |

Result: node group `devops-eks-nodegroup` is ACTIVE.

### Step 6: Connect kubectl (KUBE-18)
```bash
kubectl get node
kubectl get node -o wide
aws eks update-kubeconfig --region ap-south-1 --name devops-eks
```
Result: 1 node Ready. eksctl had already written the kubeconfig. `update-kubeconfig` does the same and is useful on a new machine.

### Step 7: Review in the AWS console (KUBE-19)
I checked every piece that eksctl built: EKS cluster, node group, EC2 instances, Auto Scaling Group, CloudFormation stacks, VPC, subnets, route tables, internet gateway, NAT gateway, security groups, IAM roles and the add-ons (coredns, kube-proxy, vpc-cni, metrics-server).

### Step 8: Deploy the app with a LoadBalancer (KUBE-20)
`service-loadbalancer.yaml`:
```yaml
apiVersion: v1
kind: Service
metadata:
  name: web
  namespace: dev
spec:
  type: LoadBalancer
  selector:
    app: web
  ports:
  - port: 80
    targetPort: 80
```
```bash
kubectl create namespace dev
kubectl apply -f deployment.yaml -f service-loadbalancer.yaml
kubectl get pods -n dev -o wide
kubectl get svc -n dev
curl -s http://$(kubectl get svc web -n dev -o jsonpath='{.status.loadBalancer.ingress[0].hostname}') | head -n 5
kubectl get all -n dev
```
Result: AWS created a load balancer. The nginx page opened from the internet (browser and `curl`).

### Step 9: Scale nodes and pods (KUBE-21)
```bash
eksctl scale nodegroup --cluster devops-eks --name devops-eks-nodegroup --nodes 2 --nodes-min 1 --nodes-max 3 --region ap-south-1
eksctl get nodegroup --cluster devops-eks --region ap-south-1
kubectl get nodes

kubectl autoscale deploy web --cpu=70% --min=2 --max=10 -n dev
kubectl get hpa -n dev
```
Result: the node group went from 1 to 2 nodes (maximum 3), and the Auto Scaling Group and EC2 console showed 2 instances. The HPA was created for 2 to 10 pods at 70% CPU and showed `1%/70%`. I did not run a load test, so the pods stayed at 2.

> I ran the HPA with the older `--cpu-percent=70` flag. The CLI warned that it is deprecated and asked for `--cpu=70%`, so the command above uses the new form.

### Step 10: Cleanup (KUBE-22)
```bash
eksctl delete cluster --name devops-eks --region ap-south-1 --disable-nodegroup-eviction
```
The first delete stopped with `timed out waiting for nodegroup to be drained` because 2 system pods could not be evicted. Adding `--disable-nodegroup-eviction` fixed it. eksctl removed the load balancer, the node group stack and the cluster stack, then printed `all cluster resources were deleted` (about 10 minutes). I checked the console for leftovers.

### Phase B: problems and fixes

| Problem | Cause | Fix |
|---------|-------|-----|
| `dpkg was interrupted` during `apt` | An earlier install was cut off | `sudo dpkg --configure -a`, then `sudo apt update` |
| `Found preexisting AWS CLI installation` | AWS CLI was already there | Skip the install |
| `sha256sum ... sbom.json: No such file` | The checksum list has a second file I did not download | Harmless. The tar.gz showed `OK` |
| kubectl 1.37 vs cluster version | kubectl works within one minor version | Chose cluster version 1.36 |
| Console Nodes tab said `Unauthorized` | The console login had no EKS access entry | Added an access entry with `AmazonEKSAdminViewPolicy`. kubectl was never affected |
| `eksctl delete nodegroup --approve` failed | `--approve` needs a config file | Removed the flag |
| Node drain timed out during cleanup | 2 system pods could not be evicted | `--disable-nodegroup-eviction` on `delete cluster` |
| `--cpu-percent` is deprecated warning | Older flag name | Use `--cpu=70%` |

---

## 9. Phase C: Kubernetes resources and Argo CD on EKS

<p align="center"><img src="assets/flow-phase-c.svg" alt="Phase C flow" width="100%"></p>

**Goal (trainer assignment):** set up my own cluster, study Kubernetes architecture, learn Namespace, Service, Pod, Deployment and ReplicaSet, and install Argo CD.
**Epic:** KUBE-23 (tasks KUBE-24 to KUBE-32) · **Cluster:** new `devops-eks` on 1.36 · **Region:** ap-south-1

Differences from Phase B: this time I created **2 nodes at once**, used the plain names `nginx-deployment` and `nginx-service` (ClusterIP, no load balancer), and added **Argo CD**.

### Step 1: Prepare repository and plan (KUBE-24)
```bash
cd ~/projects/k8s-microservices-eks
pwd
ls
git status
mkdir -p phase-c
```
Result: on branch `main`, working tree clean.

### Step 2: Verify AWS login (KUBE-25)
```bash
aws sts get-caller-identity
```
Result: successful, using the `eks-admin` IAM user.

### Step 3: Verify tools (KUBE-26)
| Command | Output |
|---------|--------|
| `aws --version` | aws-cli/2.37.10 |
| `eksctl version` | 0.232.0 |
| `kubectl version --client` | v1.37.2 |
| `eksctl get cluster --region ap-south-1` | No clusters found |

### Step 4: Create the EKS cluster (KUBE-27)
Why: create the control plane first, without worker nodes.
```bash
eksctl create cluster --name devops-eks --region ap-south-1 --zones ap-south-1a,ap-south-1b --version 1.36 --without-nodegroup
eksctl get cluster --region ap-south-1
aws eks describe-cluster --name devops-eks --region ap-south-1 --query "cluster.[status,version]" --output text
```
| Option | Meaning |
|--------|---------|
| `--name` | Cluster name |
| `--region` | AWS region |
| `--zones` | Two Availability Zones |
| `--version` | Kubernetes version |
| `--without-nodegroup` | No worker nodes in this step |

Result: `EKS cluster "devops-eks" in "ap-south-1" region is ready`, then `ACTIVE 1.36`. It took about 10 minutes. CloudFormation stack: `eksctl-devops-eks-cluster`. Add-ons: vpc-cni, kube-proxy, coredns, metrics-server.

What eksctl built (checked in the console): VPC, 4 subnets (public and private in each zone), internet gateway, 1 NAT gateway, route tables, security groups, and IAM roles.

### Step 5: Add worker nodes (KUBE-28)
Why: pods need nodes. A t3.small allows about 11 pods, so I used 2 nodes.
```bash
eksctl create nodegroup --cluster devops-eks --region ap-south-1 --name devops-eks-nodegroup --node-type t3.small --managed --nodes 2 --nodes-min 1 --nodes-max 2
kubectl get nodes
kubectl get pods -n kube-system
```
| Option | Meaning |
|--------|---------|
| `--node-type t3.small` | 2 vCPU and 2 GB memory |
| `--managed` | EKS managed node group |
| `--nodes 2` | Start with 2 nodes |
| `--nodes-min 1 --nodes-max 2` | Size limits |

Result: about 3.5 minutes. 2 nodes Ready (v1.36.5-eks-9adbfea), one in each zone. 8 system pods Running with 0 restarts.

### Step 6: Kubernetes resources and tests (KUBE-29)

**Namespace**
```bash
kubectl create namespace dev
kubectl get namespaces
```

**Deployment**
```bash
kubectl create deployment nginx-deployment --image=nginx:1.27 --replicas=2 --port=80 -n dev
kubectl rollout status deployment/nginx-deployment -n dev
kubectl get deployment,replicaset,pods -n dev -o wide
```
Result: Deployment 2/2, one ReplicaSet, 2 pods Running on 2 different nodes.

**Service**
```bash
kubectl expose deployment nginx-deployment --name=nginx-service --type=ClusterIP --port=80 --target-port=80 -n dev
kubectl get service -n dev
kubectl get endpointslices -n dev
```
Result: `nginx-service`, ClusterIP, 80/TCP. The EndpointSlice lists the 2 pod IPs. `port` is the Service port. `targetPort` is the app port in the pod.

**Test from inside the cluster**
```bash
kubectl run curl-client --image=curlimages/curl --restart=Never --rm -i -n dev --command -- curl -sS http://nginx-service
```
Result: `Welcome to nginx!`. The temporary pod was deleted afterwards.

**Test from the browser** (a ClusterIP Service has no public URL, so I used port forwarding)
```bash
kubectl port-forward service/nginx-service 8081:80 -n dev
```
Result: `http://localhost:8081` showed `Welcome to nginx!`. Stop with `Ctrl+C`.

**Self-healing**
```bash
kubectl get pods -n dev
kubectl delete pod <pod-name> -n dev
kubectl get pods -n dev
```
Result: I deleted the pod ending in `jnzfz`. The ReplicaSet created a new pod ending in `d7rhk` within seconds.

**Scaling**
```bash
kubectl scale deployment nginx-deployment --replicas=3 -n dev
kubectl get pods -n dev
kubectl scale deployment nginx-deployment --replicas=2 -n dev
kubectl get deployment,replicaset,pods,service -n dev
```
Result: 3 pods Running, then back to 2. Final: Deployment 2/2, ReplicaSet 2, `nginx-service` present.

**View in the AWS console:** EKS → `devops-eks` → Resources (Deployments, ReplicaSets, Pods, Namespaces, Services, EndpointSlices). Nodes are under the Compute tab.

### Step 7: Install Argo CD (KUBE-30)
Argo CD is a GitOps tool that runs inside Kubernetes. It compares the files in Git with the cluster and helps keep them the same.
```bash
kubectl get nodes
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl get pods -n argocd
kubectl get services -n argocd
```
| Option | Meaning |
|--------|---------|
| `--server-side` | The API server handles the apply. Needed for large Argo CD definitions |
| `--force-conflicts` | Takes control of conflicting fields. Can overwrite changes on an existing setup |
| `-f` | File or URL to apply |

Result: 7 pods Running (1/1) with 0 restarts, 9 services (all ClusterIP). `argocd-server` uses ports 80 and 443.

| Component | Job |
|-----------|-----|
| argocd-server | Web UI and API |
| argocd-repo-server | Reads Git and prepares Kubernetes files |
| argocd-application-controller | Compares and syncs applications |
| argocd-applicationset-controller | Creates applications from templates |
| argocd-redis | Cache |
| argocd-dex-server | External login |
| argocd-notifications-controller | Notifications |

> The `stable` install file was used for practice. For production, use a fixed version.

### Step 8: Open the Argo CD UI (KUBE-31)
Why: `argocd-server` is ClusterIP, so I used port forwarding.

Terminal 1:
```bash
kubectl port-forward service/argocd-server -n argocd 8080:443
```
Terminal 2 (first password; read it on screen, **never screenshot or share it**):
```bash
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d; echo
```
After changing the password and logging in again, delete the first secret:
```bash
kubectl -n argocd delete secret argocd-initial-admin-secret
```
Result: opened `https://localhost:8080`, logged in as `admin` (Argo CD v3.6.3). The Applications screen said "No applications available to you just yet". The browser certificate warning is expected because the certificate is self-signed.

### Step 9: Delete the cluster and check AWS (KUBE-32)
Why: stop the charges.
```bash
kubectl get services -A
eksctl delete cluster --name devops-eks --region ap-south-1 --disable-nodegroup-eviction --wait
eksctl get cluster --region ap-south-1
```
| Option | Meaning |
|--------|---------|
| `--disable-nodegroup-eviction` | Skips safe pod eviction. Used for this practice cluster. Not for casual use in production |
| `--wait` | Waits until deletion is finished |

Result: eksctl deleted the node group stack, then the cluster stack (about 12 minutes).
```
all cluster resources were deleted
No clusters found
```
Console check was clean: EKS, CloudFormation, EC2 instances, Auto Scaling Groups, load balancers, volumes, NAT gateways, Elastic IPs and VPCs.

### Phase C: problems and fixes

| Problem or message | Meaning and fix |
|--------------------|-----------------|
| Warning about vpc-cni permissions because OIDC is disabled | Harmless. Cluster creation completed and the system pods ran |
| `created 0 nodegroup(s)` | A later line showed that 1 managed node group was created |
| `couldn't attach to pod/curl-client, falling back to streaming logs` | Harmless. The container finished before the terminal attached. The test still worked |
| `Handling connection for 8081` | Normal while port forwarding. Stop with `Ctrl+C` |
| Console showed `Error loading resources` and `Data unavailable` | The console login had no EKS access entry. Added one (view policy), then the data showed |
| One Argo CD pod showed `0/1` at first | It was still starting. It became `1/1` |
| Browser said "Your connection is not private" for `localhost:8080` | Self-signed certificate. Expected for this local setup |

---

## 10. Problems I hit and how I fixed them

The most useful lessons, in one place:

| # | Where | Problem | Fix |
|---|-------|---------|-----|
| 1 | A | Minikube refused connections after the terminal closed | Start Docker, then `minikube start --driver=docker` |
| 2 | A | First `git push` failed: password login not supported | Use a Personal Access Token and `git config --global credential.helper store` |
| 3 | B | `dpkg was interrupted` | `sudo dpkg --configure -a` |
| 4 | B | Console showed `Unauthorized` / no data | Create an EKS access entry for the console login (`AmazonEKSAdminViewPolicy`) |
| 5 | B | Cluster delete timed out while draining nodes | Add `--disable-nodegroup-eviction` |
| 6 | B | `--cpu-percent` deprecated | Use `--cpu=70%` |
| 7 | C | `Error loading resources` in the console | Same fix as problem 4 |
| 8 | C | Browser certificate warning on Argo CD | Expected for a self-signed local setup |

---

## 11. Screenshots

All screenshots have the AWS account number, public IPs, load balancer address and personal email hidden. No keys or passwords are shown. Files are in `assets/screenshots/`.

| | | |
|---|---|---|
| ![Minikube node and pods](assets/screenshots/a-01-minikube-node-ready.png) <br> **A:** Minikube node Ready | ![Self-healing](assets/screenshots/a-02-self-healing.png) <br> **A:** Self-healing | ![Port-forward test](assets/screenshots/a-03-nginx-port-forward.png) <br> **A:** nginx through the Service |
| ![eksctl create cluster](assets/screenshots/b-01-create-cluster.png) <br> **B:** `eksctl create cluster` | ![Cluster active](assets/screenshots/b-02-cluster-active.png) <br> **B:** Cluster Active in the console | ![Node group](assets/screenshots/b-03-node-group.png) <br> **B:** Node group and ASG |
| ![LoadBalancer deploy](assets/screenshots/b-04-loadbalancer-deploy.png) <br> **B:** LoadBalancer Service | ![nginx in browser](assets/screenshots/b-05-nginx-browser.png) <br> **B:** nginx from the internet | ![HPA](assets/screenshots/b-06-hpa.png) <br> **B:** Scale nodes and HPA |
| ![Delete cluster](assets/screenshots/b-07-delete-cluster.png) <br> **B:** Cluster deleted | ![CloudFormation stacks](assets/screenshots/c-01-cloudformation-stacks.png) <br> **C:** Two CloudFormation stacks | ![VPC and subnets](assets/screenshots/c-02-vpc-subnets.png) <br> **C:** VPC and subnets |
| ![Nodes in 2 zones](assets/screenshots/c-03-two-nodes.png) <br> **C:** 2 nodes in 2 zones | ![Resources chain](assets/screenshots/c-04-resources-chain.png) <br> **C:** Deployment, ReplicaSet, Pods, Service | ![Self-heal and scale](assets/screenshots/c-05-self-heal-scale.png) <br> **C:** Self-healing and scaling |
| ![In-cluster curl](assets/screenshots/c-06-incluster-curl.png) <br> **C:** In-cluster `curl` | ![Access entry fix](assets/screenshots/c-07-access-entry-fix.png) <br> **C:** Console access entry fix | ![Console resources](assets/screenshots/c-08-console-resources.png) <br> **C:** Console Resources view |
| ![Argo CD install](assets/screenshots/c-09-argocd-install.png) <br> **C:** Argo CD pods and services | ![Argo CD login](assets/screenshots/c-10-argocd-login.png) <br> **C:** Argo CD login page | ![Argo CD UI](assets/screenshots/c-11-argocd-ui.png) <br> **C:** Argo CD UI v3.6.3 |
| ![Cleanup](assets/screenshots/c-12-cleanup.png) <br> **C:** Cluster deleted, `No clusters found` | | |

---

## 12. Jira and Git workflow

Every step has a Jira ticket. In Phase B and Phase C each notes file has its own commit with a clear message, for example `docs: add Argo CD installation notes (KUBE-30)`.

| Epic | Phase | Tasks |
|------|-------|-------|
| KUBE-1 | A: Minikube | KUBE-2 to KUBE-11 |
| KUBE-12 | B: EKS | KUBE-13 to KUBE-22 |
| KUBE-23 | C: Resources and Argo CD | KUBE-24 to KUBE-32 |

Phase B notes live in `phase-b/` (01 to 10) and Phase C notes in `phase-c/` (01 to 09). Last Phase C commits:

| Commit | File | Jira |
|--------|------|------|
| `3d2b071` | `phase-c/06-k8s-resources.md` | KUBE-29 |
| `eac2e3a` | `phase-c/07-argocd-install.md` | KUBE-30 |
| `2fc1bf9` | `phase-c/08-argocd-ui.md` | KUBE-31 |
| `e70a7a8` | `phase-c/09-cleanup.md` | KUBE-32 |

Typical commit routine:
```bash
git status
git add phase-c/07-argocd-install.md
git commit -m "docs: add Argo CD installation notes (KUBE-30)"
git push
git status
```

---

## 13. Cost and security

**Cost**
- The EKS control plane, NAT gateway, EC2 nodes and load balancer charge every hour. I deleted both clusters the same day and checked for leftovers (EKS, CloudFormation, EC2, Auto Scaling Groups, load balancers, volumes, NAT gateways, Elastic IPs, VPCs).
- Delete a LoadBalancer Service before deleting a cluster so the load balancer does not stay behind.

**Security**
- IAM user `eks-admin` for the CLI, not the root login.
- Keys only in `~/.aws/credentials`. One key appeared on screen once, so I rotated it and deleted the old one.
- `.gitignore` blocks `*.pem`, `*.key`, `.env` and `.aws/`.
- The `.pem` file lives in `~/.ssh` with `chmod 400`.
- The Argo CD first password is never stored. I changed it and deleted `argocd-initial-admin-secret`.
- Screenshots have account numbers, IPs and emails hidden.

---

## 14. What I learned
- Docker builds and runs containers. Kubernetes manages them.
- A Deployment keeps the right number of pods. A ReplicaSet replaces a deleted pod. A Service gives pods one stable address.
- Requests are used for scheduling. Limits cap usage. A readiness probe keeps traffic away until the pod is ready.
- In EKS, AWS manages the control plane. I manage the worker nodes. eksctl builds the VPC, subnets, NAT gateway and IAM roles with CloudFormation.
- A Service of type LoadBalancer creates an AWS load balancer. A ClusterIP Service works only inside the cluster. Port forwarding is good for testing from a laptop.
- HPA scales pods and needs metrics-server and CPU requests. A node group scale changes the number of nodes.
- The CLI login and the console login are different. Each needs its own access to see resources in the cluster.
- Argo CD installs as pods and services in its own namespace and is ready for GitOps.
- Delete paid resources after practice and check for leftovers. Never store keys or passwords in Git, chat or screenshots.

---

## 15. Next steps
Work planned with my trainer:
- Rolling update and rollback
- Blue-green deployment
- Write the Deployment and Service files from memory
- Deploy an app through Argo CD from this repo
- Create an EKS cluster from the AWS console
- Create the same EKS cluster with **Terraform** (new GitHub repo), then Terraform **modules**
- Add a **CI/CD pipeline**

---

<p align="center">
  Built by <b>Jhansi Bukke</b> · <a href="https://github.com/Jhansi-112/k8s-microservices-eks">github.com/Jhansi-112/k8s-microservices-eks</a>
</p>
