// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := &sv{}
	<-ctx.Done()
	s.run()
	if s.err != nil {
		select {}
	}
}

type sv struct{ err error }

func (s *sv) run() { _, s.err = os.Stat("/zzz") }
func init() {
}
