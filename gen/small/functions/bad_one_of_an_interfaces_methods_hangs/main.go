// want: hangs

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
func pick() stopper {
	if len(os.Args) > 1 {
		return &a{}
	}
	return &b{}
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	s := pick()
	<-ctx.Done()
	s.stop()
}
