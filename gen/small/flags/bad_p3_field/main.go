// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := &sv{}
	<-ctx.Done()
	for !s.is() {
		time.Sleep(time.Millisecond)
	}
}

type sv struct {
	mu sync.Mutex
	up bool
}

func (s *sv) is() bool { s.mu.Lock(); defer s.mu.Unlock(); return s.up }
func (s *sv) set()     { s.mu.Lock(); s.up = true; s.mu.Unlock() }
func init() {
	if len(os.Args) > 7 {
		(&sv{}).set()
	}
}
