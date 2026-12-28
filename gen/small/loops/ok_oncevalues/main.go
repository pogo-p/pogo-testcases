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
	ready := make(chan int)
	load := sync.OnceValues(func() (int, error) { <-ready; return 1, nil })
	<-ctx.Done()
	close(ready)
	_, err := load()
	_, err2 := load()
	if err != nil || err2 != nil {
		return
	}
}
