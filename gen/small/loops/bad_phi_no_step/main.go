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
	k := 0
	<-ctx.Done()
	for {
		if len(os.Args) > 7 {
			k = 9
		} else {
			k = 1
		}
		if k > 5 {
			break
		}
		time.Sleep(time.Millisecond)
	}
}
