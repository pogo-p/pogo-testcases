// want: hangs

package main

import (
	"context"
	"net/http"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	srv, d := &http.Server{}, make(chan int)
	shut := func(s *http.Server) {
		c, end := context.WithTimeout(context.Background(), time.Second)
		defer end()
		_ = s.Shutdown(c)
	}
	_, _ = d, shut
	e := make(chan int)
	srv.RegisterOnShutdown(func() { <-e; close(d) })
	<-ctx.Done()
	shut(srv)
	<-d
}
