// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int, 5)
	<-ctx.Done()
	func() {
		for i := range 3 {
			defer func(n int) {
				if n == 0 {
					select {}
				}
				c <- n
			}(i)
		}
	}()
}
