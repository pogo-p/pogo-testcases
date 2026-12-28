// want: crashes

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
	closed, c := false, make(chan int)
	end := func() {
		if !closed {
			closed = true
			close(c)
		}
	}
	reset := func(p *bool) { *p = false }
	<-ctx.Done()
	end()
	reset(&closed)
	end()
}
