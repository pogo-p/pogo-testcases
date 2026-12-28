// want: exits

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
	<-ctx.Done()
	for i := 0; i < len(os.Args); i++ {
		for j := 0; j < i; j++ {
			time.Sleep(time.Millisecond)
		}
	}
}
