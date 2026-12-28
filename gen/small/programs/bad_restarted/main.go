// want: crashes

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
	s.stop()
	s.stopped = make(chan struct{})
}

// work closes the channel main made twice.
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
