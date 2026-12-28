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
	_ = s
	first := make(chan int, 1)
	first <- 1
	d := make(chan int)
	for range 2 {
		go func() {
			c, cancel := context.WithCancel(context.Background())
			s.wg.Go(func() { <-c.Done() })
			select {
			case <-first:
			default:
				cancel()
			}
			d <- 1
		}()
		<-d
	}
	<-ctx.Done()
	s.wg.Wait()
}
