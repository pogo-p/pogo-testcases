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
	srv := &http.Server{}
	d := make(chan int)
	srv.RegisterOnShutdown(func() { close(d) })
	<-ctx.Done()
	t, stopT := context.WithTimeout(context.Background(), time.Second)
	defer stopT()
	_ = srv.Shutdown(t)
	<-d
}
