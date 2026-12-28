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
	end := func() {
		if was.CompareAndSwap(false, true) {
			close(c)
		}
	}
	go func() { <-ctx.Done(); end() }()
	<-ctx.Done()
	end()
	<-c
}
