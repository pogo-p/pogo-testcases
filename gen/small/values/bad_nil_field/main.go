// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type T struct{ c chan int }
	s := &T{}
	if len(os.Args) > 5 {
		s.c = make(chan int, 1)
	}
	<-ctx.Done()
	s.c <- 1
}
