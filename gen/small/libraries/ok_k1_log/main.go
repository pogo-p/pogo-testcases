// want: exits

package main

import (
	"context"
	"log"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	log.SetOutput(cw{})
	<-ctx.Done()
	log.Print("bye")
}

type cw struct{}

func (w cw) Write(p []byte) (int, error) { return len(p), nil }
