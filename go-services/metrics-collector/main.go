package main

import (
	"encoding/json"
	"log"
	"net/http"
	"os"
	"time"

	"github.com/gorilla/mux"
)

type MetricEntry struct {
	Timestamp time.Time         `json:"timestamp"`
	Name      string            `json:"name"`
	Value     float64           `json:"value"`
	Type      string            `json:"type"` // counter, gauge, histogram
	Source    string            `json:"source"`
	Labels    map[string]string `json:"labels,omitempty"`
}

type MetricsCollector struct {
	metrics []MetricEntry
}

func NewMetricsCollector() *MetricsCollector {
	return &MetricsCollector{
		metrics: make([]MetricEntry, 0),
	}
}

func (mc *MetricsCollector) CollectMetric(w http.ResponseWriter, r *http.Request) {
	var metric MetricEntry
	if err := json.NewDecoder(r.Body).Decode(&metric); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}

	if metric.Timestamp.IsZero() {
		metric.Timestamp = time.Now()
	}

	// Store metric in memory (in production, this would go to VictoriaMetrics)
	mc.metrics = append(mc.metrics, metric)

	log.Printf("Metric collected: %s = %f (type: %s, source: %s)", 
		metric.Name, metric.Value, metric.Type, metric.Source)

	w.WriteHeader(http.StatusOK)
	json.NewEncoder(w).Encode(map[string]string{
		"status":  "success",
		"message": "Metric collected",
	})
}

func (mc *MetricsCollector) GetMetrics(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(mc.metrics)
}

func (mc *MetricsCollector) HealthCheck(w http.ResponseWriter, r *http.Request) {
	w.WriteHeader(http.StatusOK)
	w.Write([]byte("OK"))
}

func main() {
	port := getEnv("PORT", "8081")

	collector := NewMetricsCollector()

	router := mux.NewRouter()
	router.HandleFunc("/collect", collector.CollectMetric).Methods("POST")
	router.HandleFunc("/metrics", collector.GetMetrics).Methods("GET")
	router.HandleFunc("/health", collector.HealthCheck).Methods("GET")

	log.Printf("Metrics collector starting on port %s", port)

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