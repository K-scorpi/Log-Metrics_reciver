package main

import (
	"encoding/json"
	"fmt"
	"log"
	"net/http"
	"os"
	"time"

	"github.com/Shopify/sarama"
	"github.com/gorilla/mux"
)

type LogEntry struct {
	Timestamp time.Time         `json:"timestamp"`
	Level     string            `json:"level"`
	Message   string            `json:"message"`
	Source    string            `json:"source"`
	Labels    map[string]string `json:"labels,omitempty"`
}

type LogCollector struct {
	producer sarama.SyncProducer
	topic    string
}

func NewLogCollector(brokers []string, topic string) (*LogCollector, error) {
	config := sarama.NewConfig()
	config.Producer.RequiredAcks = sarama.WaitForAll
	config.Producer.Retry.Max = 5
	config.Producer.Return.Successes = true

	producer, err := sarama.NewSyncProducer(brokers, config)
	if err != nil {
		return nil, err
	}

	return &LogCollector{
		producer: producer,
		topic:    topic,
	}, nil
}

func (lc *LogCollector) CollectLog(w http.ResponseWriter, r *http.Request) {
	var logEntry LogEntry
	if err := json.NewDecoder(r.Body).Decode(&logEntry); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}

	if logEntry.Timestamp.IsZero() {
		logEntry.Timestamp = time.Now()
	}

	// Convert to JSON for Kafka
	jsonData, err := json.Marshal(logEntry)
	if err != nil {
		http.Error(w, "Failed to marshal log entry", http.StatusInternalServerError)
		return
	}

	// Send to Kafka
	msg := &sarama.ProducerMessage{
		Topic: lc.topic,
		Value: sarama.StringEncoder(jsonData),
	}

	partition, offset, err := lc.producer.SendMessage(msg)
	if err != nil {
		log.Printf("Failed to send message to Kafka: %v", err)
		http.Error(w, "Failed to send log to Kafka", http.StatusInternalServerError)
		return
	}

	log.Printf("Log sent to Kafka - Topic: %s, Partition: %d, Offset: %d", lc.topic, partition, offset)

	w.WriteHeader(http.StatusOK)
	json.NewEncoder(w).Encode(map[string]string{
		"status":  "success",
		"message": "Log collected and sent to Kafka",
	})
}

func (lc *LogCollector) HealthCheck(w http.ResponseWriter, r *http.Request) {
	w.WriteHeader(http.StatusOK)
	w.Write([]byte("OK"))
}

func main() {
	// Get configuration from environment
	kafkaBrokers := getEnv("KAFKA_BROKERS", "localhost:9092")
	kafkaTopic := getEnv("KAFKA_TOPIC", "logs")
	port := getEnv("PORT", "8080")

	// Parse Kafka brokers
	brokers := []string{kafkaBrokers}

	// Initialize log collector
	collector, err := NewLogCollector(brokers, kafkaTopic)
	if err != nil {
		log.Fatalf("Failed to create log collector: %v", err)
	}
	defer collector.producer.Close()

	// Setup router
	router := mux.NewRouter()
	router.HandleFunc("/collect", collector.CollectLog).Methods("POST")
	router.HandleFunc("/health", collector.HealthCheck).Methods("GET")

	// Start server
	log.Printf("Log collector starting on port %s", port)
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