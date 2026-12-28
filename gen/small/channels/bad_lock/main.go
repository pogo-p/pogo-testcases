// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	_ = ctx
	var mu sync.Mutex
	a, b := make(chan int), make(chan int)
	go func() { defer close(a); <-ctx.Done(); mu.Lock(); <-b; mu.Unlock() }()
	go func() { defer close(b); <-ctx.Done(); time.Sleep(time.Millisecond); mu.Lock(); mu.Unlock() }()
	<-a
	<-b
}
