// want: hangs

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
	<-ctx.Done()
	lg.Print("x")
}

var lg = log.New(stuck{}, "", 0)

type stuck struct{}

func (stuck) Write(p []byte) (int, error) { select {} }
