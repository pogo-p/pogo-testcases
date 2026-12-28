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
	running, c := true, make(chan int)
	var mu sync.Mutex
	is := func() bool { mu.Lock(); defer mu.Unlock(); return running }
	go func() {
		for is() {
			time.Sleep(1)
		}
		close(c)
	}()
	<-ctx.Done()
	mu.Lock()
	running = false
	mu.Unlock()
	<-c
}
