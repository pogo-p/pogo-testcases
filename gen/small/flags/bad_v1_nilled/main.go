// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := &sv{done: make(chan int)}
	d := s.done
	go func() { <-ctx.Done(); s.stop(); close(d) }()
	<-ctx.Done()
	time.Sleep(50 * time.Millisecond)
	<-s.done
}

type sv struct {
	mu   sync.Mutex
	done chan int
}

func (s *sv) stop() {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.done != nil {
		s.done = nil
	}
}
func init() {
}
