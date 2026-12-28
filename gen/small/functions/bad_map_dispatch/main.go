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
	h := map[string]func(){"a": func() {}, "b": func() { select {} }}
	<-ctx.Done()
	for _, k := range []string{"a", "b"} {
		h[k]()
	}
}
