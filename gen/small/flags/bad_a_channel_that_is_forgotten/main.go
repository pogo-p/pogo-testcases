// want: hangs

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
	type q struct {
		mu sync.Mutex
		c  chan int
	}
	x := &q{c: make(chan int)}
	end := func() {
		x.mu.Lock()
		defer x.mu.Unlock()
		if x.c != nil {
			close(x.c)
			x.c = nil
		}
	}
	d := x.c
	go func() { <-ctx.Done(); end() }()
	<-d
	time.Sleep(1)
	<-x.c
}
