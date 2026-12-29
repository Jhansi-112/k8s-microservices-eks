# Phase C: Resources and Argo CD on EKS

[Back to the README](../README.md)

Lab journal. Each step has the command, what it does, the result and a screenshot.

**Goal (trainer assignment):** my own cluster, study the architecture, learn Namespace, Service, Pod, Deployment and ReplicaSet, and install Argo CD.
**Jira:** KUBE-23 (KUBE-24 to KUBE-32) · New cluster `devops-eks` · 2 nodes made at once · plain names `nginx-deployment` and `nginx-service`.

### Before the cluster (KUBE-24 to KUBE-26)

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

### C1 · Create the cluster (KUBE-27)


**Why:** A fresh cluster for the trainer's tasks.

**Command**
```bash
eksctl get cluster --region ap-south-1
eksctl create cluster --name devops-eks --region ap-south-1 --zones ap-south-1a,ap-south-1b --version 1.36 --without-nodegroup
aws eks describe-cluster --name devops-eks --region ap-south-1 --query "cluster.[status,version]" --output text
```

**What it does**

| Part | Meaning |
|---|---|
| `get cluster` | First shows `No clusters found` |
| `create cluster` | Same options as Phase B |
| `describe-cluster --query` | Prints status and version only |

**Expected result:** About 10 minutes, then `ACTIVE 1.36`. Add-ons: vpc-cni, kube-proxy, coredns, metrics-server.

![eksctl create cluster](evidence/c-01-create-cluster-log.jpg)


### C2 · What eksctl built


CloudFormation made 2 stacks (cluster and node group). The cluster stack has 26 resources. The network is one VPC, 4 subnets, an internet gateway, 1 NAT gateway and route tables.

![2 CloudFormation stacks, CREATE_COMPLETE](evidence/c-02-cloudformation-stacks.jpg)

![Cluster stack resources](evidence/c-03-cloudformation-resources.jpg)

![VPC](evidence/c-04-vpc.jpg)

![Subnets](evidence/c-05-subnets.jpg)

![Internet gateway](evidence/c-06-internet-gateway.jpg)

![NAT gateway](evidence/c-07-nat-gateway.jpg)

![Route tables](evidence/c-08-route-tables.jpg)


### C3 · Add 2 worker nodes (KUBE-28)


**Why:** A t3.small allows about 11 pods, so I used 2 nodes.

**Command**
```bash
eksctl create nodegroup --cluster devops-eks --region ap-south-1 --name devops-eks-nodegroup --node-type t3.small --managed --nodes 2 --nodes-min 1 --nodes-max 2
kubectl get nodes
kubectl get pods -n kube-system
```

**What it does**

| Part | Meaning |
|---|---|
| `--nodes 2` | Start with 2 nodes at once (Phase B started with 1) |
| `get pods -n kube-system` | Shows the system pods |

**Expected result:** About 3.5 minutes. 2 nodes Ready (v1.36.5), one per zone. 8 system pods Running.

![Node group created, nodes Ready](evidence/c-09-create-node-group.jpg)

![Nodes and node group in the console](evidence/c-10-console-compute.jpg)


### C4 · Namespace and Deployment (KUBE-29)


**Why:** The Deployment makes the ReplicaSet and the pods.

**Command**
```bash
kubectl create namespace dev
kubectl create deployment nginx-deployment --image=nginx:1.27 --replicas=2 --port=80 -n dev
kubectl rollout status deployment/nginx-deployment -n dev
kubectl get deployment,replicaset,pods -n dev -o wide
```

**What it does**

| Part | Meaning |
|---|---|
| `create deployment` | Makes a Deployment without a YAML file |
| `--replicas=2` | 2 pods |
| `rollout status` | Waits until the pods are ready |

**Expected result:** Deployment 2/2, one ReplicaSet, 2 pods on 2 different nodes.

![Namespace, Deployment, ReplicaSet and pods](evidence/c-11-namespace-and-deployment.jpg)


### C5 · Service and in-cluster test


**Why:** The pods need one stable address.

**Command**
```bash
kubectl expose deployment nginx-deployment --name=nginx-service --type=ClusterIP --port=80 --target-port=80 -n dev
kubectl get service -n dev
kubectl get endpointslices -n dev
kubectl run curl-client --image=curlimages/curl --restart=Never --rm -i -n dev --command -- curl -sS http://nginx-service
```

**What it does**

| Part | Meaning |
|---|---|
| `expose` | Makes a Service for the Deployment |
| `--port=80` | The Service port |
| `--target-port=80` | The port inside the pod |
| `get endpointslices` | Lists the pod IPs behind the Service |
| `run curl-client --rm` | Starts a temporary pod, runs curl, then deletes the pod |

