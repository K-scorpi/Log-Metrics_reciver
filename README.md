# Log:Metrics - Система обработки логов и метрик

Полноценная система для сбора, обработки и анализа логов и метрик на базе Kubernetes (Minikube) с использованием современных технологий.

## 🏗️ Архитектура системы

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Log Sources   │    │  Metrics Apps   │    │   Fluent Bit    │
│   (Applications)│    │   (Services)     │    │  (DaemonSet)    │
└─────────┬───────┘    └─────────┬───────┘    └─────────┬───────┘
          │                      │                      │
          ▼                      ▼                      ▼
┌─────────────────────────────────────────────────────────────────┐
│                    Kafka + Zookeeper                           │
│                    (Message Broker)                            │
└─────────────────────┬───────────────────────────────────────────┘
                      │
          ┌───────────┼───────────┐
          ▼           ▼           ▼
┌─────────────┐ ┌─────────────┐ ┌─────────────┐
│Log Collector│ │Log Receiver │ │Log Processor│
│  (HTTP API) │ │(Kafka→ES)   │ │(Kafka→VM)  │
└─────────────┘ └─────────────┘ └─────────────┘
                      │               │
                      ▼               ▼
              ┌─────────────┐ ┌─────────────┐
              │Elasticsearch│ │VictoriaMetrics│
              │  (Logs)     │ │ (Metrics)   │
              └─────────────┘ └─────────────┘
                      │               │
                      ▼               ▼
              ┌─────────────┐ ┌─────────────┐
              │  ClickHouse │ │  Cassandra │
              │ (Analytics) │ │ (Storage)  │
              └─────────────┘ └─────────────┘
```

## 🚀 Компоненты системы

### 📊 База данных и хранилища
- **Kafka + Zookeeper** - брокер сообщений для потоковой обработки
- **Elasticsearch** - хранение и поиск логов с полнотекстовым поиском
- **VictoriaMetrics** - высокопроизводительное хранение метрик
- **ClickHouse** - аналитическая база данных для трейсов и аналитики
- **Cassandra** - распределенное хранение данных с высокой доступностью

### 🔧 Go микросервисы
- **log-collector** (порт 8080) - HTTP API для приема логов
- **metrics-collector** (порт 8081) - HTTP API для приема метрик
- **receiver** (порт 8082) - получение сообщений из Kafka и сохранение в Elasticsearch
- **processor** (порт 8083) - обработка логов и извлечение метрик

### 📝 Сбор логов
- **Fluent Bit** - сбор логов с узлов Kubernetes и отправка в Kafka

## 📋 Требования

- **Minikube** - локальный Kubernetes кластер
- **Helm 3** - менеджер пакетов для Kubernetes
- **Docker** - для сборки образов
- **kubectl** - для управления кластером
- **Go 1.21+** - для сборки сервисов

## 🛠️ Установка и запуск

### 1. Быстрый запуск (рекомендуется)

```bash
# Клонирование репозитория
git clone <repository-url>
cd Log:Metrics

# Создание недостающих файлов
./create_missing_files.sh

# Полный запуск системы
./deploy.sh
```

### 2. Пошаговый запуск

```bash
# Запуск Minikube
minikube start --cpus=4 --memory=8192 --disk-size=50g

# Включение аддонов
minikube addons enable ingress
minikube addons enable storage-provisioner

# Настройка Docker environment
eval $(minikube docker-env)

# Сборка Docker образов
cd go-services/log-collector && docker build -t log-collector:latest .
cd ../metrics-collector && docker build -t metrics-collector:latest .
cd ../receiver && docker build -t receiver:latest .
cd ../processor && docker build -t processor:latest .
cd ../..

# Загрузка образов в Minikube
minikube image load log-collector:latest
minikube image load metrics-collector:latest
minikube image load receiver:latest
minikube image load processor:latest

# Развертывание системы
cd charts
helm dependency update logmetrics-system
helm install logmetrics-system ./logmetrics-system --wait --timeout=10m
cd ..
```

## 🧪 Тестирование системы

### Отправка логов

```bash
# Получение URL сервиса
LOG_COLLECTOR_URL=$(minikube service log-collector-service --url)

# Отправка тестового лога
curl -X POST $LOG_COLLECTOR_URL/collect \
  -H "Content-Type: application/json" \
  -d '{
    "level": "INFO",
    "message": "Test log message from application",
    "source": "test-app",
    "labels": {"env": "dev", "version": "1.0.0"}
  }'
```

### Отправка метрик

```bash
# Получение URL сервиса
METRICS_COLLECTOR_URL=$(minikube service metrics-collector-service --url)

# Отправка тестовой метрики
curl -X POST $METRICS_COLLECTOR_URL/collect \
  -H "Content-Type: application/json" \
  -d '{
    "name": "http_requests_total",
    "value": 42,
    "type": "counter",
    "source": "web-server",
    "labels": {"method": "GET", "status": "200", "endpoint": "/api/users"}
  }'
```

### Проверка здоровья сервисов

```bash
# Проверка всех сервисов
kubectl get pods
kubectl get services

# Проверка логов
kubectl logs -l app=log-collector
kubectl logs -l app=metrics-collector
kubectl logs -l app=receiver
kubectl logs -l app=processor

