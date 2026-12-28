// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

type code int32

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	done := make(chan struct{})
	all := map[any]func(){int64(1): func() {}, code(1): func() { close(done) }}
	<-ctx.Done()
	for k := range all {
		if _, ok := k.(int64); ok {
			all[k]()
		}
	}
	<-done
}
