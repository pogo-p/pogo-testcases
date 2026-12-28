// want: hangs

package main

import (
	"context"
	"net/http"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type T struct{ s *http.Server }
	k := &T{}
	if len(os.Args) > 5 {
		k.s = &http.Server{}
	}
	c := make(chan int)
	<-ctx.Done()
	if k.s == nil {
		<-c
	}
}
