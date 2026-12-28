// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	s := srv{ctx: ctx}
	s.run()
}

type srv struct{ ctx context.Context }

func (s srv) run() { <-s.ctx.Done() }
