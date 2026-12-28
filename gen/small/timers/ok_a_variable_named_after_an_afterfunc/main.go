// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	run, end := context.WithCancel(context.Background())
	defer end()
	stopped := context.AfterFunc(run, func() { select {} })
	<-ctx.Done()
	if !stopped() && ctx.Err() == nil {
		select {}
	}
}
