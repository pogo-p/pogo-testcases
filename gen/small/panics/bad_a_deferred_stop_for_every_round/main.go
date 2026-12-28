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
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	t := time.NewTimer(time.Second)
	func() {
		for range 2 {
			defer t.Stop()
		}
	}()
	<-ctx.Done()
	<-t.C
}
