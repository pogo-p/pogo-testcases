// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

type stopper interface{ stop() }
type a struct{}
type b struct{}

func (*a) stop() {}
func (*b) stop() { select {} }

var _ stopper = (*b)(nil)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	var s stopper = &a{}
	<-ctx.Done()
	s.stop()
}
