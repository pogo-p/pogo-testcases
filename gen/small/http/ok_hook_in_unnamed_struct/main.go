// want: exits

package main

import (
	"context"
	"net"
	"os/signal"
	"sync"
	"syscall"
)

type server struct {
	addr  string
	hooks struct {
		listening chan struct{}
	}
}

func newServer(addr string) *server {
	return &server{addr: addr, hooks: struct {
		listening chan struct{}
	}{
		listening: make(chan struct{}),
	}}
}

func (s *server) serve(ctx context.Context) error {
	l, err := net.Listen("unix", s.addr)
	close(s.hooks.listening)
	if err != nil {
		return err
	}
	defer l.Close()
	<-ctx.Done()
	return nil
}

// waitForListening returns once serve has tried.
func (s *server) waitForListening() {
	if s.hooks.listening == nil {
		return
	}
	<-s.hooks.listening
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	s := newServer("/nonexistent/server.sock")
	var wg sync.WaitGroup
	wg.Go(func() { _ = s.serve(ctx) })
	s.waitForListening()
	wg.Wait()
}
