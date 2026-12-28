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
	for n := 0; n < 3; n++ {
		<-done
		if n == 1 {
			select {}
		}
	}
}
