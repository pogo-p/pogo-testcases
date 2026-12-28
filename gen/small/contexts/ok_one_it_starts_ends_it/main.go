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

var _, _ = os.Stat, time.Sleep

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	var wg sync.WaitGroup
	run, cancel := context.WithCancel(ctx)
	defer cancel()
	wg.Go(func() { go func() { time.Sleep(time.Second); cancel() }(); <-run.Done() })
	wg.Go(func() { <-run.Done() })
	wg.Wait()
	<-ctx.Done()
}
