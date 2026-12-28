// want: crashes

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
	c := make(chan int)
	go func() { <-ctx.Done(); close(c) }()
	<-ctx.Done()
	close(c)
	<-time.After(time.Second)
}
