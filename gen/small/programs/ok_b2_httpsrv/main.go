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
	srv := &http.Server{Addr: "127.0.0.1:0"}
	errc := make(chan error, 1)
	go func() { errc <- srv.ListenAndServe() }()
	select {
	case <-errc:
		return
	case <-ctx.Done():
	}
	c, cancel := context.WithTimeout(context.Background(), time.Second)
	defer cancel()
	srv.Shutdown(c)
	<-errc
}
