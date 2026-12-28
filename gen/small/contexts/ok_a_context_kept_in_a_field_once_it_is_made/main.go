// want: exits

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
	type job struct {
		ctx context.Context
		end func()
	}
	j := &job{ctx: ctx}
	if len(os.Args) > 1 {
		j.ctx, j.end = context.WithCancel(ctx)
		defer j.end()
	}
	<-j.ctx.Done()
}
