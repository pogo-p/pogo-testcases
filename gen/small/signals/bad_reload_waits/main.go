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
	hup := make(chan os.Signal, 1)
	signal.Notify(hup, syscall.SIGHUP)
	reloaded := make(chan struct{})
	_ = syscall.Kill(os.Getpid(), syscall.SIGHUP)
	for {
		select {
		case <-hup:
			reloaded <- struct{}{} // nobody asks
		case <-ctx.Done():
			return
		}
	}
}
