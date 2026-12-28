// want: exits

package main

import (
	"context"
	"io"
	"os/signal"
	"syscall"
)

type one struct{ done chan struct{} }
type two struct{ done chan struct{} }

func (o *one) Close() error { close(o.done); return nil }
func (o *two) Close() error { close(o.done); return nil }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	a, b := &one{make(chan struct{})}, &two{make(chan struct{})}
	all := map[io.Closer]struct{}{a: {}, b: {}}
	<-ctx.Done()
	for c := range all {
		_ = c.Close()
	}
	<-a.done
	<-b.done
}
