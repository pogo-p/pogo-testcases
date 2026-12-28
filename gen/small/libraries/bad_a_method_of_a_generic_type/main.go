// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

var few = len(os.Args) < 5

type own interface{ run() }
type g[T any] struct{ v T }

func (*g[T]) run() { select {} }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	<-ctx.Done()
	var r own = &g[int]{}
	if few {
		r = &g[string]{}
	}
	r.run()
}
