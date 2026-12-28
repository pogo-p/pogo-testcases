// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	s := newSrv()
	go s.run()
	<-ctx.Done()
	s.cancel()
	<-s.done
}

type srv struct {
	ctx    context.Context
	cancel func()
	done   chan int
}

func newSrv() *srv {
	c, cancel := context.WithCancel(context.Background())
	return &srv{c, cancel, make(chan int)}
}
func (s *srv) run() { <-s.ctx.Done(); close(s.done) }
