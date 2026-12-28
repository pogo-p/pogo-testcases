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
	run, cancel := context.WithCancel(context.Background())
	defer cancel()
	b, end := context.WithCancel(context.Background())
	defer end()
	wg.Go(func() { cancel(); end() })
	wg.Go(func() {
		<-b.Done()
		if run.Err() == nil {
			select {}
		}
	})
	wg.Wait()
	<-ctx.Done()
}
