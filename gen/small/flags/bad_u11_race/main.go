// want: crashes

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
	var wg sync.WaitGroup
	for range 2 {
		wg.Go(func() { <-ctx.Done(); s.stop() })
	}
	wg.Wait()
}

type sv struct {
	mu   sync.Mutex
	done chan int
}

func (s *sv) stop() {
	if s.done != nil {
		time.Sleep(time.Millisecond)
		close(s.done)
		s.done = nil
	}
}
func init() {
}
