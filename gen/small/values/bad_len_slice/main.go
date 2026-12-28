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
	s := os.Args
	<-ctx.Done()
	for len(s) > 0 {
		time.Sleep(time.Millisecond)
	}
}
