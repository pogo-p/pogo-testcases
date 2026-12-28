// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := context.WithValue(context.Background(), key{}, 1)
	<-ctx.Done()
	<-c.Done()
}

type key struct{}
