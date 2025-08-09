# Log:Metrics - Система обработки логов и метрик

Система для сбора, обработки и анализа логов и метрик на базе Kubernetes (Minikube).

## Архитектура

Система состоит из следующих компонентов:

- **Kafka + Zookeeper** - брокер сообщений для потоковой обработки
- **Elasticsearch** - хранение и поиск логов
- **VictoriaMetrics** - хранение метрик
- **ClickHouse** - аналитическая база данных для трейсов
- **Cassandra** - распределенное хранение данных
- **Go сервисы** - сборщики логов и метрик

## Требования

- Minikube
- Helm 3
- Docker
- kubectl

## Установка

### 1. Запуск Minikube

```bash
minikube start --cpus=4 --memory=8192 --disk-size=50g
minikube addons enable ingress
minikube addons enable storage-provisioner
```

### 2. Сборка Docker образов

```bash
# Сборка log-collector
cd go-services/log-collector
docker build -t log-collector:latest .
minikube image load log-collector:latest

# Сборка metrics-collector
cd ../metrics-collector
docker build -t metrics-collector:latest .
minikube image load metrics-collector:latest
```

### 3. Развертывание системы

```bash
# Установка зависимостей
cd charts
helm dependency update logmetrics-system

# Развертывание всей системы
helm install logmetrics-system ./logmetrics-system

# Или развертывание по частям:
helm install zookeeper ./zookeeper
helm install kafka ./kafka
helm install elasticsearch ./elasticsearch
helm install victoriametrics ./victoriametrics
helm install clickhouse ./clickhouse
helm install cassandra ./cassandra
helm install go-services ./go-services
```

## Использование

### Отправка логов

```bash
curl -X POST http://log-collector-service:8080/collect \
  -H "Content-Type: application/json" \
  -d '{
    "level": "INFO",
    "message": "Test log message",
    "source": "test-app",
    "labels": {"env": "dev"}
  }'
```

### Отправка метрик

```bash
curl -X POST http://metrics-collector-service:8081/collect \
  -H "Content-Type: application/json" \
  -d '{
    "name": "http_requests_total",
    "value": 42,
    "type": "counter",
    "source": "web-server",
    "labels": {"method": "GET", "status": "200"}
  }'
```

## Мониторинг

### Проверка статуса подов

```bash
kubectl get pods
kubectl get services
```

### Логи сервисов

```bash
kubectl logs -l app=log-collector
kubectl logs -l app=metrics-collector
```

## Конфигурация

Основные настройки находятся в файлах `values.yaml` каждого чарта. Для продакшена рекомендуется:

- Увеличить ресурсы (CPU, память)
- Настроить persistent volumes
- Включить security features
- Настроить мониторинг и алертинг

## Разработка

### Добавление нового сервиса

1. Создать Go сервис в `go-services/`
2. Добавить Dockerfile
3. Создать Helm чарт в `charts/`
4. Обновить зависимости в главном чарте

### Локальная разработка

```bash
# Запуск Minikube
minikube start

# Настройка Docker environment
eval $(minikube docker-env)

# Сборка и загрузка образов
docker build -t your-service:latest .
minikube image load your-service:latest
``` 