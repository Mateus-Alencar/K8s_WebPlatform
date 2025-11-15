#!/usr/bin/env bash
set -euo pipefail

NAMESPACE=aula-k8s

echo "Deletando namespace $NAMESPACE (isso removerá todos os recursos dentro dele)..."
kubectl delete namespace $NAMESPACE --ignore-not-found

echo "Limpeza solicitada executada."