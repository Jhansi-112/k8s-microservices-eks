# Phase A: Kubernetes on Minikube

[Back to the README](../README.md)

Lab journal. Each step has the command, what it does, the result and a screenshot.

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

### A1 · Install the tools


**Why:** Docker runs the Minikube cluster. kubectl and Minikube are the two tools I use every day.

**Command**
```bash
sudo apt update && sudo apt install -y docker.io
sudo usermod -aG docker $USER && newgrp docker
sudo service docker start
docker --version
kubectl version --client
minikube version
```

**What it does**

| Part | Meaning |
|---|---|
| `apt install docker.io` | Installs Docker |
| `usermod -aG docker $USER` | Lets my user run docker without sudo |
| `service docker start` | Starts the Docker service in WSL2 |
| `--version / version --client` | Checks each tool is installed |

**Expected result:** Docker, kubectl v1.37.2 and Minikube v1.39.0 print their versions.

![Tool versions in WSL2 (other folder names hidden)](evidence/a-01-tools-installed.jpg)


### A2 · Start the cluster


**Why:** I need a cluster to learn on. Minikube makes a one-node cluster inside Docker.

**Command**
```bash
minikube start --driver=docker
kubectl get node
kubectl get pods -n kube-system
```

**What it does**

| Part | Meaning |
|---|---|
| `minikube start` | Creates and starts the cluster |
| `--driver=docker` | Runs the node as a Docker container |
| `get node` | Lists the nodes and their state |
| `get pods -n kube-system` | Shows the control plane pods in the `kube-system` namespace |

**Expected result:** One node `minikube` in Ready state, and the kube-system pods Running.

![Minikube started, node Ready](evidence/a-02-minikube-start.jpg)


### A3 · Create the namespace


**Why:** A namespace keeps my app apart from the system pods.

**Command**
```bash
kubectl create namespace dev
kubectl get ns
cat deployment.yaml
```

**What it does**

| Part | Meaning |
|---|---|
| `create namespace dev` | Makes the namespace `dev` |
| `get ns` | Lists all namespaces |
| `cat deployment.yaml` | Shows the file I will apply next |

**Expected result:** `dev` is listed as Active.

![Namespace dev and deployment.yaml](evidence/a-03-namespace-and-manifests.jpg)


### A4 · Apply the files and check the pods


**Why:** `apply` tells Kubernetes the state I want: 2 nginx pods and one Service.

**Command**
```bash
kubectl apply -f deployment.yaml -f service.yaml
kubectl get pods -n dev
kubectl get svc,deploy -n dev
```

**What it does**

| Part | Meaning |
|---|---|
| `apply -f` | Creates or updates what is in the file |
| `-n dev` | Works in namespace `dev` |
| `get svc,deploy` | Lists Services and Deployments together |

**Expected result:** 2 pods go from ContainerCreating to Running. Deployment 2/2. Service `web` has a ClusterIP.

![Apply and pods Running](evidence/a-04-apply-and-pods.jpg)


### A5 · Test self-healing and scaling


**Why:** A Deployment should keep the wanted number of pods, and I should be able to change that number.

**Command**
```bash
kubectl delete pod <pod-name> -n dev
kubectl get pods -n dev
kubectl scale deploy web --replicas=4 -n dev
kubectl get pods -n dev
```

**What it does**

| Part | Meaning |
|---|---|
| `delete pod` | Removes one pod on purpose |
| `scale --replicas=4` | Changes the wanted pod count to 4 |

**Expected result:** A new pod appears in seconds, so the count stays 2. After scaling, 4 pods run.

![Delete a pod, then scale to 4](evidence/a-05-self-healing-and-scaling.jpg)


### A6 · Debug with describe and logs


**Why:** These are the first two commands to use when something is wrong.

**Command**
```bash
kubectl describe pod <pod-name> -n dev
kubectl logs <pod-name> -n dev
```

**What it does**

| Part | Meaning |
|---|---|
| `describe pod` | Shows details and the Events list |
| `logs` | Shows what the container printed |

**Expected result:** Events show Scheduled, Pulled, Created, Started. Logs show the readiness probe calling `/` with status 200.

![Events and logs](evidence/a-06-events-and-logs.jpg)


### A7 · Test the app through the Service


**Why:** A ClusterIP Service has no public address. Port-forward opens a tunnel from my laptop.

**Command**
```bash
kubectl port-forward svc/web 8080:80 -n dev &
curl -s localhost:8080 | head -n 5
kill %1
kubectl scale deploy web --replicas=2 -n dev
```

**What it does**

| Part | Meaning |
|---|---|
| `port-forward svc/web 8080:80` | Laptop port 8080 goes to Service port 80 |
| `&` | Runs it in the background |
| `curl -s localhost:8080` | Calls the app |
| `kill %1` | Stops the tunnel |

**Expected result:** The page `Welcome to nginx!` comes back. Replicas are back to 2.

![Port-forward and curl](evidence/a-07-port-forward-test.jpg)

**Problem in Phase A:** the cluster refused connections after I closed the terminal, because Docker and Minikube had stopped.

![Docker and Minikube had stopped](evidence/a-08-problem-minikube-stopped.jpg)

**Fix:** `sudo service docker start`, then `minikube start --driver=docker`.
