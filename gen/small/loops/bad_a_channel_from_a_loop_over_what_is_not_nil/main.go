// want: hangs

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
	next := func(n int) chan int {
		if n > 0 {
			return make(chan int)
		}
		return nil
	}
	<-ctx.Done()
	for c := next(1); c != nil; c = nil {
		<-c
	}
}
