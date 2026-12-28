// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	in, done := make(chan int, 1), make(chan struct{})
	go func() {
		t := time.NewTicker(time.Second)
		for {
			select {
			case <-done:
				return
			case <-in:
			case <-t.C:
			}
		}
	}()
	for ctx.Err() == nil {
		in <- 1
	}
	close(done)
}
