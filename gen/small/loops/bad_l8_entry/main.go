// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	m := map[string]func(){}
	c, cancel := context.WithCancel(context.Background())
	if len(os.Args) > 5 {
		m[os.Args[0]] = cancel
	}
	<-ctx.Done()
	for _, f := range m {
		f()
	}
	<-c.Done()
}
