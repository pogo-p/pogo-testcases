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
	wg.Go(func() { <-ctx.Done() })
	go func() { wg.Wait(); close(d) }()
	wg.Wait()
	<-d
	wg.Go(func() {})
	wg.Wait()
}
