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
	is := func() bool {
		if len(os.Args) > 5 {
			return true
		}
		return false
	}
	<-ctx.Done()
	for !is() {
		time.Sleep(time.Millisecond)
	}
}
