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
	a, x := context.WithCancel(context.Background())
	d := make(chan int)
	go func() {
		defer close(d)
		for a.Err() == nil {
			time.Sleep(time.Millisecond)
		}
	}()
	<-ctx.Done()
	x()
	<-d
}
