// want: exits

// nats-closed-ok drains its connection on shutdown and waits for the client to say it is closed.
//
// Correct: the client calls ClosedHandler once the drain ends, or times out.
package main

import (
	"context"
	"log"
	"os"
	"os/signal"
	"syscall"

	"github.com/nats-io/nats.go"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM, syscall.SIGINT)
	defer stop()
	closed := make(chan struct{})
	nc, err := nats.Connect(os.Getenv("NATS_URL"), nats.ClosedHandler(func(*nats.Conn) { close(closed) }))
	if err != nil {
		log.Fatal(err)
	}
	if _, err := nc.Subscribe("orders", func(m *nats.Msg) { _ = len(m.Data) }); err != nil {
		log.Fatal(err)
	}
	<-ctx.Done()
	if err := nc.Drain(); err != nil {
		log.Fatal(err)
	}
	<-closed
	log.Print("stopped")
}
