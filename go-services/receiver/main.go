package main

import (
	"context"
	"encoding/json"
	"log"
	"net/http"
	"os"
	"time"

	"github.com/Shopify/sarama"
	"github.com/gorilla/mux"
	"github.com/olivere/elastic/v7"
)

type LogEntry struct {
	Timestamp time.Time         `json:"timestamp"`
	Level     string            `json:"level"`
	Message   string            `json:"message"`
	Source    string            `json:"source"`
	Labels    map[string]string `json:"labels,omitempty"`
}

type LogReceiver struct {
	consumer sarama.Consumer
	elastic  *elastic.Client
	index    string
}

func NewLogReceiver(brokers []string, elasticURL, index string) (*LogReceiver, error) {
	// Kafka consumer
	config := sarama.NewConfig()
	config.Consumer.Return.Errors = true
	
	consumer, err := sarama.NewConsumer(brokers, config)
	if err != nil {
		return nil, err
	}

	// Elasticsearch client
	elasticClient, err := elastic.NewClient(
		elastic.SetURL(elasticURL),
		elastic.SetSniff(false),
		elastic.SetHealthcheck(false),
	)
	if err != nil {
		return nil, err
	}

	return &LogReceiver{
		consumer: consumer,
		elastic:  elasticClient,
		index:    index,
	}, nil
}

func (lr *LogReceiver) StartConsuming(topic string) error {
	partitionConsumer, err := lr.consumer.ConsumePartition(topic, 0, sarama.OffsetNewest)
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
					continue
				}

				// Save to Elasticsearch
				if err := lr.saveToElasticsearch(logEntry); err != nil {
					log.Printf("Failed to save to Elasticsearch: %v", err)
				} else {
					log.Printf("Log saved to Elasticsearch: %s", logEntry.Message)
				}

			case err := <-partitionConsumer.Errors():
				log.Printf("Kafka consumer error: %v", err)
			}
		}
	}()

	return nil
}

func (lr *LogReceiver) saveToElasticsearch(logEntry LogEntry) error {
	ctx := context.Background()
	
	// Create index if not exists
	exists, err := lr.elastic.IndexExists(lr.index).Do(ctx)
	if err != nil {
		return err
	}
	
	if !exists {
		_, err = lr.elastic.CreateIndex(lr.index).Do(ctx)
		if err != nil {
			return err
		}
	}

	_, err = lr.elastic.Index().
		Index(lr.index).
		BodyJson(logEntry).
		Do(ctx)
	
	return err
}

func (lr *LogReceiver) HealthCheck(w http.ResponseWriter, r *http.Request) {
	w.WriteHeader(http.StatusOK)
	w.Write([]byte("OK"))
}

func main() {
	// Get configuration from environment
	kafkaBrokers := getEnv("KAFKA_BROKERS", "localhost:9092")
	kafkaTopic := getEnv("KAFKA_TOPIC", "logs")
	elasticURL := getEnv("ELASTICSEARCH_URL", "http://localhost:9200")
	elasticIndex := getEnv("ELASTICSEARCH_INDEX", "logs")
	port := getEnv("PORT", "8082")

	// Parse Kafka brokers
	brokers := []string{kafkaBrokers}

	// Initialize log receiver
	receiver, err := NewLogReceiver(brokers, elasticURL, elasticIndex)
	if err != nil {
		log.Fatalf("Failed to create log receiver: %v", err)
	}
	defer receiver.consumer.Close()

	// Start consuming from Kafka
	if err := receiver.StartConsuming(kafkaTopic); err != nil {
		log.Fatalf("Failed to start consuming: %v", err)
	}

	// Setup router
	router := mux.NewRouter()
	router.HandleFunc("/health", receiver.HealthCheck).Methods("GET")

	// Start server
	log.Printf("Log receiver starting on port %s", port)
	log.Printf("Kafka brokers: %v", brokers)
	log.Printf("Kafka topic: %s", kafkaTopic)
	log.Printf("Elasticsearch URL: %s", elasticURL)
	log.Printf("Elasticsearch index: %s", elasticIndex)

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
