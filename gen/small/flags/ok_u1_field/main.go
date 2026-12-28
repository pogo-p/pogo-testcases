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
	s := &sv{done: make(chan int)}
	d := s.done
	go func() { <-ctx.Done(); s.stop() }()
	<-ctx.Done()
	s.stop()
	<-d
}

type sv struct {
	mu   sync.Mutex
	done chan int
}

func (s *sv) stop() {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.done != nil {
		close(s.done)
		s.done = nil
	}
}
func init() {
}
