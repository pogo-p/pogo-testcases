// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

// work hangs when others ended its context first.
func work(ctx, mine context.Context, never chan int) {
	<-ctx.Done()
	child, cancel := context.WithCancel(mine)
	defer cancel()
	if child.Err() != nil {
		<-never
	}
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var wg sync.WaitGroup
	defer wg.Wait()
	mine, cancel := context.WithCancel(context.Background())
	never := make(chan int)
	wg.Go(func() { work(ctx, mine, never) })
	cancel()
	<-ctx.Done()
}
