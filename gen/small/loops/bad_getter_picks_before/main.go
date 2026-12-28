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
	x := false
	if len(os.Args) > 5 {
		x = true
	}
	is := func() bool { return x }
	<-ctx.Done()
	for !is() {
		time.Sleep(time.Millisecond)
	}
}
