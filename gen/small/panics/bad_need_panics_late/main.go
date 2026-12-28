// want: crashes

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int)
	close(c)
	go func() { go func() { <-ctx.Done(); close(c) }() }()
	<-ctx.Done()
	time.Sleep(50 * time.Millisecond)
}
