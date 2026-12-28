// want: hangs

package main

import (
	"context"
	"errors"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan error, 1)
	c <- errors.New("x")
	if err := <-c; err != nil {
		select {}
	}
	<-ctx.Done()
}
