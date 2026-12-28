// want: hangs

package main

import (
	"context"
	"log"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	l := log.Default()
	if len(os.Args) < 5 {
		l = log.New(stuck{}, "", 0)
	}
	<-ctx.Done()
	l.Print("x")
}

type stuck struct{}

func (stuck) Write(p []byte) (int, error) { select {} }
