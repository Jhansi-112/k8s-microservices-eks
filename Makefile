CLUSTER ?= devops-eks
REGION  ?= ap-south-1
NS      ?= dev
export CLUSTER REGION NS

.DEFAULT_GOAL := help
.PHONY: help check plan cluster kubeconfig deploy expose test status argocd argocd-ui argocd-app lint destroy verify-clean

help: ## Show this list
	@grep -E '^[a-zA-Z_-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*## "}; {printf "  %-14s %s\n", $$1, $$2}'

check: ## Check tools and the AWS identity
	aws sts get-caller-identity --query Arn --output text
	eksctl version
	kubectl version --client

plan: ## Dry run of the cluster config (no cost)
	eksctl create cluster -f eks/cluster.yaml --dry-run

cluster: ## Create the EKS cluster and node group (billing starts)
	eksctl create cluster -f eks/cluster.yaml

kubeconfig: ## Point kubectl at the cluster
	aws eks update-kubeconfig --name $(CLUSTER) --region $(REGION)

deploy: ## Deploy namespace, Deployment and ClusterIP Service
	kubectl apply -k k8s/base
	kubectl rollout status deployment/web -n $(NS) --timeout=120s

expose: ## Deploy with the LoadBalancer Service and HPA
	kubectl apply -k k8s/overlays/eks
	kubectl get svc web -n $(NS)

test: ## Smoke test from inside the cluster
	./scripts/smoke-test.sh

status: ## Nodes, pods, services and HPA
	kubectl get nodes
	kubectl get pods,svc,hpa -n $(NS) -o wide

argocd: ## Install Argo CD
	kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
	kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
	kubectl get pods -n argocd

argocd-ui: ## Open the Argo CD UI at https://localhost:8080
	kubectl port-forward service/argocd-server -n argocd 8080:443

argocd-app: ## Create the Argo CD Application
	kubectl apply -f argocd/application.yaml

lint: ## Check manifests and scripts (same as CI)
	for f in scripts/*.sh; do bash -n "$$f"; done
	kubectl kustomize k8s/overlays/eks | kubeconform -strict -summary -ignore-missing-schemas

destroy: ## Delete everything, then check for leftovers
	./scripts/destroy.sh

verify-clean: ## Check AWS for leftovers
	./scripts/verify-clean.sh
