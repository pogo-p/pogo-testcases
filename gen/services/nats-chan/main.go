// want: hangs

// nats-chan reads a subject from a channel the NATS client fills.
//
// Bug: Unsubscribe doesn't close the channel, so the reader ranges over it for good and main waits for the reader.
package main

import (
	"context"
	"log"
	"os"
	"os/signal"
	"sync"
	"syscall"

	"github.com/nats-io/nats.go"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM, syscall.SIGINT)
	defer stop()
	nc, err := nats.Connect(os.Getenv("NATS_URL"))
	if err != nil {
		log.Fatal(err)
	}
	defer nc.Close()

	msgs := make(chan *nats.Msg, 8)
	sub, err := nc.ChanSubscribe("orders", msgs)
	if err != nil {
		log.Fatal(err)
	}
	var wg sync.WaitGroup
	wg.Go(func() {
		n := 0
		for range msgs {
			n++
		}
		log.Printf("read %d messages", n)
	})

	<-ctx.Done()
	_ = sub.Unsubscribe()
	wg.Wait()
	log.Print("stopped")
}
