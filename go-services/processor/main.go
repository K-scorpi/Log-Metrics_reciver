package main

import (
	"context"
	"encoding/json"
	"log"
	"net/http"
	"os"
	"strconv"
	"strings"
	"time"

	"github.com/Shopify/sarama"
	"github.com/gorilla/mux"
	"github.com/prometheus/client_golang/prometheus"
	"github.com/prometheus/client_golang/prometheus/promhttp"
)

type LogEntry struct {
	Timestamp time.Time         `json:"timestamp"`
	Level     string            `json:"level"`
	Message   string            `json:"message"`
	Source    string            `json:"source"`
	Labels    map[string]string `json:"labels,omitempty"`
}

type MetricEntry struct {
	Timestamp time.Time         `json:"timestamp"`
	Name      string            `json:"name"`
	Value     float64           `json:"value"`
	Type      string            `json:"type"`
	Source    string            `json:"source"`
	Labels    map[string]string `json:"labels,omitempty"`
}

type LogProcessor struct {
	consumer sarama.Consumer
	// Prometheus metrics for internal monitoring
	logsProcessed *prometheus.CounterVec
	errorsTotal   *prometheus.CounterVec
}

func NewLogProcessor(brokers []string) (*LogProcessor, error) {
	// Kafka consumer
	config := sarama.NewConfig()
	config.Consumer.Return.Errors = true
	
	consumer, err := sarama.NewConsumer(brokers, config)
	if err != nil {
		return nil, err
	}

	// Initialize Prometheus metrics
	logsProcessed := prometheus.NewCounterVec(
		prometheus.CounterOpts{
			Name: "logs_processed_total",
			Help: "Total number of logs processed",
		},
		[]string{"level", "source"},
	)

	errorsTotal := prometheus.NewCounterVec(
		prometheus.CounterOpts{
			Name: "processing_errors_total",
			Help: "Total number of processing errors",
		},
		[]string{"error_type"},
	)

	// Register metrics
	prometheus.MustRegister(logsProcessed)
	prometheus.MustRegister(errorsTotal)

	return &LogProcessor{
		consumer:      consumer,
		logsProcessed: logsProcessed,
		errorsTotal:   errorsTotal,
	}, nil
}

func (lp *LogProcessor) StartConsuming(topic string) error {
	partitionConsumer, err := lp.consumer.ConsumePartition(topic, 0, sarama.OffsetNewest)
	if err != nil {
		return err
	}

	go func() {
		for {
			select {
			case msg := <-partitionConsumer.Messages():
				var logEntry LogEntry
				if err := json.Unmarshal(msg.Value, &logEntry); err != nil {
					log.Printf("Failed to unmarshal log entry: %v", err)
					lp.errorsTotal.WithLabelValues("unmarshal_error").Inc()
					continue
				}

				// Process log entry
				if err := lp.processLogEntry(logEntry); err != nil {
					log.Printf("Failed to process log entry: %v", err)
					lp.errorsTotal.WithLabelValues("processing_error").Inc()
				} else {
					lp.logsProcessed.WithLabelValues(logEntry.Level, logEntry.Source).Inc()
					log.Printf("Log processed: %s from %s", logEntry.Message, logEntry.Source)
				}

			case err := <-partitionConsumer.Errors():
				log.Printf("Kafka consumer error: %v", err)
				lp.errorsTotal.WithLabelValues("kafka_error").Inc()
			}
		}
	}()

	return nil
}

func (lp *LogProcessor) processLogEntry(logEntry LogEntry) error {
	// Extract metrics from log entry
	metrics := lp.extractMetrics(logEntry)
	
	// Here you would typically send metrics to VictoriaMetrics
	// For now, we'll just log them
	for _, metric := range metrics {
		log.Printf("Extracted metric: %s = %f (type: %s)", 
			metric.Name, metric.Value, metric.Type)
	}

	return nil
}

func (lp *LogProcessor) extractMetrics(logEntry LogEntry) []MetricEntry {
	var metrics []MetricEntry
	
	// Extract log level as counter
	levelValue := 1.0
	if logEntry.Level == "ERROR" {
		levelValue = 1.0
	} else if logEntry.Level == "WARN" {
		levelValue = 0.5
	} else if logEntry.Level == "INFO" {
		levelValue = 0.1
	}

	levelMetric := MetricEntry{
		Timestamp: logEntry.Timestamp,
		Name:      "log_level_total",
		Value:     levelValue,
		Type:      "counter",
		Source:    logEntry.Source,
		Labels: map[string]string{
			"level": logEntry.Level,
		},
	}
	metrics = append(metrics, levelMetric)

	// Extract message length as gauge
	messageLengthMetric := MetricEntry{
		Timestamp: logEntry.Timestamp,
		Name:      "log_message_length",
		Value:     float64(len(logEntry.Message)),
		Type:      "gauge",
		Source:    logEntry.Source,
		Labels:    logEntry.Labels,
	}
	metrics = append(metrics, messageLengthMetric)

	// Extract word count as histogram
	wordCount := float64(len(strings.Fields(logEntry.Message)))
	wordCountMetric := MetricEntry{
		Timestamp: logEntry.Timestamp,
		Name:      "log_word_count",
		Value:     wordCount,
		Type:      "histogram",
		Source:    logEntry.Source,
		Labels:    logEntry.Labels,
	}
	metrics = append(metrics, wordCountMetric)

	return metrics
}

func (lp *LogProcessor) HealthCheck(w http.ResponseWriter, r *http.Request) {
	w.WriteHeader(http.StatusOK)
	w.Write([]byte("OK"))
}

func main() {
	// Get configuration from environment
	kafkaBrokers := getEnv("KAFKA_BROKERS", "localhost:9092")
	kafkaTopic := getEnv("KAFKA_TOPIC", "logs")
	port := getEnv("PORT", "8083")

	// Parse Kafka brokers
	brokers := []string{kafkaBrokers}

	// Initialize log processor
	processor, err := NewLogProcessor(brokers)
	if err != nil {
		log.Fatalf("Failed to create log processor: %v", err)
	}
	defer processor.consumer.Close()

	// Start consuming from Kafka
	if err := processor.StartConsuming(kafkaTopic); err != nil {
		log.Fatalf("Failed to start consuming: %v", err)
	}

	// Setup router
	router := mux.NewRouter()
	router.HandleFunc("/health", processor.HealthCheck).Methods("GET")
	router.Handle("/metrics", promhttp.Handler())

	// Start server
	log.Printf("Log processor starting on port %s", port)
	log.Printf("Kafka brokers: %v", brokers)
	log.Printf("Kafka topic: %s", kafkaTopic)

	if err := http.ListenAndServe(":"+port, router); err != nil {
		log.Fatalf("Failed to start server: %v", err)
	}
}

func getEnv(key, defaultValue string) string {
	if value := os.Getenv(key); value != "" {
		return value
	}
	return defaultValue
}
