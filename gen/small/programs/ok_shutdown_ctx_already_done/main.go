// want: exits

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
	done := make(chan int)
	go func() { defer close(done); time.Sleep(20 * time.Millisecond) }()
	c2, cancel := context.WithTimeout(ctx, time.Second)
	defer cancel()
	<-c2.Done()
	<-done
}
