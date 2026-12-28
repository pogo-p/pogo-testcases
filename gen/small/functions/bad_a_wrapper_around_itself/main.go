// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	wrap := func(n func()) func() { return func() { n() } }
	f := wrap(wrap(func() { select {} }))
	<-ctx.Done()
	f()
}
