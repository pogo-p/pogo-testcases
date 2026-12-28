// want: crashes

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int)
	done := make(chan int, 2)
	for range 2 {
		go func() { <-ctx.Done(); close(c); done <- 1 }()
	}
	<-done
	<-done
}
