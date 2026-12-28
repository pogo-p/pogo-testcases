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
	p := sync.Pool{New: func() any { return make(chan int, 1) }}
	<-ctx.Done()
	c := p.Get().(chan int)
	c <- 1
	p.Put(c)
}
