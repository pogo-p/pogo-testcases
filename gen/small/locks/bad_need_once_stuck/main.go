// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var o sync.Once
	c := make(chan int)
	go func() { o.Do(func() { <-c }) }()
	<-ctx.Done()
	o.Do(func() {})
}
