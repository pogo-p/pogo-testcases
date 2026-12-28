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
	s := &srv{idle: make(chan int, 1)}
	for range 2 {
		s.open()
		go func() { <-ctx.Done(); s.shut() }()
	}
	<-ctx.Done()
	for {
		s.mu.Lock()
		n := s.n
		s.mu.Unlock()
		if n == 0 {
			return
		}
		<-s.idle
	}
}

type srv struct {
	mu   sync.Mutex
	n    int
	idle chan int
}

func (s *srv) open() { s.mu.Lock(); s.n++; s.mu.Unlock() }
func (s *srv) shut() {
	s.mu.Lock()
	s.n--
	last := s.n == 0
	s.mu.Unlock()
	if last {
		select {
		case s.idle <- 1:
		default:
		}
	}
}
func init() {
}
