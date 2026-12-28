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
	signal.Reset(syscall.SIGINT, syscall.SIGTERM)
	ch := make(chan os.Signal, 1)
	signal.Notify(ch, syscall.SIGINT, syscall.SIGTERM)
	wg.Go(func() { time.Sleep(time.Second); cancel() })
	wg.Go(func() { <-run.Done() })
	select {
	case <-ch:
	case <-ctx.Done():
	}
	wg.Wait()
	os.Exit(0)
	wg.Wait()
	<-ctx.Done()
}
