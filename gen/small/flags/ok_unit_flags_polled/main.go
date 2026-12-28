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
	go func() {
		for !was.Load() {
			time.Sleep(1)
		}
		close(c)
	}()
	<-ctx.Done()
	was.Store(true)
	<-c
}
