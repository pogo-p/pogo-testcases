// want: hangs

package main

import (
	"context"
	"net/http"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	srv := &http.Server{}
	d := make(chan int)
	srv.RegisterOnShutdown(func() { close(d) })
	<-ctx.Done()
	_ = srv.Close()
	<-d
}
