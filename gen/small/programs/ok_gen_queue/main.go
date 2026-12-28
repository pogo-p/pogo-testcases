// want: exits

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
	put := make(chan int)
	get := make(chan int)
	go func() {
		defer close(get)
		var q []int
		in := put
		for in != nil || len(q) > 0 {
			var out chan int
			var v int
			if len(q) > 0 {
				out, v = get, q[0]
			}
			select {
			case x, ok := <-in:
				if !ok {
					in = nil
					continue
				}
				q = append(q, x)
			case out <- v:
				q = q[1:]
			}
		}
	}()
	go func() {
		defer close(put)
		for range 3 {
			put <- 1
		}
		<-ctx.Done()
	}()
	for range get {
	}
}
