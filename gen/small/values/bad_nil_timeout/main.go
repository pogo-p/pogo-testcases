// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	done := make(chan int)
	d := time.Duration(len(os.Args)-1) * time.Second
	var timeout <-chan time.Time
	if d > 0 {
		timeout = time.After(d)
	}
	<-ctx.Done()
	select {
	case <-done:
	case <-timeout:
	}
}
