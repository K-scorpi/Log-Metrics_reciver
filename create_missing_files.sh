#!/bin/bash

# Создание недостающих файлов для Helm чартов

echo "Создание недостающих файлов для Helm чартов..."

# VictoriaMetrics
cat > charts/victoriametrics/templates/deployment.yaml << 'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ include "victoriametrics.fullname" . }}
  labels:
    {{- include "victoriametrics.labels" . | nindent 4 }}
spec:
  replicas: {{ .Values.replicaCount }}
  selector:
    matchLabels:
      {{- include "victoriametrics.selectorLabels" . | nindent 6 }}
  template:
    metadata:
      labels:
        {{- include "victoriametrics.selectorLabels" . | nindent 8 }}
    spec:
      containers:
        - name: {{ .Chart.Name }}
          image: "{{ .Values.image.repository }}:{{ .Values.image.tag }}"
          imagePullPolicy: {{ .Values.image.pullPolicy }}
          ports:
            - name: http
              containerPort: {{ .Values.config.httpPort }}
              protocol: TCP
          args:
            - -httpListenAddr=:{{ .Values.config.httpPort }}
            - -maxHourlySeries={{ .Values.config.maxHourlySeries }}
            - -maxDailySeries={{ .Values.config.maxDailySeries }}
            - -retentionPeriod={{ .Values.config.retentionPeriod }}
          resources:
            {{- toYaml .Values.resources | nindent 12 }}
          volumeMounts:
            - name: data
              mountPath: /storage
      volumes:
        - name: data
          persistentVolumeClaim:
            claimName: {{ include "victoriametrics.fullname" . }}-data
EOF

cat > charts/victoriametrics/templates/service.yaml << 'EOF'
apiVersion: v1
kind: Service
metadata:
  name: {{ include "victoriametrics.fullname" . }}
  labels:
    {{- include "victoriametrics.labels" . | nindent 4 }}
spec:
  type: {{ .Values.service.type }}
  ports:
    - port: {{ .Values.service.port }}
      targetPort: http
      protocol: TCP
      name: http
  selector:
    {{- include "victoriametrics.selectorLabels" . | nindent 4 }}
EOF

cat > charts/victoriametrics/templates/pvc.yaml << 'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: {{ include "victoriametrics.fullname" . }}-data
  labels:
    {{- include "victoriametrics.labels" . | nindent 4 }}
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: {{ .Values.persistence.size }}
  storageClassName: {{ .Values.persistence.storageClass }}
EOF

