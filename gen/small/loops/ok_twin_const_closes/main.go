// want: exits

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
	d := make(chan int)
	done := make(chan int, 10)
	for range 10 {
		go func() { <-ctx.Done(); done <- 1 }()
	}
	n := 0
	for range 10 {
		n += <-done
	}
	if n == 10 {
		close(d)
	}
	<-d
}
