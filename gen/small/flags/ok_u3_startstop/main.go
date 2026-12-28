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
	s := &sv{}
	s.start()
	s.stop()
	s.start()
	<-ctx.Done()
	s.stop()
	s.stop()
}

type sv struct {
	mu   sync.Mutex
	wg   sync.WaitGroup
	done chan int
}

func (s *sv) start() {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.done != nil {
		return
	}
	d := make(chan int)
	s.done = d
	s.wg.Go(func() { <-d })
}
func (s *sv) stop() {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.done != nil {
		close(s.done)
		s.done = nil
	}
	s.wg.Wait()
}
func init() {
}
