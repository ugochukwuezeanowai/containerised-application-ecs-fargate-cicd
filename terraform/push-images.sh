#!/bin/bash
# Builds both images from ../app and pushes them to ECR as :latest.
# Run this once, before the first "terraform apply" of the ECS services.
set -e
REGION=ca-central-1
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
REGISTRY=$ACCOUNT.dkr.ecr.$REGION.amazonaws.com
aws ecr get-login-password --region $REGION | docker login --username AWS --password-stdin $REGISTRY
for svc in product cart; do
  docker build -t $REGISTRY/shop-$svc:latest ../app/$svc
  docker push $REGISTRY/shop-$svc:latest
done
echo "Images pushed."
