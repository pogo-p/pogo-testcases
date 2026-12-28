// want: hangs

package main

import (
	"context"
	"fmt"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	<-ctx.Done()
	fmt.Printf("%v", struct{ S st }{})
}

type st struct{}

func (st) String() string { select {} }
