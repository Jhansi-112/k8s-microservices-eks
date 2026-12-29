# Phase B: Amazon EKS with a load balancer

[Back to the README](../README.md)

Lab journal. Each step has the command, what it does, the result and a screenshot.

**Goal:** build a real EKS cluster with `eksctl`, open the app from the internet, scale it, then delete it.
**Cluster:** `devops-eks` · **Kubernetes:** 1.36 · **Region:** ap-south-1 · **Jira:** KUBE-12 (KUBE-13 to KUBE-22)

### B1 · AWS access (KUBE-13)


**Why:** eksctl and kubectl need a safe AWS login. I use an IAM user, not the root login.

**Command**
```bash
aws configure
aws sts get-caller-identity
```

**What it does**

| Part | Meaning |
|---|---|
| `aws configure` | Asks for the access key, secret key, region (`ap-south-1`) and output (`json`). I type them at the prompt and never paste them anywhere |
| `sts get-caller-identity` | Shows which AWS user I am |

**Expected result:** The Arn ends with `user/eks-admin`.

![IAM user eks-admin created (account number hidden)](evidence/b-01-iam-user.jpg)


### B2 · Install eksctl (KUBE-14)


**Why:** eksctl builds the whole cluster through CloudFormation.

**Command**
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

**What it does**

| Part | Meaning |
|---|---|
| `PLATFORM=$(uname -s)_$ARCH` | Builds the file name, for example `Linux_amd64` |
| `sha256sum --check` | Checks the download is not damaged |
| `tar -xzf` | Unpacks the program |
| `sudo install ... /usr/local/bin` | Puts it in my PATH |

**Expected result:** `eksctl_Linux_amd64.tar.gz: OK` and eksctl 0.232.0.

![eksctl installed](evidence/b-02-eksctl-install.jpg)


### B3 · Create the EC2 key pair (KUBE-15)


**Why:** The node group can use a key pair for SSH access.

**Command**
```bash
aws ec2 describe-key-pairs --key-names mykeypair1 --region ap-south-1
mkdir -p ~/.ssh
aws ec2 create-key-pair --key-name mykeypair1 --region ap-south-1 --query 'KeyMaterial' --output text > ~/.ssh/mykeypair1.pem
chmod 400 ~/.ssh/mykeypair1.pem
```

**What it does**

| Part | Meaning |
|---|---|
| `describe-key-pairs` | Checks if the key already exists |
| `create-key-pair ... > ~/.ssh/mykeypair1.pem` | Creates it and saves the private key to a file |
| `chmod 400` | Only I can read the file |

**Expected result:** The first check says `InvalidKeyPair.NotFound` (expected). Then the key pair is created. The `.pem` stays in `~/.ssh`, never in the project folder.

![Key pair created (fingerprint hidden)](evidence/b-03-key-pair.jpg)


### B4 · Create the EKS control plane (KUBE-16)


**Why:** The control plane comes first. Billing starts here.

**Command**
```bash
eksctl create cluster --name devops-eks --region ap-south-1 --zones ap-south-1a,ap-south-1b --version 1.36 --without-nodegroup
aws eks describe-cluster --name devops-eks --region ap-south-1 --query cluster.version --output text
```

**What it does**

| Part | Meaning |
|---|---|
| `--name devops-eks` | Cluster name |
| `--zones` | Two Availability Zones |
| `--version 1.36` | Kubernetes version. kubectl works within one minor version, and mine is 1.37 |
| `--without-nodegroup` | No worker nodes yet |

**Expected result:** `EKS cluster "devops-eks" in "ap-south-1" region is ready`, then version 1.36 and Active in the console.

![eksctl: cluster is ready](evidence/b-04-create-cluster-log.jpg)

![Cluster check and version 1.36](evidence/b-05-cluster-check.jpg)

![Cluster Active in the AWS console](evidence/b-06-console-cluster-active.jpg)


### B5 · Create the node group (KUBE-17)


**Why:** Pods need worker nodes to run.

**Command**
```bash
eksctl create nodegroup --cluster devops-eks --region ap-south-1 --name devops-eks-nodegroup --node-type t3.small --managed --nodes 1 --nodes-min 1 --nodes-max 2 --ssh-access --ssh-public-key mykeypair1 --asg-access
```

**What it does**

