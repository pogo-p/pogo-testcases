// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	x := len(os.Args) > 5
	<-ctx.Done()
	for !x {
		time.Sleep(time.Millisecond)
	}
}
