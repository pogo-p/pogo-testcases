// want: exits

package main

import (
	"context"
	"net"
	"os/signal"
	"sync"
	"syscall"
)

type srv struct{ up chan struct{} }

func (s *srv) serve(ctx context.Context) error {
	l, err := net.Listen("unix", "/nonexistent/dir/x.sock")
	if err != nil {
		return err
	}
	defer l.Close()
	select {
	case s.up <- struct{}{}:
	case <-ctx.Done():
	}
	<-ctx.Done()
	return nil
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	ctx, cancel := context.WithCancelCause(ctx)
	defer cancel(nil)
	s := &srv{up: make(chan struct{})}
	var wg sync.WaitGroup
	wg.Go(func() {
		if err := s.serve(ctx); err != nil {
			cancel(err)
		}
	})
	select {
	case <-s.up:
	case <-ctx.Done():
	}
	wg.Wait()
}
