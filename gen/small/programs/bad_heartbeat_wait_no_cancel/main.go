// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	hb := func() func() {
		c, cancel := context.WithCancel(context.Background())
		d := make(chan int)
		go func() {
			defer close(d)
			t := time.NewTicker(10 * time.Millisecond)
			for {
				select {
				case <-c.Done():
					return
				case <-t.C:
				}
			}
		}()
		_ = cancel
		return func() { <-d }
	}
	defer hb()()
	<-ctx.Done()
}
