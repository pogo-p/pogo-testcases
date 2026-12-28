// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := &sv{}
	<-ctx.Done()
	s.stop()
}

type sv struct{ done chan int }

func (s *sv) stop() {
	if s.done != nil {
		close(s.done)
		<-s.done
	}
}
func init() {
}
