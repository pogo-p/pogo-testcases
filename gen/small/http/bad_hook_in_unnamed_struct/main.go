// want: hangs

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
	if err != nil {
		return err
	}
	defer l.Close()
	if s.hooks.listening != nil {
		s.hooks.listening <- struct{}{}
	}
	<-ctx.Done()
	return nil
}

// waitForListening waits for good when the socket can't be opened.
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
