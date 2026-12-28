// want: crashes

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
	<-ctx.Done()
	s.stop()
	s.stop()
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
	}
}
func init() {
}
