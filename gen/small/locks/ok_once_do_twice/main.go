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
	ch := make(chan int)
	var o sync.Once
	<-ctx.Done()
	o.Do(func() { close(ch) })
	o.Do(func() { close(ch) })
	<-ch
}
