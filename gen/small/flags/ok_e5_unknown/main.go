// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"sync/atomic"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var n atomic.Int64
	n.Store(int64(len(os.Args)))
	c := make(chan int)
	if n.Add(-1) == 0 {
		close(c)
	}
	<-ctx.Done()
	<-c
}
