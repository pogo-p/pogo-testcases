// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

// work hangs when others already ran once.
func work(ctx context.Context, once *sync.Once, never chan int) {
	<-ctx.Done()
	ran := false
	once.Do(func() { ran = true })
	if !ran {
		<-never
	}
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var wg sync.WaitGroup
	defer wg.Wait()
	var once sync.Once
	never := make(chan int)
	wg.Go(func() { work(ctx, &once, never) })
	once.Do(func() {})
	<-ctx.Done()
}
