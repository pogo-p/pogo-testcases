// want: hangs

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
	d := make(chan int)
	go func() {
		<-ctx.Done()
		c, cancel := context.WithTimeout(context.Background(), 50*time.Millisecond)
		defer cancel()
		<-c.Done()
		if c.Err() == nil {
			close(d)
		}
	}()
	<-d
}
