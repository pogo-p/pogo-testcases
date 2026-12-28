// want: crashes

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
	quit := make(chan int)
	go func() { <-ctx.Done(); time.Sleep(20 * time.Millisecond); close(quit) }()
	<-ctx.Done()
	close(quit)
	time.Sleep(200 * time.Millisecond)
}
