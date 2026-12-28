// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var wg sync.WaitGroup
	var mu sync.Mutex
	d := make(chan int)
	one := func() { mu.Lock(); defer mu.Unlock(); wg.Go(func() {}); wg.Wait() }
	go func() { defer close(d); one(); one() }()
	one()
	<-ctx.Done()
	one()
	<-d
}
