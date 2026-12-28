// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

type s struct{ f func() int }

func (x s) get() int { return x.f() }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	x := s{func() int { select {} }}
	<-ctx.Done()
	x.get()
}
