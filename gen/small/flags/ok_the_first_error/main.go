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
	type q struct{ err error }
	x, c := &q{}, make(chan int)
	end := func(err error) {
		if x.err == nil {
			x.err = err
			close(c)
		}
	}
	<-ctx.Done()
	end(os.ErrClosed)
	end(nil)
	end(os.ErrClosed)
	<-c
}
