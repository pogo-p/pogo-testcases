// want: hangs

package main

import (
	"context"
	"io"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type T struct{ err error }
	k := &T{}
	c := make(chan int)
	<-ctx.Done()
	if len(os.Args) < 5 {
		k.err = io.EOF
	}
	if k.err != nil {
		<-c
	}
}
