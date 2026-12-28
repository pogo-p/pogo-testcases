// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

var errLast error

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	_ = ctx
	if errLast != nil {
		return
	}
	select {}
}
