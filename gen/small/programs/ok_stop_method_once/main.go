// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type srv struct {
		quit, done chan int
		once       sync.Once
	}
	s := &srv{quit: make(chan int), done: make(chan int)}
	stopS := func() { s.once.Do(func() { close(s.quit) }); <-s.done }
	go func() { defer close(s.done); <-s.quit }()
	defer stopS()
	<-ctx.Done()
	stopS()
}
