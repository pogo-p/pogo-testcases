// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	n := make(chan int)
	<-ctx.Done()
	for {
		select {
		case n <- 1:
		default:
		}
		if os.Getenv("ZZZ") != "" {
			return
		}
		time.Sleep(time.Millisecond)
	}
}
