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
	<-ctx.Done()
	func() {
		for range 2 {
			d := make(chan int)
			defer func() { panic(1) }()
			defer func() {
				if recover() == nil {
					<-d
				}
			}()
		}
	}()
}
