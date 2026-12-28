// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var a, b sync.Mutex
	c := make(chan int)
	go func() { a.Lock(); defer a.Unlock(); b.Lock(); b.Unlock() }()
	go func() { b.Lock(); defer b.Unlock(); <-c }()
	<-ctx.Done()
	a.Lock()
	a.Unlock()
}
