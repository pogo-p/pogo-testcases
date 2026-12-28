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
	sem := make(chan int, 2)
	n := 0
	for ctx.Err() == nil {
		sem <- 1
		n++
		go func(n int) {
			if n%2 == 0 {
				return
			}
			<-sem
		}(n)
		time.Sleep(time.Millisecond)
	}
}
