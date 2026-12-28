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
	d := make(chan int)
	go func() { s.mu.Lock(); s.start(); s.mu.Unlock(); close(d) }()
	<-ctx.Done()
	s.mu.Lock()
	s.cancel()
	s.mu.Unlock()
	<-d
	s.wg.Wait()
}
