// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	_ = ctx
	a, c := make(chan int), make(chan int)
	func() {
		defer func() {
			if recover() != nil {
				<-c
			}
		}()
		select {
		case a <- 1:
		case <-ctx.Done():
			return
		}
		panic(1)
	}()
}
