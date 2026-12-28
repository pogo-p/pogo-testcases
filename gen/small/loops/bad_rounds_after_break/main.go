// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var wg sync.WaitGroup
	c := make(chan int, 2)
	n := 0
outer:
	for ctx.Err() == nil {
		for time.Now().Unix() > 5 {
			if n++; n%2 == 0 {
				time.Sleep(time.Millisecond)
				continue outer
			}
			wg.Go(func() { c <- 1 })
		}
		return
	}
	wg.Wait()
}
