#!/bin/bash

echo "🧹 Очистка Log:Metrics системы..."

# Удаление Helm релиза
if helm list | grep -q "logmetrics-system"; then
    echo "🗑️  Удаление Helm релиза..."
    helm uninstall logmetrics-system
else
    echo "✅ Helm релиз не найден"
fi

# Агрессивная очистка Kubernetes ресурсов
echo "🧹 Очистка Kubernetes ресурсов..."
kubectl delete all --all --ignore-not-found=true 2>/dev/null || true
kubectl delete pvc --all --ignore-not-found=true 2>/dev/null || true
kubectl delete pv --all --ignore-not-found=true 2>/dev/null || true
kubectl delete configmap --all --ignore-not-found=true 2>/dev/null || true
kubectl delete secret --all --ignore-not-found=true 2>/dev/null || true
kubectl delete ingress --all --ignore-not-found=true 2>/dev/null || true
kubectl delete daemonset --all --ignore-not-found=true 2>/dev/null || true
kubectl delete job --all --ignore-not-found=true 2>/dev/null || true
kubectl delete cronjob --all --ignore-not-found=true 2>/dev/null || true

# Остановка Minikube
echo "🛑 Остановка Minikube..."
minikube stop

# Полная очистка кластера (опционально)
read -p "Полностью удалить Minikube кластер? (y/N): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo "🗑️  Полное удаление Minikube кластера..."
    minikube delete
    echo "✅ Minikube кластер полностью удален"
else
    echo "✅ Minikube кластер сохранен"
fi

# Очистка Docker образов (опционально)
read -p "Удалить Docker образы? (y/N): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo "🗑️  Удаление Docker образов..."
    docker rmi log-collector:latest metrics-collector:latest receiver:latest processor:latest 2>/dev/null || true
fi

echo "✅ Очистка завершена!"