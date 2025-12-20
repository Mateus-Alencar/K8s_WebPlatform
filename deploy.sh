yamlweb-server#!/usr/bin/env bash
set -euo pipefail

NAMESPACE=web-server

echo "Criando namespace $NAMESPACE (se não existir)"
kubectl apply -f namespace.yaml

echo "Aplicando ConfigMap....."
kubectl apply -f configmap-index.yaml

echo "Aplicando Secret....."
kubectl apply -f secret-app.yaml

echo "Aplicando Deployment....."
kubectl apply -f deployment-nginx.yaml

echo "Aplicando Service ClusterIP....."
kubectl apply -f service-clusterip.yaml


echo "Aguardando rollout do deployment....."
kubectl rollout status deployment/web-nginx -n $NAMESPACE

echo "Recursos aplicados com sucesso no namespace $NAMESPACE."
kubectl get all -n $NAMESPACE