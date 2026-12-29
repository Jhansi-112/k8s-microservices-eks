# Cost and cleanup

## What is billed by the hour

| Resource | Created by |
|---|---|
| EKS control plane | `eksctl create cluster` |
| NAT gateway (and its Elastic IP) | `eksctl` network |
| EC2 worker nodes | node group |
| Classic load balancer | Service of type LoadBalancer |

Check current prices on the AWS pricing pages before you build.

## Rules I follow

1. Build and delete on the same day.
2. Delete Services first, so AWS removes the load balancer.
3. Always run the leftover check.

## Teardown

```bash
make destroy         # delete Services, delete the cluster, run the check
make verify-clean    # run the check again at any time
```

Cluster delete takes about 10 to 12 minutes. The check looks for: EKS clusters, `eksctl` CloudFormation stacks, cluster EC2 instances, load balancers, NAT gateways, Elastic IPs and unattached volumes. The NAT, load balancer and Elastic IP counts are for the whole region, so compare them with what you had before.

I also looked in the console at: EKS, CloudFormation, EC2, Auto Scaling, load balancers, volumes, NAT gateways, Elastic IPs and VPCs.
