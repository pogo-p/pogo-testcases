// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	var wg sync.WaitGroup
	d := make(chan int)
	_ = d
	var mu sync.Mutex
	one := func() { mu.Lock(); defer mu.Unlock(); wg.Go(func() {}); wg.Wait() }
	go func() { defer close(d); one(); one() }()
	one()
	<-ctx.Done()
	one()
	<-d
}
