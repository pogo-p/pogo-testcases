// want: hangs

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
	s := &sv{}
	s.start()
	s.stop()
	s.start()
	<-ctx.Done()
	s.wg.Wait()
}

type sv struct {
	mu sync.Mutex
	on bool
	wg sync.WaitGroup
}

func (s *sv) start() {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.on {
		return
	}
	s.on = true
	s.wg.Add(1)
}
func (s *sv) stop() {
	s.mu.Lock()
	defer s.mu.Unlock()
	if !s.on {
		return
	}
	s.on = false
	s.wg.Done()
	s.wg.Wait()
}
func init() {
}