# Проверка метрик processor'а
PROCESSOR_URL=$(minikube service processor-service --url)
curl $PROCESSOR_URL/metrics
```

## 📊 Мониторинг и доступ

### Веб-интерфейсы

```bash
# Elasticsearch (логи)
minikube service elasticsearch --url

# VictoriaMetrics (метрики)
minikube service victoriametrics --url

# ClickHouse (аналитика)
minikube service clickhouse --url

# Cassandra (данные)
minikube service cassandra --url
```

### Полезные команды

```bash
# Статус системы
kubectl get all

# Логи конкретного пода
kubectl logs <pod-name>

# Подключение к поду
kubectl exec -it <pod-name> -- /bin/sh

# Описание ресурса
kubectl describe <resource-type> <resource-name>
```

## 🔧 Конфигурация

### Основные настройки

Основные настройки находятся в файлах `values.yaml` каждого чарта:

- **Ресурсы** - CPU и память для каждого сервиса
- **Персистентность** - размеры дисков для хранения данных
- **Репликация** - количество реплик для отказоустойчивости
- **Сетевые настройки** - порты и типы сервисов

### Переменные окружения

```bash
# Kafka
KAFKA_BROKERS=kafka-0.kafka.default.svc.cluster.local:9092
KAFKA_TOPIC=logs

# Elasticsearch
ELASTICSEARCH_URL=http://elasticsearch:9200
ELASTICSEARCH_INDEX=logs

# Порты сервисов
PORT=8080  # log-collector
PORT=8081  # metrics-collector
PORT=8082  # receiver
PORT=8083  # processor
```

## 🚀 Разработка

### Добавление нового сервиса

1. **Создать Go сервис** в `go-services/`
2. **Добавить Dockerfile** с многоэтапной сборкой
3. **Создать Helm чарт** в `charts/`
4. **Обновить зависимости** в главном чарте
5. **Добавить в скрипт развертывания**

### Локальная разработка

```bash
# Запуск Minikube
minikube start

# Настройка Docker environment
eval $(minikube docker-env)

# Сборка и загрузка образов
docker build -t your-service:latest .
minikube image load your-service:latest

# Тестирование
kubectl apply -f k8s/your-service.yaml
```

### Структура проекта

```
Log:Metrics/
├── charts/                    # Helm чарты
│   ├── logmetrics-system/    # Главный чарт
│   ├── kafka/               # Kafka + Zookeeper
│   ├── elasticsearch/       # Elasticsearch
│   ├── victoriametrics/     # VictoriaMetrics
│   ├── clickhouse/          # ClickHouse
│   ├── cassandra/           # Cassandra
│   ├── go-services/         # Go микросервисы
│   ├── fluent-bit/          # Fluent Bit
│   └── log-receiver/        # Log receiver
├── go-services/              # Go микросервисы
│   ├── log-collector/       # Сборщик логов
│   ├── metrics-collector/   # Сборщик метрик
│   ├── receiver/            # Получатель логов
│   └── processor/           # Обработчик логов
├── deploy.sh                 # Скрипт развертывания
├── create_missing_files.sh   # Создание недостающих файлов
└── README.md                 # Документация
```

## 🛑 Остановка системы

```bash
# Удаление Helm релиза
helm uninstall logmetrics-system

# Остановка Minikube
minikube stop

# Полная очистка (опционально)
minikube delete
```

## 🔍 Troubleshooting

### Частые проблемы

1. **Поды не запускаются**
   ```bash
   kubectl describe pod <pod-name>
   kubectl logs <pod-name>
   ```

2. **Проблемы с образами**
   ```bash
   # Проверка образов в Minikube
   minikube image ls
   
   # Пересборка и загрузка
   docker build -t service:latest .
   minikube image load service:latest
   ```

3. **Проблемы с зависимостями**
   ```bash
   cd charts
   helm dependency update logmetrics-system
   ```

4. **Недостаточно ресурсов**
   ```bash
   # Увеличить ресурсы Minikube
   minikube stop
   minikube start --cpus=6 --memory=12288 --disk-size=100g
   ```

### Логи и отладка

```bash
# Логи всех подов
kubectl logs -l app=log-collector --tail=100 -f

# События кластера
kubectl get events --sort-by='.lastTimestamp'

# Статус ресурсов
kubectl get all -o wide
```

## 📈 Производительность

### Рекомендуемые настройки для продакшена

- **Minikube**: `--cpus=8 --memory=16384 --disk-size=100g`
- **Kafka**: 3 реплики, 2Gi памяти
- **Elasticsearch**: 3 реплики, 4Gi памяти
- **VictoriaMetrics**: 2 реплики, 2Gi памяти
- **ClickHouse**: 2 реплики, 4Gi памяти
- **Cassandra**: 3 реплики, 4Gi памяти

### Мониторинг производительности

```bash
# Использование ресурсов
kubectl top pods
kubectl top nodes

# Метрики кластера
kubectl get --raw /metrics | grep -E "(kubelet|kube_proxy)"
```

## 🤝 Вклад в проект

1. Fork репозитория
2. Создание feature branch
3. Внесение изменений
4. Тестирование
5. Создание Pull Request

## 📄 Лицензия

MIT License - см. файл LICENSE для деталей.

## 🆘 Поддержка

- **Issues**: GitHub Issues
- **Discussions**: GitHub Discussions
- **Wiki**: GitHub Wiki

---

**Log:Metrics** - современная система для обработки логов и метрик в Kubernetes! 🚀 