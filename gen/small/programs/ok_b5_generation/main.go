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
	s := &svc{}
	for range 3 {
		s.restart()
	}
	<-ctx.Done()
	s.halt()
}

type svc struct {
	mu   sync.Mutex
	stop chan struct{}
	done chan struct{}
}

func (s *svc) restart() {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.haltLocked()
	stop, done := make(chan struct{}), make(chan struct{})
	s.stop, s.done = stop, done
	go func() { defer close(done); <-stop }()
}
func (s *svc) haltLocked() {
	if s.stop == nil {
		return
	}
	close(s.stop)
	<-s.done
	s.stop, s.done = nil, nil
}
func (s *svc) halt() { s.mu.Lock(); defer s.mu.Unlock(); s.haltLocked() }
func init() {
}