| Part | Meaning |
|---|---|
| `--node-type t3.small` | 2 vCPU, 2 GB memory |
| `--managed` | EKS managed node group |
| `--nodes 1 --nodes-min 1 --nodes-max 2` | Start with 1 node. Limits 1 to 2 |
| `--ssh-access --ssh-public-key` | SSH with my key pair |
| `--asg-access` | Lets an autoscaler change the group size |

**Expected result:** Node group `devops-eks-nodegroup` is ACTIVE.

![Node group created](evidence/b-07-create-node-group.jpg)


### B6 · Connect kubectl (KUBE-18)


**Why:** kubectl must point at the new cluster.

**Command**
```bash
eksctl get nodegroup --cluster devops-eks --region ap-south-1
kubectl get node -o wide
aws eks update-kubeconfig --region ap-south-1 --name devops-eks
```

**What it does**

| Part | Meaning |
|---|---|
| `get node -o wide` | Shows node IPs and OS |
| `update-kubeconfig` | Writes the cluster login into `~/.kube/config`. eksctl already did this, but it is useful on a new machine |

**Expected result:** Node group ACTIVE, 1 node Ready.

![Node group, node and kubeconfig (public IP hidden)](evidence/b-08-nodes-and-kubeconfig.jpg)


### B7 · Deploy with a LoadBalancer (KUBE-20)


**Why:** I want to open the app from the internet.

**Command**
```bash
kubectl create namespace dev
kubectl apply -f deployment.yaml -f service-loadbalancer.yaml
kubectl get pods -n dev -o wide
kubectl get svc -n dev
```

**What it does**

| Part | Meaning |
|---|---|
| `service-loadbalancer.yaml` | The same Service as Phase A, but `type: LoadBalancer` |
| `get pods -o wide` | Shows which node each pod is on |
| `get svc` | Shows the EXTERNAL-IP (the load balancer address) |

**Expected result:** AWS makes a classic load balancer. The nginx page opens in a browser. In the console, both nodes are In-service behind it.

![LoadBalancer Service created (address hidden)](evidence/b-09-loadbalancer-deploy.jpg)

![nginx opened from the internet (address hidden)](evidence/b-10-nginx-in-browser.jpg)

![Load balancer in the AWS console](evidence/b-11-load-balancer-console.jpg)

![Both nodes In-service](evidence/b-12-load-balancer-targets.jpg)


### B8 · Scale nodes and pods (KUBE-21)


**Why:** Nodes and pods are scaled in two different ways.

**Command**
```bash
eksctl scale nodegroup --cluster devops-eks --name devops-eks-nodegroup --nodes 2 --nodes-min 1 --nodes-max 3 --region ap-south-1
kubectl get nodes
kubectl autoscale deploy web --cpu=70% --min=2 --max=10 -n dev
kubectl get hpa -n dev
```

**What it does**

| Part | Meaning |
|---|---|
| `eksctl scale nodegroup` | Changes the number of EC2 nodes |
| `autoscale deploy` | Creates an HPA that changes the number of pods |
| `--cpu=70% --min=2 --max=10` | Add pods when CPU is above 70%. Stay between 2 and 10 pods |

**Expected result:** Node group goes from 1 to 2 nodes (2 EC2 instances). The HPA shows `1%/70%`. I did not run a load test. The older `--cpu-percent` flag gave a deprecation warning, so I used `--cpu=70%`.

![Scale the node group](evidence/b-13-scale-node-group.jpg)

![2 nodes, HPA and all resources (address hidden)](evidence/b-14-hpa-and-nodes.jpg)

![2 EC2 instances in the console](evidence/b-15-two-ec2-instances.jpg)


### B9 · Delete everything (KUBE-22)


**Why:** The control plane, NAT gateway, nodes and load balancer charge by the hour.

**Command**
```bash
eksctl delete cluster --name devops-eks --region ap-south-1 --disable-nodegroup-eviction
```

**What it does**

| Part | Meaning |
|---|---|
| `delete cluster` | Removes the node group, then the cluster, through CloudFormation |
| `--disable-nodegroup-eviction` | Skips the pod drain. The first try timed out because 2 system pods could not be evicted |

**Expected result:** `all cluster resources were deleted`.

![Drain error, then the cluster is deleted](evidence/b-16-cleanup-delete-cluster.jpg)
