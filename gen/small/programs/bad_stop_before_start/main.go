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
	type srv struct{ quit, done chan int }
	s := &srv{quit: make(chan int), done: make(chan int)}
	start := func() { go func() { defer close(s.done); <-s.quit }() }
	if ctx.Err() != nil {
		start()
	}
	<-ctx.Done()
	close(s.quit)
	<-s.done
}
