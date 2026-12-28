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
	c := make(chan int, 3)
	func() {
		for ctx.Err() == nil {
			for range 2 {
				defer func() {
					select {
					case c <- 1:
					default:
					}
				}()
			}
			time.Sleep(20 * time.Millisecond)
		}
	}()
	<-ctx.Done()
	select {}
}