# ClickHouse
cat > charts/clickhouse/templates/_helpers.tpl << 'EOF'
{{/*
Expand the name of the chart.
*/}}
{{- define "clickhouse.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
*/}}
{{- define "clickhouse.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "clickhouse.labels" -}}
helm.sh/chart: {{ include "clickhouse.chart" . }}
{{ include "clickhouse.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "clickhouse.selectorLabels" -}}
app.kubernetes.io/name: {{ include "clickhouse.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "clickhouse.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}
EOF

cat > charts/clickhouse/templates/deployment.yaml << 'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ include "clickhouse.fullname" . }}
  labels:
    {{- include "clickhouse.labels" . | nindent 4 }}
spec:
  replicas: {{ .Values.replicaCount }}
  selector:
    matchLabels:
      {{- include "clickhouse.selectorLabels" . | nindent 6 }}
  template:
    metadata:
      labels:
        {{- include "clickhouse.selectorLabels" . | nindent 8 }}
    spec:
      containers:
        - name: {{ .Chart.Name }}
          image: "{{ .Values.image.repository }}:{{ .Values.image.tag }}"
          imagePullPolicy: {{ .Values.image.pullPolicy }}
          ports:
            - name: http
              containerPort: {{ .Values.config.httpPort }}
              protocol: TCP
            - name: tcp
              containerPort: {{ .Values.config.tcpPort }}
              protocol: TCP
          env:
            - name: CLICKHOUSE_USER
              value: {{ .Values.config.user }}
            - name: CLICKHOUSE_PASSWORD
              value: {{ .Values.config.password }}
            - name: CLICKHOUSE_DB
              value: default
          resources:
            {{- toYaml .Values.resources | nindent 12 }}
          volumeMounts:
            - name: data
              mountPath: /var/lib/clickhouse
      volumes:
        - name: data
          persistentVolumeClaim:
            claimName: {{ include "clickhouse.fullname" . }}-data
EOF

cat > charts/clickhouse/templates/service.yaml << 'EOF'
apiVersion: v1
kind: Service
metadata:
  name: {{ include "clickhouse.fullname" . }}
  labels:
    {{- include "clickhouse.labels" . | nindent 4 }}
spec:
  type: {{ .Values.service.type }}
  ports:
    - port: {{ .Values.service.httpPort }}
      targetPort: http
      protocol: TCP
      name: http
    - port: {{ .Values.service.tcpPort }}
      targetPort: tcp
      protocol: TCP
      name: tcp
  selector:
    {{- include "clickhouse.selectorLabels" . | nindent 4 }}
EOF

cat > charts/clickhouse/templates/pvc.yaml << 'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: {{ include "clickhouse.fullname" . }}-data
  labels:
    {{- include "clickhouse.labels" . | nindent 4 }}
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: {{ .Values.persistence.size }}
  storageClassName: {{ .Values.persistence.storageClass }}
EOF

# Cassandra
cat > charts/cassandra/templates/_helpers.tpl << 'EOF'
{{/*
Expand the name of the chart.
*/}}
{{- define "cassandra.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
*/}}
{{- define "cassandra.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "cassandra.labels" -}}
helm.sh/chart: {{ include "cassandra.chart" . }}
{{ include "cassandra.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "cassandra.selectorLabels" -}}
app.kubernetes.io/name: {{ include "cassandra.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "cassandra.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}
EOF

cat > charts/cassandra/templates/deployment.yaml << 'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ include "cassandra.fullname" . }}
  labels:
    {{- include "cassandra.labels" . | nindent 4 }}
spec:
  replicas: {{ .Values.replicaCount }}
  selector:
    matchLabels:
      {{- include "cassandra.selectorLabels" . | nindent 6 }}
  template:
    metadata:
      labels:
        {{- include "cassandra.selectorLabels" . | nindent 8 }}
    spec:
      containers:
        - name: {{ .Chart.Name }}
          image: "{{ .Values.image.repository }}:{{ .Values.image.tag }}"
          imagePullPolicy: {{ .Values.image.pullPolicy }}
          ports:
            - name: cql
              containerPort: 9042
              protocol: TCP
            - name: jmx
              containerPort: 7199
              protocol: TCP
          env:
            - name: CASSANDRA_CLUSTER_NAME
              value: {{ .Values.config.clusterName }}
            - name: CASSANDRA_DC
              value: {{ .Values.config.datacenter }}
            - name: CASSANDRA_RACK
              value: {{ .Values.config.rack }}
            - name: CASSANDRA_SEEDS
              value: {{ .Values.config.seeds }}
            - name: CASSANDRA_LISTEN_ADDRESS
              value: {{ .Values.config.listenAddress }}
            - name: CASSANDRA_RPC_ADDRESS
              value: {{ .Values.config.rpcAddress }}
            - name: CASSANDRA_ENDPOINT_SNITCH
              value: {{ .Values.config.endpointSnitch }}
          resources:
            {{- toYaml .Values.resources | nindent 12 }}
          volumeMounts:
            - name: data
              mountPath: /var/lib/cassandra
      volumes:
        - name: data
          persistentVolumeClaim:
            claimName: {{ include "cassandra.fullname" . }}-data
EOF

cat > charts/cassandra/templates/service.yaml << 'EOF'
apiVersion: v1
kind: Service
metadata:
  name: {{ include "cassandra.fullname" . }}
  labels:
    {{- include "cassandra.labels" . | nindent 4 }}
spec:
  type: {{ .Values.service.type }}
  ports:
    {{- range .Values.service.ports }}
    - port: {{ .port }}
      targetPort: {{ .name }}
      protocol: TCP
      name: {{ .name }}
    {{- end }}
  selector:
    {{- include "cassandra.selectorLabels" . | nindent 4 }}
EOF

cat > charts/cassandra/templates/pvc.yaml << 'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: {{ include "cassandra.fullname" . }}-data
  labels:
    {{- include "cassandra.labels" . | nindent 4 }}
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: {{ .Values.persistence.size }}
  storageClassName: {{ .Values.persistence.storageClass }}
EOF

# Kafka service
cat > charts/kafka/templates/service.yaml << 'EOF'
apiVersion: v1
kind: Service
metadata:
  name: {{ include "kafka.fullname" . }}
  labels:
    {{- include "kafka.labels" . | nindent 4 }}
spec:
  type: ClusterIP
  ports:
    - port: 9092
      targetPort: kafka
      protocol: TCP
      name: kafka
  selector:
    {{- include "kafka.selectorLabels" . | nindent 4 }}
EOF

cat > charts/kafka/templates/pvc.yaml << 'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: {{ include "kafka.fullname" . }}-data
  labels:
    {{- include "kafka.labels" . | nindent 4 }}
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: {{ .Values.kafka.persistence.size }}
  storageClassName: {{ .Values.kafka.persistence.storageClass }}
EOF

# Go services templates
cat > charts/go-services/templates/_helpers.tpl << 'EOF'
{{/*
Expand the name of the chart.
*/}}
{{- define "go-services.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
*/}}
{{- define "go-services.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "go-services.labels" -}}
helm.sh/chart: {{ include "go-services.chart" . }}
{{ include "go-services.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "go-services.selectorLabels" -}}
app.kubernetes.io/name: {{ include "go-services.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "go-services.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}
EOF

cat > charts/go-services/templates/log-collector-deployment.yaml << 'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ include "go-services.fullname" . }}-log-collector
  labels:
    {{- include "go-services.labels" . | nindent 4 }}
    app: log-collector
spec:
  replicas: {{ .Values.logCollector.replicaCount }}
  selector:
    matchLabels:
      {{- include "go-services.selectorLabels" . | nindent 6 }}
      app: log-collector
  template:
    metadata:
      labels:
        {{- include "go-services.selectorLabels" . | nindent 8 }}
        app: log-collector
    spec:
      containers:
        - name: log-collector
          image: "{{ .Values.logCollector.image.repository }}:{{ .Values.logCollector.image.tag }}"
          imagePullPolicy: {{ .Values.logCollector.image.pullPolicy }}
          ports:
            - name: http
              containerPort: {{ .Values.logCollector.service.port }}
              protocol: TCP
          env:
            {{- range .Values.logCollector.env }}
            - name: {{ .name }}
              value: {{ .value | quote }}
            {{- end }}
          resources:
            {{- toYaml .Values.logCollector.resources | nindent 12 }}
EOF

cat > charts/go-services/templates/log-collector-service.yaml << 'EOF'
apiVersion: v1
kind: Service
metadata:
  name: log-collector-service
  labels:
    {{- include "go-services.labels" . | nindent 4 }}
    app: log-collector
spec:
  type: {{ .Values.logCollector.service.type }}
  ports:
    - port: {{ .Values.logCollector.service.port }}
      targetPort: http
      protocol: TCP
      name: http
  selector:
    {{- include "go-services.selectorLabels" . | nindent 4 }}
    app: log-collector
EOF

cat > charts/go-services/templates/metrics-collector-deployment.yaml << 'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ include "go-services.fullname" . }}-metrics-collector
  labels:
    {{- include "go-services.labels" . | nindent 4 }}
    app: metrics-collector
spec:
  replicas: {{ .Values.metricsCollector.replicaCount }}
  selector:
    matchLabels:
      {{- include "go-services.selectorLabels" . | nindent 6 }}
      app: metrics-collector
  template:
    metadata:
      labels:
        {{- include "go-services.selectorLabels" . | nindent 8 }}
        app: metrics-collector
    spec:
      containers:
        - name: metrics-collector
          image: "{{ .Values.metricsCollector.image.repository }}:{{ .Values.metricsCollector.image.tag }}"
          imagePullPolicy: {{ .Values.metricsCollector.image.pullPolicy }}
          ports:
            - name: http
              containerPort: {{ .Values.metricsCollector.service.port }}
              protocol: TCP
          env:
            {{- range .Values.metricsCollector.env }}
            - name: {{ .name }}
              value: {{ .value | quote }}
            {{- end }}
          resources:
            {{- toYaml .Values.metricsCollector.resources | nindent 12 }}
EOF

cat > charts/go-services/templates/metrics-collector-service.yaml << 'EOF'
apiVersion: v1
kind: Service
metadata:
  name: metrics-collector-service
  labels:
    {{- include "go-services.labels" . | nindent 4 }}
    app: metrics-collector
spec:
  type: {{ .Values.metricsCollector.service.type }}
  ports:
    - port: {{ .Values.metricsCollector.service.port }}
      targetPort: http
      protocol: TCP
      name: http
  selector:
    {{- include "go-services.selectorLabels" . | nindent 4 }}
    app: metrics-collector
EOF

echo "Все недостающие файлы созданы!" 