// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

type stream struct{ stopped chan struct{} }

func (s *stream) stop() { close(s.stopped) }

func (s *stream) start() {
	s.stop()
	s.stopped = make(chan struct{})
}

// work starts anew on the channel main made, then on one of its own.
func work(ctx context.Context, s *stream) {
	s.start()
	<-ctx.Done()
	s.stop()
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	s := &stream{stopped: make(chan struct{})}
	work(ctx, s)
}
