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
	_ = &wg
	in := os.Args
	c := make(chan error, len(in))
	for range in {
		wg.Go(func() {
			if _, err := os.Stat(""); err != nil {
				c <- err
				return
			}
			c <- nil
		})
	}
	<-ctx.Done()
	wg.Wait()
}
