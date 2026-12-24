#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="al8pj7"

kubectl apply -f namespace.yaml
kubectl apply -f nginx-configmap.yaml -f nginx-html-configmap.yaml
kubectl apply -f python-backend-deployment.yaml
kubectl apply -f nginx-deployment.yaml
kubectl apply -f load-generator-deployment.yaml
kubectl apply -f hpa.yaml

kubectl rollout status deployment/python-backend -n "$NAMESPACE" --timeout=180s
kubectl rollout status deployment/nginx-frontend -n "$NAMESPACE" --timeout=180s
kubectl rollout status deployment/python-load-generator -n "$NAMESPACE" --timeout=180s

kubectl get all,hpa,cm,endpoints -n "$NAMESPACE"
