// want: exits

package main

import (
	"context"
	"fmt"
	"os"
	"os/signal"
	"sync"
	"sync/atomic"
	"syscall"
	"time"
)

var _, _ = fmt.Sscan, time.Sleep
var _ sync.Mutex
var _ atomic.Bool

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	var was atomic.Bool
	c := make(chan int)
	was.Store(true)
	if !was.Swap(false) {
		<-c
	}
	if was.CompareAndSwap(true, false) {
		<-c
	}
	if was.Load() {
		<-c
	}
	<-ctx.Done()
}
