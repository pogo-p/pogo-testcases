// want: exits

package main

import (
	"context"
	"errors"
	"os"
	"os/signal"
	"syscall"
)

var errStop = errors.New("stop")

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	_ = ctx
	if errStop != nil {
		return
	}
	select {}
}
