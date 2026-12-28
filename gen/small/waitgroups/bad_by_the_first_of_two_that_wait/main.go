// want: crashes, rarely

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
	go func() { wg.Wait(); wg.Go(func() {}); close(d) }()
	wg.Wait()
	<-d
	wg.Wait()
}
