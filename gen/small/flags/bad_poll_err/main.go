// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	<-ctx.Done()
	c := context.Background()
	for {
		if c.Err() != nil {
			return
		}
		time.Sleep(time.Millisecond)
	}
}
