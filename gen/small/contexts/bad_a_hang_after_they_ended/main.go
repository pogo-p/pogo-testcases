// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

var _, _ = os.Stat, time.Sleep

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	var wg sync.WaitGroup
	wg.Go(func() { <-ctx.Done() })
	wg.Go(func() { <-ctx.Done() })
	wg.Wait()
	select {}
	wg.Wait()
	<-ctx.Done()
}
