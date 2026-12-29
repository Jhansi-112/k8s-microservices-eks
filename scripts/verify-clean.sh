#!/usr/bin/env bash
# Check for paid resources left behind. Counts for NAT, load balancers and
# Elastic IPs are for the whole region, so compare them with what you had before.
set -uo pipefail

CLUSTER="${CLUSTER:-devops-eks}"
REGION="${REGION:-ap-south-1}"
left=0

check() {
  local name="$1" value="$2"
  if [ -z "$value" ] || [ "$value" = "0" ] || [ "$value" = "None" ]; then
    echo "OK    $name"
  else
    echo "LEFT  $name: $value"
    left=1
  fi
}

check "EKS clusters" "$(aws eks list-clusters --region "$REGION" --query 'length(clusters)' --output text)"
check "CloudFormation stacks (eksctl-$CLUSTER)" "$(aws cloudformation list-stacks --region "$REGION" \
  --stack-status-filter CREATE_COMPLETE UPDATE_COMPLETE CREATE_IN_PROGRESS DELETE_IN_PROGRESS DELETE_FAILED \
  --query "length(StackSummaries[?starts_with(StackName,'eksctl-$CLUSTER')])" --output text)"
check "Cluster EC2 instances" "$(aws ec2 describe-instances --region "$REGION" \
  --filters "Name=tag:alpha.eksctl.io/cluster-name,Values=$CLUSTER" "Name=instance-state-name,Values=pending,running" \
  --query 'length(Reservations[].Instances[])' --output text)"
check "Classic load balancers" "$(aws elb describe-load-balancers --region "$REGION" --query 'length(LoadBalancerDescriptions)' --output text)"
check "ALB or NLB" "$(aws elbv2 describe-load-balancers --region "$REGION" --query 'length(LoadBalancers)' --output text)"
check "NAT gateways" "$(aws ec2 describe-nat-gateways --region "$REGION" --filter Name=state,Values=pending,available --query 'length(NatGateways)' --output text)"
check "Elastic IPs" "$(aws ec2 describe-addresses --region "$REGION" --query 'length(Addresses)' --output text)"
check "Unattached volumes" "$(aws ec2 describe-volumes --region "$REGION" --filters Name=status,Values=available --query 'length(Volumes)' --output text)"

if [ "$left" -eq 0 ]; then
  echo "Clean."
else
  echo "Something is left. Check the console before you stop."
  exit 1
fi
