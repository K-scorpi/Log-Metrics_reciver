package main

import (
	"encoding/json"
	"io/ioutil"
	"log"
	"net/http"
	"os"
	"time"

	"github.com/Shopify/sarama"
)

var (
	kafkaBrokers = os.Getenv("KAFKA_BROKERS")
	kafkaTopic   = os.Getenv("KAFKA_TOPIC")
	producer     sarama.SyncProducer
)

func initProducer() {
	if kafkaBrokers == "" {
		kafkaBrokers = "kafka:9092"
	}
	config := sarama.NewConfig()
	config.Producer.Return.Successes = true
	p, err := sarama.NewSyncProducer([]string{kafkaBrokers}, config)
	if err != nil {
		log.Fatalf("failed to create producer: %v", err)
	}
	producer = p
}

type LogEvent struct {
	Timestamp time.Time `json:"timestamp"`
	Source    string    `json:"source"`
	Message   string    `json:"message"`
	Level     string    `json:"level,omitempty"`
}

func handleHTTP(w http.ResponseWriter, r *http.Request) {
	body, err := ioutil.ReadAll(r.Body)
	if err != nil {
		http.Error(w, "bad request", http.StatusBadRequest)
		return
	}
	var evt LogEvent
	if err := json.Unmarshal(body, &evt); err != nil {
		// если не JSON, завернём в message
		evt = LogEvent{Timestamp: time.Now().UTC(), Source: r.RemoteAddr, Message: string(body)}
	}
	b, _ := json.Marshal(evt)
	msg := &sarama.ProducerMessage{Topic: kafkaTopic, Value: sarama.ByteEncoder(b)}
	_, _, err = producer.SendMessage(msg)
	if err != nil {
		log.Printf("failed to send message: %v", err)
		http.Error(w, "failed to forward", http.StatusInternalServerError)
		return
	}
	w.WriteHeader(http.StatusAccepted)
}

func main() {
	initProducer()
	if kafkaTopic == "" {
		kafkaTopic = "logs.raw"
	}
	http.HandleFunc("/ingest", handleHTTP)
	log.Println("starting receiver on :8080")
	log.Fatal(http.ListenAndServe(":8080", nil))
}
