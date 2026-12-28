// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

var few = len(os.Args) < 5

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var q []int
	if few {
		q = append(q, 1)
	}
	<-ctx.Done()
	if len(q) > 0 {
		q = q[1:]
		if len(q) == 0 {
			select {}
		}
	}
}
