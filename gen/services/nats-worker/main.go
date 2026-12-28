// want: hangs

// nats-worker hands each message of a subject to a pool of workers.
//
// Bug: the workers stop with ctx while a callback is still sending to them, and shutdown waits for that callback.
package main

import (
	"context"
	"log"
	"os"
	"os/signal"
	"sync"
	"syscall"
	"time"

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

	jobs := make(chan *nats.Msg)
	var callbacks, workers sync.WaitGroup
	for range 2 {
		workers.Go(func() { work(ctx, jobs) })
	}
	sub, err := nc.Subscribe("orders", func(m *nats.Msg) {
		callbacks.Add(1)
		defer callbacks.Done()
		jobs <- m
	})
	if err != nil {
		log.Fatal(err)
	}

	<-ctx.Done()
	workers.Wait()
	_ = sub.Unsubscribe()
	callbacks.Wait()
	log.Print("stopped")
}

func work(ctx context.Context, jobs <-chan *nats.Msg) {
	for {
		select {
		case <-jobs:
			time.Sleep(50 * time.Millisecond)
		case <-ctx.Done():
			return
		}
	}
}
