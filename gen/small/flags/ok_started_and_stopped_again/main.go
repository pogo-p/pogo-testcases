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
	type q struct {
		mu sync.Mutex
		on bool
	}
	x := &q{}
	var wg sync.WaitGroup
	on := func() {
		x.mu.Lock()
		defer x.mu.Unlock()
		if !x.on {
			x.on = true
			wg.Add(1)
		}
	}
	off := func() {
		x.mu.Lock()
		defer x.mu.Unlock()
		if x.on {
			x.on = false
			wg.Done()
		}
	}
	on()
	off()
	on()
	<-ctx.Done()
	off()
	off()
	wg.Wait()
}
