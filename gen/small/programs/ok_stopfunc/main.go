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
	start := func() func() {
		c2, cancel := context.WithCancel(context.Background())
		done := make(chan int)
		go func() { defer close(done); <-c2.Done() }()
		return func() { cancel(); <-done }
	}
	end := start()
	defer end()
	<-ctx.Done()
}
