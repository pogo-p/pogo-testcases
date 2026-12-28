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

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	var wg sync.WaitGroup
	c, n := make(chan int, 2), 0
outer:
	for ctx.Err() == nil {
		for time.Now().Unix() > 5 {
			if n++; n%2 == 0 {
				time.Sleep(1)
				continue outer
			}
			wg.Go(func() { c <- 1 })
		}
		return
	}
	wg.Wait()
}
