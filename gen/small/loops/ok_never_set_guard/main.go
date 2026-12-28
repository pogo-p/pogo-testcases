// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type q struct {
		mu   sync.Mutex
		done bool
	}
	k := &q{}
	c := make(chan int)
	if !k.done {
		close(c)
	}
	<-ctx.Done()
	<-c
}
