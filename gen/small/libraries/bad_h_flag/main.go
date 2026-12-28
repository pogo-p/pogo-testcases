// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	on := true
	ps := map[string]*bool{"a": &on}
	<-ctx.Done()
	*ps["a"] = false
	if !on {
		select {}
	}
}
