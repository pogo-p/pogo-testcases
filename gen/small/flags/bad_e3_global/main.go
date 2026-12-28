// want: crashes, rarely

package main

import (
	"context"
	"os/signal"
	"sync/atomic"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	for range 3 {
		live.Add(1)
		go func() {
			defer func() {
				if live.Add(-1) == 0 {
					close(gone)
				}
			}()
			<-ctx.Done()
		}()
	}
	<-ctx.Done()
	<-gone
}

var live atomic.Int64
var gone = make(chan int)

func init() {
}
