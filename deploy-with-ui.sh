#!/bin/bash

set -e

echo "🚀 Запуск Log:Metrics системы с UI и Grafana на Minikube..."

# Проверка зависимостей
echo "📋 Проверка зависимостей..."
command -v minikube >/dev/null 2>&1 || { echo "❌ minikube не установлен"; exit 1; }
command -v helm >/dev/null 2>&1 || { echo "❌ helm не установлен"; exit 1; }
command -v docker >/dev/null 2>&1 || { echo "❌ docker не установлен"; exit 1; }

# Запуск Minikube если не запущен
if ! minikube status | grep -q "Running"; then
    echo "🔧 Запуск Minikube..."
    minikube start --cpus=4 --memory=7000 --disk-size=50g
else
    echo "✅ Minikube уже запущен"
fi

# Включение аддонов
echo "🔌 Включение аддонов Minikube..."
minikube addons enable storage-provisioner

# Настройка Docker environment
echo "🐳 Настройка Docker environment..."
eval $(minikube docker-env)

# Сборка Docker образов
echo "🔨 Сборка Docker образов..."

echo "  - Сборка log-collector..."
cd go-services/log-collector
docker build -t log-collector:latest .
docker save log-collector:latest | (eval $(minikube docker-env) && docker load)
cd ../..

echo "  - Сборка metrics-collector..."
cd go-services/metrics-collector
docker build -t metrics-collector:latest .
docker save metrics-collector:latest | (eval $(minikube docker-env) && docker load)
cd ../..

echo "  - Сборка receiver..."
cd go-services/receiver
docker build -t receiver:latest .
docker save receiver:latest | (eval $(minikube docker-env) && docker load)
cd ../..

echo "  - Сборка processor..."
cd go-services/processor
docker build -t processor:latest .
docker save processor:latest | (eval $(minikube docker-env) && docker load)
cd ../..

# Проверка существующего релиза
echo "📋 Проверка существующих релизов..."
if helm list | grep -q "logmetrics-system"; then
    echo "🔄 Обновление существующего релиза..."
    helm upgrade logmetrics-system ./charts/logmetrics-system --wait --timeout=15m
else
    echo "🆕 Установка нового релиза..."
    helm install logmetrics-system ./charts/logmetrics-system --wait --timeout=15m
fi

# Ожидание готовности подов
echo "⏳ Ожидание готовности подов..."
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=zookeeper --timeout=300s
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=kafka --timeout=300s
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=elasticsearch --timeout=300s
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=victoriametrics --timeout=300s
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=clickhouse --timeout=300s
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=cassandra --timeout=300s
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=log-collector --timeout=300s
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=metrics-collector --timeout=300s
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=receiver --timeout=300s
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=processor --timeout=300s
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=grafana --timeout=300s
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=logs-ui --timeout=300s

# Вывод информации о системе
echo "✅ Система успешно развернута!"
echo ""
echo "📊 Статус подов:"
kubectl get pods

echo ""
echo "🌐 Сервисы:"
kubectl get services

echo ""
echo "🔗 Доступ к сервисам:"
echo "  - Log Collector: $(minikube service log-collector-service --url)"
echo "  - Metrics Collector: $(minikube service metrics-collector-service --url)"
echo "  - Receiver: $(minikube service receiver-service --url)"
echo "  - Processor: $(minikube service processor-service --url)"
echo "  - Elasticsearch: $(minikube service elasticsearch --url)"
echo "  - VictoriaMetrics: $(minikube service victoriametrics --url)"
echo "  - ClickHouse: $(minikube service clickhouse --url)"
echo "  - Cassandra: $(minikube service cassandra --url)"
echo "  - Grafana: $(minikube service grafana --url)"
echo "  - Logs UI: $(minikube service logs-ui --url)"

echo ""
echo "🎯 Веб-интерфейсы:"
echo "  - Grafana Dashboard: http://$(minikube ip):$(kubectl get service grafana -o jsonpath='{.spec.ports[0].nodePort}')"
echo "    Логин: admin / admin"
echo "  - Logs Viewer: http://$(minikube ip):$(kubectl get service logs-ui -o jsonpath='{.spec.ports[0].nodePort}')"

echo ""
echo "📝 Для тестирования отправьте логи:"
echo "curl -X POST \$(minikube service log-collector-service --url)/collect \\"
echo "  -H 'Content-Type: application/json' \\"
echo "  -d '{\"level\": \"INFO\", \"message\": \"Test log\", \"source\": \"test\"}'"

echo ""
echo "📊 Для тестирования отправьте метрики:"
echo "curl -X POST \$(minikube service metrics-collector-service --url)/collect \\"
echo "  -H 'Content-Type: application/json' \\"
echo "  -d '{\"name\": \"test_metric\", \"value\": 42, \"type\": \"counter\", \"source\": \"test\"}'"

echo ""
echo "🔧 Настройка Grafana:"
echo "1. Откройте Grafana в браузере"
echo "2. Добавьте VictoriaMetrics как источник данных: http://victoriametrics:8428"
echo "3. Создайте дашборд для метрик"

echo ""
echo "🛑 Для остановки системы выполните:"
echo "helm uninstall logmetrics-system"
echo "minikube stop" 