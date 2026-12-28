// want: crashes, rarely

package main

import (
	"context"
	"os/signal"
	"runtime"
	"sync/atomic"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var n atomic.Int64
	idle := make(chan struct{})
	done := func() {
		if n.Add(-1) == 0 {
			close(idle)
		}
	}
	for range 2 {
		n.Add(1)
		go func() { defer done(); runtime.Gosched() }()
	}
	<-ctx.Done()
	<-idle
}
