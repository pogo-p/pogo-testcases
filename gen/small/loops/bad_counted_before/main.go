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
	n := len(os.Args)
	<-ctx.Done()
	for {
		if n > 5 {
			break
		}
		time.Sleep(time.Millisecond)
	}
}
