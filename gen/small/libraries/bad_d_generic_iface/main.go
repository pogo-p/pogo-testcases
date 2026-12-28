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
	type runner interface{ run() }
	var r runner = &stuck[int]{}
	if len(os.Args) > 5 {
		r = &stuck[string]{}
	}
	<-ctx.Done()
	r.run()
}

type stuck[T any] struct{ v T }

func (s *stuck[T]) run() { select {} }
