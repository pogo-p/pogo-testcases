// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync/atomic"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	_ = ctx
	var up atomic.Bool
	d0 := make(chan int)
	d1 := make(chan int)
	go func() {
		defer close(d0)
		up.Store(true)
		e := make(chan int)
		go func() {
			defer close(e)
			<-d1
		}()
		<-e
	}()
	for !up.Load() {
		time.Sleep(time.Millisecond)
	}
	<-d0
}