**Expected result:** The EndpointSlice lists 2 pod IPs. The temporary pod prints `Welcome to nginx!`.

![Service, EndpointSlice and curl from inside](evidence/c-12-service-endpoints-curl.jpg)


### C6 · Test in the browser


**Why:** A ClusterIP Service has no public address, so I used port forwarding.

**Command**
```bash
kubectl port-forward service/nginx-service 8081:80 -n dev
```

**What it does**

| Part | Meaning |
|---|---|
| `8081:80` | Laptop port 8081 goes to Service port 80 |

**Expected result:** `http://localhost:8081` shows `Welcome to nginx!`. Stop with `Ctrl+C`.

![nginx at http://localhost:8081](evidence/c-13-port-forward-browser.jpg)


### C7 · Self-healing and scaling


**Why:** The same tests as Phase A, now on EKS.

**Command**
```bash
kubectl delete pod <pod-name> -n dev
kubectl scale deployment nginx-deployment --replicas=3 -n dev
kubectl scale deployment nginx-deployment --replicas=2 -n dev
kubectl get deployment,replicaset,pods,service -n dev
```

**What it does**

| Part | Meaning |
|---|---|
| `delete pod` | I removed the pod ending `jnzfz` |
| `scale` | 3 pods, then back to 2 |

**Expected result:** The ReplicaSet made a new pod ending `d7rhk` within seconds. Final: Deployment 2/2.

![Self-healing and scaling](evidence/c-14-self-healing-and-scaling.jpg)


### C8 · See the resources in the AWS console


**Why:** to view Deployments, Pods and Services in the console.
At first the console said `Error loading resources`. The console login had no EKS access entry (kubectl was never affected). I added an access entry with `AmazonEKSAdminViewPolicy`.

![Access entry with view policy added (ARNs hidden)](evidence/c-15-access-entry-fix.jpg)

![Namespaces visible in the console](evidence/c-16-console-namespaces.jpg)


### C9 · Install Argo CD (KUBE-30)


**Why:** Argo CD is a GitOps tool. It compares Git with the cluster and keeps them the same.

**Command**
```bash
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl get pods -n argocd
kubectl get services -n argocd
```

**What it does**

| Part | Meaning |
|---|---|
| `--server-side` | The API server does the apply. Needed for large Argo CD files |
| `--force-conflicts` | Takes control of conflicting fields |
| `-f <url>` | Applies the file from GitHub |

**Expected result:** 7 pods Running (1/1), 0 restarts, 9 services (all ClusterIP). `argocd-server` is the web UI and API. `argocd-repo-server` reads Git. `argocd-application-controller` compares and syncs. The others are redis, dex, notifications and applicationset.

![Install Argo CD](evidence/c-17-argocd-install.jpg)

![Argo CD pods and services](evidence/c-18-argocd-pods-services.jpg)

![Argo CD pods in the console](evidence/c-19-argocd-pods-console.jpg)


### C10 · Open the Argo CD UI (KUBE-31)


**Why:** `argocd-server` is ClusterIP, so I used port forwarding again.

**Command**
```bash
kubectl port-forward service/argocd-server -n argocd 8080:443
```

**What it does**

| Part | Meaning |
|---|---|
| `8080:443` | Laptop port 8080 goes to the HTTPS port 443 |

**Expected result:** At `https://localhost:8080` the browser warns about the certificate because it is self-signed (expected). The login page opens, and after login the page says no applications yet. The first admin password is never shown here. I changed it and deleted `argocd-initial-admin-secret`.

![Self-signed certificate warning](evidence/c-20-argocd-certificate-warning.jpg)

![Argo CD login page](evidence/c-21-argocd-login.jpg)

![Argo CD v3.6.3, no applications yet](evidence/c-22-argocd-ui.jpg)


### C11 · Delete the cluster (KUBE-32)


**Why:** Stop the charges the same day.

**Command**
```bash
eksctl delete cluster --name devops-eks --region ap-south-1 --disable-nodegroup-eviction --wait
eksctl get cluster --region ap-south-1
```

**What it does**

| Part | Meaning |
|---|---|
| `--wait` | Waits until deletion is finished (about 12 minutes) |
| `get cluster` | Confirms nothing is left |

**Expected result:** `all cluster resources were deleted` and `No clusters found`. I also checked EKS, CloudFormation, EC2, Auto Scaling, load balancers, volumes, NAT gateways, Elastic IPs and VPCs in the console.

![Cluster deleted](evidence/c-23-cleanup-delete-cluster.jpg)
