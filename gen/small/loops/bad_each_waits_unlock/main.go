// want: hangs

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
	var mu sync.Mutex
	<-ctx.Done()
	for i := range 2 {
		c := make(chan int)
		if i == 1 {
			close(c)
		}
		defer func() { mu.Lock(); <-c }()
	}
}
