// publisher keeps the "orders" subject busy for the services that use NATS. Not a test case itself.
package main

import (
	"log"
	"os"
	"time"

	"github.com/nats-io/nats.go"
)

func main() {
	nc, err := nats.Connect(os.Getenv("NATS_URL"))
	if err != nil {
		log.Fatal(err)
	}
	for {
		_ = nc.Publish("orders", []byte("order"))
		time.Sleep(time.Millisecond)
	}
}
