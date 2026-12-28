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
	<-ctx.Done()
	for {
		time.Sleep(time.Millisecond)
		if x {
			break
		}
	}
}
