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
	type T struct{ c chan int }
	s := &T{}
	<-ctx.Done()
	for range 2 {
		s.c = make(chan int)
		defer close(s.c)
	}
}
