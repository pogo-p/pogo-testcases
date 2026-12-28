// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	var a, b sync.WaitGroup
	a.Go(func() { <-ctx.Done() })
	b.Go(func() { <-ctx.Done(); select {} })
	q := make(chan int)
	go func() {
		<-ctx.Done()
		select {
		case <-q:
		case <-time.After(time.Second):
			os.Exit(1)
		}
	}()
	a.Wait()
	b.Wait()
	close(q)
}
