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
	s := os.Args[0] + "x"
	<-ctx.Done()
	for os.Getenv(s) == "" {
		time.Sleep(time.Millisecond)
	}
}
