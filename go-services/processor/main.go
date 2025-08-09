package main

import (
	"encoding/json"
	"log"
	"os"

	"github.com/Shopify/sarama"
	"github.com/gocql/gocql"
)

var (
	kafkaBrokers = os.Getenv("KAFKA_BROKERS")
	kafkaTopic   = os.Getenv("KAFKA_TOPIC")
)

func main() {
	if kafkaBrokers == "" {
		kafkaBrokers = "kafka:9092"
	}
	if kafkaTopic == "" {
		kafkaTopic = "logs.raw"
	}

	// Cassandra cluster
	cassHosts := os.Getenv("CASS_HOSTS")
	if cassHosts == "" {
		cassHosts = "cassandra"
	}
	cluster := gocql.NewCluster(cassHosts)
	cluster.Keyspace = "logsks"
	cluster.Consistency = gocql.Quorum
	session, err := cluster.CreateSession()
	if err != nil {
		log.Fatalf("cassandra session error: %v", err)
	}
	defer session.Close()

	consumer, err := sarama.NewConsumer([]string{kafkaBrokers}, nil)
	if err != nil {
		log.Fatalf("failed to create consumer: %v", err)
	}
	defer consumer.Close()

	partConsumer, err := consumer.ConsumePartition(kafkaTopic, 0, sarama.OffsetNewest)
	if err != nil {
		log.Fatalf("failed to consume partition: %v", err)
	}

	for msg := range partConsumer.Messages() {
		var evt map[string]interface{}
		if err := json.Unmarshal(msg.Value, &evt); err != nil {
			log.Printf("invalid json: %v", err)
			continue
		}
		// простая запись в cassandra (id, timestamp, source, message)
		id := gocql.TimeUUID()
		ts := evt["timestamp"]
		src := evt["source"]
		msgfield := evt["message"]
		if err := session.Query(`INSERT INTO logs (id, ts, source, message) VALUES (?, ?, ?, ?)`, id, ts, src, msgfield).Exec(); err != nil {
			log.Printf("cassandra insert err: %v", err)
		}
	}
}
