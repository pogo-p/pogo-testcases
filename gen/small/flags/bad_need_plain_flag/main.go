// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	bad := false
	go func() { bad = true }()
	<-ctx.Done()
	time.Sleep(time.Millisecond)
	if bad {
		select {}
	}
}
