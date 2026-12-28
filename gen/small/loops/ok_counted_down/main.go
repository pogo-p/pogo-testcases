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
	n := len(os.Args)
	<-ctx.Done()
	for n > 0 {
		n--
		time.Sleep(time.Millisecond)
	}
}
