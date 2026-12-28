// want: hangs

// nats-pull takes messages of a subject one at a time.
//
// Bug: ctx is only checked after a message, so on a quiet subject the loop goes round its timeout for good.
package main

import (
	"context"
	"errors"
	"log"
	"os"
	"os/signal"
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
	sub, err := nc.SubscribeSync("quiet")
	if err != nil {
		log.Fatal(err)
	}
	if err := consume(ctx, sub); err != nil {
		log.Fatal(err)
	}
	log.Print("stopped")
}

func consume(ctx context.Context, sub *nats.Subscription) error {
	for {
		m, err := sub.NextMsg(200 * time.Millisecond)
		if errors.Is(err, nats.ErrTimeout) {
			continue
		}
		if err != nil {
			return err
		}
		log.Printf("%d bytes", len(m.Data))
		if ctx.Err() != nil {
			return nil
		}
	}
}
