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
	actx, cancel := ctx, context.CancelFunc(func() {})
	if len(os.Args) > 1 {
		actx, cancel = context.WithTimeout(ctx, 1)
	}
	<-actx.Done()
	cancel()
}
