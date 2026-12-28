// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := &svc{ready: make(chan struct{}), quit: make(chan struct{}), gone: make(chan struct{})}
	go s.run()
	<-s.ready
	<-ctx.Done()
	close(s.quit)
	<-s.gone
}

type svc struct{ ready, quit, gone chan struct{} }

func (s *svc) run() {
	defer close(s.gone)
	close(s.ready)
	for {
		select {
		case <-s.quit:
			return
		case <-time.After(time.Millisecond):
		}
	}
}
func init() {
}
