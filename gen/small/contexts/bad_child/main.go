// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

type stream struct {
	mu     sync.Mutex
	cancel context.CancelFunc
	wg     sync.WaitGroup
}

func (s *stream) stop() { s.cancel(); s.wg.Wait() }
func (s *stream) start() {
	ctx, cancel := context.WithCancel(context.Background())
	s.cancel = cancel
	s.wg.Go(func() { <-ctx.Done() })
}
func (s *stream) restart() { s.mu.Lock(); defer s.mu.Unlock(); s.stop(); s.start() }
func (s *stream) end()     { s.mu.Lock(); defer s.mu.Unlock(); s.stop() }
func none()                {}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	s := &stream{cancel: none}
	s.start()
	c1, stop1 := context.WithCancel(context.Background())
	c2, _ := context.WithCancel(c1)
	s.cancel()
	s.cancel = none
	s.wg.Go(func() { <-c2.Done() })
	<-ctx.Done()
	s.cancel()
	s.wg.Wait()
	stop1()
}
