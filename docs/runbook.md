# Runbook: problems I hit

| # | Where | Symptom | Cause | Fix |
|---|---|---|---|---|
| 1 | Minikube | `connection refused` from `kubectl` | Docker stopped after the terminal closed | `sudo service docker start`, then `minikube start --driver=docker` |
| 2 | Git | `Password authentication is not supported` on `git push` | GitHub no longer accepts passwords | Use a Personal Access Token and `git config --global credential.helper store` |
| 3 | Ubuntu | `dpkg was interrupted` | An install was stopped half way | `sudo dpkg --configure -a` |
| 4 | AWS console | `Data unavailable`, banner "Your current IAM principal doesn't have access to Kubernetes objects" | The console login had no EKS access entry | Create an access entry for it with `AmazonEKSAdminViewPolicy` |
| 5 | eksctl | `timed out waiting for nodegroup to be drained` on delete | 2 pods could not be evicted | `eksctl delete cluster ... --disable-nodegroup-eviction` |
| 6 | kubectl | `--cpu-percent is deprecated` | Old flag | `kubectl autoscale deploy web --cpu=70% --min=2 --max=10 -n dev` |
| 7 | kubectl | `couldn't attach to pod/curl-client, falling back to streaming logs` | Short-lived pod | Harmless. The output still comes back |
| 8 | Browser | Certificate warning on `https://localhost:8080` | Argo CD uses a self-signed certificate | Expected for a local port-forward. Continue |
| 9 | eksctl | Warning about OIDC for the vpc-cni add-on | No IAM role for service accounts is set | Harmless here. Pod Identity or IRSA is the next step |
| 10 | AWS CLI | `InvalidKeyPair.NotFound` | The key pair did not exist yet | Create it, then check again |

## First checks when a pod is not Ready

```bash
kubectl get pods -n dev -o wide
kubectl describe pod <pod> -n dev      # read the Events at the bottom
kubectl logs <pod> -n dev
kubectl get endpointslices -n dev      # does the Service have pod IPs?
kubectl get nodes                      # are the nodes Ready?
```
