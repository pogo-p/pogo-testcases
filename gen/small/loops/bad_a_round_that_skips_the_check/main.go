// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	done := make(chan int, 3)
	for range 3 {
		go func() { <-ctx.Done(); done <- 1 }()
	}
	n := 0
	for {
		n++
		if ctx.Err() == nil {
			continue
		}
		<-done
		if n == 3 {
			break
		}
	}
}
