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
	hs := []any{stuck{}}
	<-ctx.Done()
	fmt.Println(hs...)
}

type stuck struct{}

func (stuck) String() string { select {} }
