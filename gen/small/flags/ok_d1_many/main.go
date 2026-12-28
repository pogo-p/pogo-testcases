// want: exits

package main

import (
	"context"
	"os/signal"
	"sync/atomic"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var n atomic.Int64
	c := make(chan int, 1)
	for ctx.Err() == nil {
		n.Add(1)
		go func() { defer n.Add(-1); time.Sleep(time.Millisecond) }()
		time.Sleep(time.Millisecond)
	}
	if n.Load() < 0 {
		<-c
	}
}
