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
	a, b := &sv{done: make(chan int)}, &sv{done: make(chan int)}
	<-ctx.Done()
	a.stop()
	b.stop()
	a.stop()
	b.stop()
}

type sv struct{ done chan int }

func (s *sv) stop() {
	if s.done != nil {
		close(s.done)
		s.done = nil
	}
}
func init() {
}
