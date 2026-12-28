// want: hangs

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
	stop2 := context.AfterFunc(ctx, func() { select {} })
	done := make(chan int)
	<-ctx.Done()
	if !stop2() {
		<-done
	}
}
