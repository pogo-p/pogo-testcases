// want: exits

package main

import (
	"context"
	"net/http"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	a, b := &http.Server{}, &http.Server{}
	d, e := make(chan int), make(chan int)
	a.RegisterOnShutdown(func() { close(d) })
	b.RegisterOnShutdown(func() { close(e) })
	<-ctx.Done()
	t, stopT := context.WithTimeout(context.Background(), time.Second)
	defer stopT()
	a.Shutdown(t)
	<-d
	b.Shutdown(t)
	<-e
}
